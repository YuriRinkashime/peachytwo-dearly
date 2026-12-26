import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'dearly_icons.dart';
import '../../features/home/domain/dashboard_models.dart';
import '../../features/home/presentation/dashboard_providers.dart';
import '../../features/memories/domain/memory_models.dart';
import '../../features/onboarding/domain/couple_models.dart';
import '../config/supabase_provider.dart';
import '../notifications/notification_models.dart';
import '../notifications/notification_providers.dart';
import '../storage/dearly_media_service.dart';
import '../theme/dearly_theme.dart';
import 'dearly_avatar.dart';
import 'photo_preview.dart';

/// Immutable profile view model rendered inside [ProfilePreviewSheet].
@immutable
class ProfilePreviewData {
  const ProfilePreviewData({
    this.userId,
    required this.nickname,
    this.avatarUrl,
    this.bio,
    this.birthday,
    this.birthdayVisibility = BirthdayVisibility.private,
    this.isSelf = false,
    this.isPartner = false,
    this.partnerStatus,
  });

  final String? userId;
  final String nickname;
  final String? avatarUrl;
  final String? bio;
  final DateTime? birthday;
  final BirthdayVisibility birthdayVisibility;
  final bool isSelf;
  final bool isPartner;
  final PartnerStatus? partnerStatus;

  /// Enforces birthday privacy rules:
  /// Birthday is ONLY visible when viewing your own profile, your paired
  /// partner, OR a profile with `birthday_visibility == 'public'`.
  static bool shouldShowBirthday({
    required DateTime? birthday,
    required bool isSelf,
    required bool isPartner,
    required BirthdayVisibility birthdayVisibility,
  }) {
    if (birthday == null) return false;
    return isSelf ||
        isPartner ||
        birthdayVisibility == BirthdayVisibility.public;
  }

  bool get canShowBirthday => shouldShowBirthday(
    birthday: birthday,
    isSelf: isSelf,
    isPartner: isPartner,
    birthdayVisibility: birthdayVisibility,
  );

  bool get hasBio => bio != null && bio!.trim().isNotEmpty;

  factory ProfilePreviewData.fromUserProfile(
    UserProfile profile, {
    required bool isSelf,
    required bool isPartner,
    PartnerStatus? partnerStatus,
  }) {
    final name = (profile.nickname?.trim().isNotEmpty ?? false)
        ? profile.nickname!.trim()
        : (isSelf ? 'You' : 'Your Partner');
    return ProfilePreviewData(
      userId: profile.id,
      nickname: name,
      avatarUrl: profile.avatarUrl,
      bio: profile.bio,
      birthday: profile.birthday,
      birthdayVisibility: profile.birthdayVisibility,
      isSelf: isSelf,
      isPartner: isPartner,
      partnerStatus: partnerStatus,
    );
  }

  factory ProfilePreviewData.fromMemoryAuthor(
    MemoryAuthor author, {
    String? myUserId,
    UserProfile? myProfile,
    UserProfile? partnerProfile,
    PartnerStatus? partnerStatus,
  }) {
    if (myUserId != null && author.id == myUserId && myProfile != null) {
      return ProfilePreviewData.fromUserProfile(
        myProfile,
        isSelf: true,
        isPartner: false,
      );
    }
    if (partnerProfile != null && author.id == partnerProfile.id) {
      return ProfilePreviewData.fromUserProfile(
        partnerProfile,
        isSelf: false,
        isPartner: true,
        partnerStatus: partnerStatus,
      );
    }
    return ProfilePreviewData(
      userId: author.id,
      nickname: author.displayName,
      avatarUrl: author.avatarUrl,
      isSelf: myUserId != null && author.id == myUserId,
      isPartner: false,
    );
  }

  ProfilePreviewData copyWith({
    String? nickname,
    String? avatarUrl,
    String? bio,
    DateTime? birthday,
    BirthdayVisibility? birthdayVisibility,
    bool? isSelf,
    bool? isPartner,
    PartnerStatus? partnerStatus,
  }) {
    return ProfilePreviewData(
      userId: userId,
      nickname: nickname ?? this.nickname,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      bio: bio ?? this.bio,
      birthday: birthday ?? this.birthday,
      birthdayVisibility: birthdayVisibility ?? this.birthdayVisibility,
      isSelf: isSelf ?? this.isSelf,
      isPartner: isPartner ?? this.isPartner,
      partnerStatus: partnerStatus ?? this.partnerStatus,
    );
  }
}

/// Sleek root-navigator bottom sheet to preview any user's profile anywhere in
/// Dearly (Home, Chat, Memories, Community, Play, Monthsary, Goals).
class ProfilePreviewSheet extends ConsumerStatefulWidget {
  const ProfilePreviewSheet({
    super.key,
    required this.data,
    this.onOpenChat,
    this.onSendBoop,
  });

  final ProfilePreviewData data;
  final VoidCallback? onOpenChat;
  final Future<void> Function()? onSendBoop;

  static Future<void> show(
    BuildContext context, {
    required ProfilePreviewData data,
    VoidCallback? onOpenChat,
    Future<void> Function()? onSendBoop,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => ProfilePreviewSheet(
        data: data,
        onOpenChat: onOpenChat,
        onSendBoop: onSendBoop,
      ),
    );
  }

  @override
  ConsumerState<ProfilePreviewSheet> createState() =>
      _ProfilePreviewSheetState();
}

class _ProfilePreviewSheetState extends ConsumerState<ProfilePreviewSheet> {
  late ProfilePreviewData _data = widget.data;
  bool _sendingBoop = false;

  @override
  void initState() {
    super.initState();
    _maybeHydrateCommunityProfile();
  }

  @override
  void didUpdateWidget(ProfilePreviewSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data != widget.data) {
      _data = widget.data;
      _maybeHydrateCommunityProfile();
    }
  }

  void _maybeHydrateCommunityProfile() {
    if (_data.userId != null &&
        !_data.isSelf &&
        !_data.isPartner &&
        !_data.hasBio &&
        _data.birthday == null) {
      unawaited(_hydrateCommunityProfile(_data.userId!));
    }
  }

  Future<void> _hydrateCommunityProfile(String userId) async {
    final client = ref.read(supabaseClientProvider);
    if (client == null) return;
    try {
      final raw = await client.rpc<Object?>(
        'get_profile_preview',
        params: {'p_user_id': userId},
      );
      if (!mounted || raw is! Map) return;
      final map = Map<String, dynamic>.from(raw);
      final rawBio = (map['bio'] as String?)?.trim();
      final rawBday = map['birthday'] as String?;
      final parsedBday = rawBday != null ? DateTime.tryParse(rawBday) : null;
      final nickname = (map['nickname'] as String?)?.trim();
      setState(() {
        _data = _data.copyWith(
          nickname: (nickname != null && nickname.isNotEmpty)
              ? nickname
              : _data.nickname,
          avatarUrl: (map['avatar_url'] as String?) ?? _data.avatarUrl,
          bio: (rawBio != null && rawBio.isNotEmpty) ? rawBio : _data.bio,
          birthday: parsedBday ?? _data.birthday,
          birthdayVisibility: BirthdayVisibility.fromDbValue(
            map['birthday_visibility'] as String?,
          ),
          isSelf: (map['is_self'] as bool?) ?? _data.isSelf,
          isPartner: (map['is_partner'] as bool?) ?? _data.isPartner,
        );
      });
    } catch (_) {
      // Fall back gracefully to initial author snapshot.
    }
  }

  String _formatBirthday(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  Future<void> _handleBoop() async {
    if (_sendingBoop) return;
    final remaining = ref.read(boopCooldownProvider);
    if (remaining > 0) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'You already booped ${_data.nickname}! Try again in ${BoopCooldownMath.formatRemaining(remaining)} 💕',
            ),
          ),
        );
      return;
    }

    setState(() => _sendingBoop = true);
    try {
      if (widget.onSendBoop != null) {
        await widget.onSendBoop!();
      } else {
        final result = await ref
            .read(coupleNotificationsProvider.notifier)
            .sendBoop();
        if (!mounted) return;
        if (result == null) throw StateError('Boop unavailable');
        if (!result.sent) {
          final waitLabel = BoopCooldownMath.formatRemaining(
            result.retryAfterSeconds,
          );
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text('Slow down lovebird! Try again in $waitLabel 💕'),
              ),
            );
          return;
        }
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Booped ${_data.nickname}! 🍑💕')),
        );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Couldn’t send boop right now. Try again in a moment.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _sendingBoop = false);
    }
  }

  void _handleChat() {
    Navigator.of(context).pop();
    if (widget.onOpenChat != null) {
      widget.onOpenChat!();
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/chat');
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final boopCooldown = ref.watch(boopCooldownProvider);

    final isCustomPhoto = DearlyMediaService.isCustomStoragePath(
      _data.avatarUrl,
    );
    final signedUrlAsync = isCustomPhoto
        ? ref.watch(signedMediaUrlProvider(_data.avatarUrl))
        : const AsyncData<String?>(null);
    final signedUrl = signedUrlAsync.asData?.value;

    // Resolve live partner mood if viewing partner and status wasn't passed in.
    PartnerStatus? resolvedStatus = _data.partnerStatus;
    if (_data.isPartner && resolvedStatus == null && _data.userId != null) {
      final statuses =
          ref.watch(coupleStatusesProvider).asData?.value ??
          const <PartnerStatus>[];
      for (final s in statuses) {
        if (s.userId == _data.userId) {
          resolvedStatus = s;
          break;
        }
      }
    }
    final activePartnerStatus =
        (resolvedStatus != null && !resolvedStatus.isExpired())
        ? resolvedStatus
        : null;

    final roleBadge = _data.isSelf
        ? 'You'
        : _data.isPartner
        ? 'Your Partner 💕'
        : 'Community';

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: GestureDetector(
                key: const ValueKey('profile-preview-avatar'),
                onTap:
                    (isCustomPhoto && signedUrl != null && signedUrl.isNotEmpty)
                    ? () => PhotoPreview.openFullscreen(
                        context,
                        url: signedUrl,
                        tag:
                            'profile-preview-${_data.userId ?? _data.nickname}',
                        storagePath: _data.avatarUrl,
                      )
                    : null,
                child: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: palette.surfaceSoft,
                        gradient: context.ultraMotion
                            ? LinearGradient(
                                colors: [
                                  palette.accentGlow,
                                  palette.surfaceSoft,
                                  palette.primary,
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              )
                            : null,
                        boxShadow: context.ultraMotion ? palette.shadows : null,
                        border: Border.all(
                          color: palette.primary.withValues(alpha: 0.65),
                          width: 2,
                        ),
                      ),
                      child: DearlyAvatar(
                        avatarUrl: _data.avatarUrl,
                        size: 100,
                        borderWidth: 1.4,
                      ),
                    ),
                    if (isCustomPhoto && signedUrl != null)
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: palette.cardSurface,
                          border: Border.all(color: palette.cardBorder),
                        ),
                        child: Icon(
                          Icons.zoom_in_rounded,
                          size: 16,
                          color: palette.emphasis,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              _data.nickname,
              textAlign: TextAlign.center,
              style: text.headlineSmall,
            ),
            const SizedBox(height: 6),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: ShapeDecoration(
                  color: palette.surfaceSoft,
                  shape: StadiumBorder(
                    side: BorderSide(color: palette.cardBorder),
                  ),
                ),
                child: Text(
                  roleBadge,
                  style: text.labelMedium?.copyWith(
                    color: palette.emphasis,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            if (_data.hasBio) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: palette.surfaceSoft.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: palette.cardBorder),
                ),
                child: Text(
                  _data.bio!.trim(),
                  textAlign: TextAlign.center,
                  style: text.bodyMedium?.copyWith(
                    color: palette.textPrimary,
                    height: 1.4,
                  ),
                ),
              ),
            ],
            if (_data.canShowBirthday && _data.birthday != null) ...[
              const SizedBox(height: 12),
              Center(
                child: Container(
                  key: const ValueKey('profile-preview-birthday'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: palette.background,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: palette.cardBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const DearlyIcon(DearlyGlyph.gift, size: 20),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          _formatBirthday(_data.birthday!),
                          style: text.labelLarge?.copyWith(
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (_data.isPartner && activePartnerStatus != null) ...[
              const SizedBox(height: 14),
              Container(
                key: const ValueKey('profile-preview-mood'),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: palette.background,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: palette.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          activePartnerStatus.moodPill,
                          style: text.titleSmall?.copyWith(
                            color: palette.emphasis,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          formatRelativeTime(activePartnerStatus.updatedAt),
                          style: text.bodySmall?.copyWith(fontSize: 11.5),
                        ),
                      ],
                    ),
                    if (activePartnerStatus.hasNote) ...[
                      const SizedBox(height: 6),
                      Text(
                        '“${activePartnerStatus.statusNote!}”',
                        style: text.bodyMedium?.copyWith(
                          color: palette.textPrimary,
                        ),
                      ),
                    ],
                    if (activePartnerStatus.hasNowPlaying) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            activePartnerStatus.nowPlayingType?.emoji ?? '🎵',
                            style: const TextStyle(fontSize: 14),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              activePartnerStatus.nowPlayingTitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall?.copyWith(
                                color: palette.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (_data.isPartner) ...[
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: const ValueKey('profile-preview-chat-btn'),
                      onPressed: _handleChat,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 14,
                        ),
                      ),
                      icon: const DearlyIconBadge(
                        size: 26,
                        child: DearlyIcon(DearlyGlyph.chat, size: 18),
                      ),
                      label: const Text('Chat'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const ValueKey('profile-preview-boop-btn'),
                      onPressed: _sendingBoop ? null : _handleBoop,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 14,
                        ),
                      ),
                      icon: const DearlyIcon(DearlyGlyph.peach, size: 21),
                      label: Text(
                        boopCooldown > 0
                            ? BoopCooldownMath.formatRemaining(boopCooldown)
                            : (_sendingBoop ? 'Booping…' : 'Boop'),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
