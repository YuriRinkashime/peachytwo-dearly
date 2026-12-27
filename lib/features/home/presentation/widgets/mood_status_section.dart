import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/cozy_motion.dart';
import '../../../../core/widgets/dearly_avatar.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../../../core/widgets/profile_preview_sheet.dart';
import '../../../onboarding/domain/couple_models.dart';
import '../../domain/dashboard_models.dart';

@immutable
class MoodStatusDraft {
  const MoodStatusDraft({
    required this.mood,
    this.statusNote,
    this.statusExpiresAt,
    this.nowPlayingType,
    this.nowPlayingTitle,
    this.nowPlayingUrl,
  });

  final MoodPreset mood;
  final String? statusNote;
  final DateTime? statusExpiresAt;
  final NowPlayingType? nowPlayingType;
  final String? nowPlayingTitle;
  final String? nowPlayingUrl;
}

class MoodStatusSection extends StatefulWidget {
  const MoodStatusSection({
    super.key,
    required this.myName,
    required this.partnerName,
    required this.myAvatar,
    required this.partnerAvatar,
    this.myAvatarUrl,
    this.partnerAvatarUrl,
    this.partnerBio,
    this.myProfilePreview,
    this.partnerProfilePreview,
    required this.myStatus,
    required this.partnerStatus,
    this.onUpdateMyStatus,
    this.onSaveStatusDraft,
    this.onReactToPartnerStatus,
    this.onReplyToPartnerNote,
  });

  final String myName;
  final String partnerName;
  final AvatarPreset myAvatar;
  final AvatarPreset partnerAvatar;
  final String? myAvatarUrl;
  final String? partnerAvatarUrl;
  final String? partnerBio;
  final ProfilePreviewData? myProfilePreview;
  final ProfilePreviewData? partnerProfilePreview;
  final PartnerStatus? myStatus;
  final PartnerStatus? partnerStatus;
  final Future<void> Function(MoodPreset mood, String? note)? onUpdateMyStatus;
  final Future<void> Function(MoodStatusDraft draft)? onSaveStatusDraft;
  final Future<void> Function(PartnerStatus status, String emoji)?
  onReactToPartnerStatus;
  final Future<void> Function(String replyText, String? quotedNote)?
  onReplyToPartnerNote;

  static Future<void> showPartnerNoteSheet(
    BuildContext context, {
    required String partnerName,
    required AvatarPreset partnerAvatar,
    String? partnerAvatarUrl,
    String? partnerBio,
    ProfilePreviewData? partnerProfilePreview,
    required PartnerStatus? partnerStatus,
    Future<void> Function(PartnerStatus status, String emoji)? onReact,
    Future<void> Function(String replyText, String? quotedNote)? onReplyInChat,
  }) {
    context.selectionFeedback();
    return showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => _PartnerNoteSheet(
        partnerName: partnerName,
        partnerAvatar: partnerAvatar,
        partnerAvatarUrl: partnerAvatarUrl,
        partnerBio: partnerBio,
        partnerProfilePreview: partnerProfilePreview,
        partnerStatus: partnerStatus,
        onReact: onReact,
        onReplyInChat: onReplyInChat,
      ),
    );
  }

  @override
  State<MoodStatusSection> createState() => _MoodStatusSectionState();
}

class _MoodStatusSectionState extends State<MoodStatusSection> {
  Timer? _countdownTicker;

  bool get _hasActiveTimer {
    final myExp = widget.myStatus?.statusExpiresAt;
    final partnerExp = widget.partnerStatus?.statusExpiresAt;
    final now = DateTime.now().toUtc();
    return (myExp != null && myExp.isAfter(now)) ||
        (partnerExp != null && partnerExp.isAfter(now));
  }

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  @override
  void didUpdateWidget(MoodStatusSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTicker();
  }

  void _syncTicker() {
    if (_hasActiveTimer) {
      _countdownTicker ??= Timer.periodic(const Duration(seconds: 30), (_) {
        if (!mounted) return;
        setState(() {});
        if (!_hasActiveTimer) {
          _countdownTicker?.cancel();
          _countdownTicker = null;
        }
      });
    } else {
      _countdownTicker?.cancel();
      _countdownTicker = null;
    }
  }

  @override
  void dispose() {
    _countdownTicker?.cancel();
    super.dispose();
  }

  Future<void> _handleSaveDraft(MoodStatusDraft draft) async {
    if (widget.onSaveStatusDraft != null) {
      await widget.onSaveStatusDraft!(draft);
      return;
    }
    if (widget.onUpdateMyStatus != null) {
      await widget.onUpdateMyStatus!(draft.mood, draft.statusNote);
    }
  }

  Future<void> _openMoodPicker(BuildContext context) async {
    context.selectionFeedback();
    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => _MoodPickerSheet(
        initialStatus: widget.myStatus,
        onSave: _handleSaveDraft,
      ),
    );
  }

  Future<void> _openPartnerNoteSheet(BuildContext context) {
    return MoodStatusSection.showPartnerNoteSheet(
      context,
      partnerName: widget.partnerName,
      partnerAvatar: widget.partnerAvatar,
      partnerAvatarUrl: widget.partnerAvatarUrl,
      partnerBio: widget.partnerBio,
      partnerProfilePreview: widget.partnerProfilePreview,
      partnerStatus: widget.partnerStatus,
      onReact: widget.onReactToPartnerStatus,
      onReplyInChat: widget.onReplyToPartnerNote,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final now = DateTime.now().toUtc();

    final effectiveMyStatus =
        (widget.myStatus != null && widget.myStatus!.isExpired(now: now))
        ? null
        : widget.myStatus;
    final effectivePartnerStatus =
        (widget.partnerStatus != null &&
            widget.partnerStatus!.isExpired(now: now))
        ? null
        : widget.partnerStatus;

    return PastelCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Us Right Now', style: text.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      'Live mood, timers & vibes',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: () => _openMoodPicker(context),
                icon: const Icon(Icons.edit_rounded, size: 16),
                label: Text(effectiveMyStatus == null ? 'Set mood' : 'Update'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _PartnerMoodTile(
                    name: widget.myName,
                    avatar: widget.myAvatar,
                    avatarUrl: widget.myAvatarUrl,
                    profilePreview: widget.myProfilePreview,
                    status: effectiveMyStatus,
                    isSelf: true,
                    now: now,
                    onTap: () => _openMoodPicker(context),
                  ),
                ),
                Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 26, left: 4, right: 4),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: palette.surfaceSoft,
                        shape: BoxShape.circle,
                        border: Border.all(color: palette.cardBorder),
                      ),
                      child: Icon(
                        Icons.favorite_rounded,
                        size: 15,
                        color: palette.primaryDeep,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: _PartnerMoodTile(
                    name: widget.partnerName,
                    avatar: widget.partnerAvatar,
                    avatarUrl: widget.partnerAvatarUrl,
                    profilePreview: widget.partnerProfilePreview,
                    status: effectivePartnerStatus,
                    isSelf: false,
                    now: now,
                    onTap: () => _openPartnerNoteSheet(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PartnerMoodTile extends StatelessWidget {
  const _PartnerMoodTile({
    required this.name,
    required this.avatar,
    this.avatarUrl,
    this.profilePreview,
    required this.status,
    required this.isSelf,
    required this.now,
    this.onTap,
  });

  final String name;
  final AvatarPreset avatar;
  final String? avatarUrl;
  final ProfilePreviewData? profilePreview;
  final PartnerStatus? status;
  final bool isSelf;
  final DateTime now;
  final VoidCallback? onTap;

  Future<void> _openNowPlayingLink(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Couldn’t open that link right now.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    final custom =
        status != null && !MoodPreset.isPresetLabel(status!.moodLabel);
    final countdown = status?.countdownLabel(now: now);
    final label = Text(
      status?.moodPill ?? (isSelf ? 'Tap to set ✨' : 'Quiet right now'),
      maxLines: custom ? 3 : 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: text.labelMedium?.copyWith(
        color: palette.textPrimary,
        fontWeight: FontWeight.w700,
      ),
    );
    return CozyPressScale(
      child: Material(
        color: isSelf ? palette.surfaceSoft : palette.background,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: isSelf
                    ? palette.primary.withValues(alpha: 0.45)
                    : palette.cardBorder,
              ),
            ),
            child: Column(
              children: [
                Stack(
                  alignment: Alignment.bottomRight,
                  clipBehavior: Clip.none,
                  children: [
                    DearlyAvatar(
                      avatarUrl: avatarUrl,
                      fallbackPreset: avatar,
                      profilePreview: profilePreview,
                      size: 48,
                    ),
                    if (status != null)
                      _MoodPulse(key: ValueKey(status!.updatedAt)),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleSmall,
                ),
                const SizedBox(height: 8),
                Container(
                  constraints: const BoxConstraints(minHeight: 28),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: palette.cardSurface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: palette.cardBorder),
                  ),
                  child: custom
                      ? label
                      : FittedBox(fit: BoxFit.scaleDown, child: label),
                ),
                if (countdown != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: palette.accentGlow.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: palette.cardBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 12,
                          color: palette.emphasis,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            countdown,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.labelSmall?.copyWith(
                              color: palette.emphasis,
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (status != null) ...[
                  if (status!.hasNowPlaying) ...[
                    const SizedBox(height: 6),
                    _NowPlayingChip(
                      type: status!.nowPlayingType!,
                      title: status!.nowPlayingTitle!,
                      hasLink: status!.hasNowPlayingUrl,
                      onTap: status!.hasNowPlayingUrl
                          ? () => _openNowPlayingLink(
                              context,
                              status!.nowPlayingUrl!,
                            )
                          : onTap,
                    ),
                  ],
                  if (status!.hasNote) ...[
                    const SizedBox(height: 6),
                    Text(
                      '“${status!.statusNote!}”',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: text.bodySmall?.copyWith(
                        color: palette.textPrimary,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                  if (status!.hasPartnerReaction) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: palette.cardSurface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: palette.cardBorder),
                      ),
                      child: Text(
                        status!.partnerReaction!,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                  const Spacer(),
                  const SizedBox(height: 4),
                  Text(
                    formatRelativeTime(status!.updatedAt),
                    style: text.bodySmall?.copyWith(fontSize: 11),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NowPlayingChip extends StatelessWidget {
  const _NowPlayingChip({
    required this.type,
    required this.title,
    required this.hasLink,
    this.onTap,
  });

  final NowPlayingType type;
  final String title;
  final bool hasLink;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final music = type == NowPlayingType.music;
    final ink = palette.emphasis;
    return Semantics(
      label: type.actionVerb,
      button: onTap != null,
      child: Material(
        color: palette.cardSurface,
        shape: StadiumBorder(side: BorderSide(color: palette.cardBorder)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (music)
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        Icon(
                          Icons.album_rounded,
                          size: 25,
                          color: palette.textPrimary,
                        ),
                        Icon(Icons.circle, size: 10, color: palette.primary),
                        Icon(Icons.circle, size: 4, color: palette.cardSurface),
                      ],
                    )
                  else
                    Transform.rotate(
                      angle: -.18,
                      child: Icon(
                        type == NowPlayingType.watching
                            ? Icons.local_movies_rounded
                            : Icons.menu_book_rounded,
                        color: ink,
                        size: 21,
                      ),
                    ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.labelSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: palette.textPrimary,
                        height: 1.2,
                      ),
                    ),
                  ),
                  if (hasLink) ...[
                    const SizedBox(width: 3),
                    Icon(Icons.open_in_new_rounded, size: 12, color: ink),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Marks a shared mood. Replay the ripple on updates without implying presence.
class _MoodPulse extends StatelessWidget {
  const _MoodPulse({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    return RepaintBoundary(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (context.ultraMotion)
            Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: palette.selectionGlow,
                  ),
                )
                .animate()
                .scaleXY(
                  begin: 1,
                  end: 2.3,
                  duration: 1100.ms,
                  curve: Curves.easeOutCubic,
                )
                .fadeOut(duration: 1100.ms),
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: palette.primaryDeep,
              border: Border.all(color: palette.cardSurface, width: 2),
            ),
          ),
        ],
      ),
    );
  }
}

class _MoodPickerSheet extends StatefulWidget {
  const _MoodPickerSheet({required this.initialStatus, required this.onSave});

  final PartnerStatus? initialStatus;
  final Future<void> Function(MoodStatusDraft draft) onSave;

  @override
  State<_MoodPickerSheet> createState() => _MoodPickerSheetState();
}

class _MoodPickerSheetState extends State<_MoodPickerSheet> {
  late MoodPreset _selectedMood;
  late bool _isCustom;
  late String _customEmoji;
  late final TextEditingController _customMoodController;
  late final TextEditingController _noteController;
  late final TextEditingController _nowPlayingTitleController;
  late final TextEditingController _nowPlayingUrlController;
  StatusDurationPreset _durationPreset = StatusDurationPreset.none;
  NowPlayingType? _nowPlayingType;
  String? _customError;
  String? _urlError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialStatus;
    final hasCustomInitial =
        initial != null && !MoodPreset.isPresetLabel(initial.moodLabel);
    _isCustom = hasCustomInitial;
    _selectedMood = hasCustomInitial
        ? MoodPreset.presets.first
        : MoodPreset.presets.firstWhere(
            (m) => m.label == initial?.moodLabel,
            orElse: () => MoodPreset.presets.first,
          );
    _customEmoji = hasCustomInitial
        ? initial.moodEmoji
        : MoodPreset.customEmojiChoices.first;
    _customMoodController = TextEditingController(
      text: hasCustomInitial ? initial.moodLabel : '',
    );
    _noteController = TextEditingController(text: initial?.statusNote ?? '');
    _nowPlayingType = initial?.nowPlayingType;
    _nowPlayingTitleController = TextEditingController(
      text: initial?.nowPlayingTitle ?? '',
    );
    _nowPlayingUrlController = TextEditingController(
      text: initial?.nowPlayingUrl ?? '',
    );
  }

  @override
  void dispose() {
    _customMoodController.dispose();
    _noteController.dispose();
    _nowPlayingTitleController.dispose();
    _nowPlayingUrlController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    MoodPreset moodToSave = _selectedMood;
    if (_isCustom) {
      final err = MoodPreset.validateCustomMood(_customMoodController.text);
      if (err != null) {
        setState(() => _customError = err);
        return;
      }
      moodToSave = MoodPreset(
        emoji: _customEmoji,
        label: _customMoodController.text.trim(),
      );
    }

    final rawUrl = _nowPlayingUrlController.text.trim();
    if (_nowPlayingType != null &&
        rawUrl.isNotEmpty &&
        !StatusCountdownMath.isValidUrl(rawUrl)) {
      setState(() => _urlError = 'Enter a valid http:// or https:// link.');
      return;
    }

    final cleanTitle = _nowPlayingTitleController.text.trim();
    final effectiveType = (_nowPlayingType != null && cleanTitle.isNotEmpty)
        ? _nowPlayingType
        : null;

    setState(() {
      _saving = true;
      _customError = null;
      _urlError = null;
    });
    try {
      await widget.onSave(
        MoodStatusDraft(
          mood: moodToSave,
          statusNote: _noteController.text,
          statusExpiresAt: _durationPreset.resolveExpiresAt(),
          nowPlayingType: effectiveType,
          nowPlayingTitle: effectiveType == null ? null : cleanTitle,
          nowPlayingUrl: (effectiveType == null || rawUrl.isEmpty)
              ? null
              : rawUrl,
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Couldn’t update your mood right now. Try again!'),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final customCount = _customMoodController.text.length;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 4, 24, 24 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('How are you feeling?', style: text.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Your partner sees this live on their dashboard.',
              style: text.bodySmall,
            ),
            const SizedBox(height: 16),
            RepaintBoundary(
              child:
                  Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final preset in MoodPreset.presets)
                            RepaintBoundary(
                              child: AnimatedScale(
                                scale: (!_isCustom && _selectedMood == preset)
                                    ? 1.035
                                    : 1,
                                duration: context.reduceMotion
                                    ? Duration.zero
                                    : 300.ms,
                                curve: context.motionCurve,
                                child: ChoiceChip(
                                  showCheckmark: false,
                                  backgroundColor: palette.background,
                                  labelStyle: text.labelMedium?.copyWith(
                                    color: palette.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  label: Text(preset.displayText),
                                  selected:
                                      !_isCustom &&
                                      _selectedMood.label == preset.label,
                                  onSelected: (_) {
                                    context.selectionFeedback();
                                    setState(() {
                                      _isCustom = false;
                                      _selectedMood = preset;
                                      _customError = null;
                                    });
                                  },
                                  selectedColor: Color.alphaBlend(
                                    palette.selectionGlow,
                                    palette.surfaceSoft,
                                  ),
                                  side: BorderSide(
                                    color:
                                        !_isCustom &&
                                            _selectedMood.label == preset.label
                                        ? palette.primary
                                        : palette.cardBorder,
                                  ),
                                  shape: const StadiumBorder(),
                                ),
                              ),
                            ),
                          ChoiceChip(
                            showCheckmark: false,
                            backgroundColor: palette.background,
                            labelStyle: text.labelMedium?.copyWith(
                              color: palette.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                            label: const Text('Custom ✏️'),
                            selected: _isCustom,
                            onSelected: (_) {
                              context.selectionFeedback();
                              setState(() {
                                _isCustom = true;
                                _customError = null;
                              });
                            },
                            selectedColor: Color.alphaBlend(
                              palette.selectionGlow,
                              palette.surfaceSoft,
                            ),
                            side: BorderSide(
                              color: _isCustom
                                  ? palette.primary
                                  : palette.cardBorder,
                            ),
                            shape: const StadiumBorder(),
                          ),
                        ],
                      )
                      .animate(
                        autoPlay: !context.reduceMotion,
                        value: context.reduceMotion ? 1 : 0,
                      )
                      .scaleXY(
                        begin: .91,
                        end: 1,
                        duration: 390.ms,
                        curve: context.motionCurve,
                      ),
            ),
            if (_isCustom) ...[
              const SizedBox(height: 16),
              Text('Choose an emoji', style: text.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final emoji in MoodPreset.customEmojiChoices)
                    InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () {
                        context.selectionFeedback();
                        setState(() => _customEmoji = emoji);
                      },
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: _customEmoji == emoji
                              ? palette.selectionGlow
                              : palette.surfaceSoft,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _customEmoji == emoji
                                ? palette.primaryDeep
                                : palette.cardBorder,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          emoji,
                          style: const TextStyle(fontSize: 19),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _customMoodController,
                maxLength: MoodPreset.maxCustomLabelLength,
                maxLengthEnforcement: MaxLengthEnforcement.enforced,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() => _customError = null),
                decoration: InputDecoration(
                  labelText: 'Custom mood',
                  hintText: 'e.g. Baking strawberry cookies',
                  prefixIcon: Padding(
                    padding: const EdgeInsets.only(left: 12, right: 6),
                    child: Text(
                      _customEmoji,
                      style: const TextStyle(fontSize: 18),
                    ),
                  ),
                  prefixIconConstraints: const BoxConstraints(minWidth: 0),
                  counterText:
                      '$customCount/${MoodPreset.maxCustomLabelLength}',
                  errorText: _customError,
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text('Auto-clear timer', style: text.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final preset in StatusDurationPreset.values)
                  ChoiceChip(
                    showCheckmark: false,
                    backgroundColor: palette.background,
                    label: Text(preset.label),
                    labelStyle: text.labelMedium?.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                    selected: _durationPreset == preset,
                    onSelected: (_) {
                      context.selectionFeedback();
                      setState(() => _durationPreset = preset);
                    },
                    selectedColor: Color.alphaBlend(
                      palette.selectionGlow,
                      palette.surfaceSoft,
                    ),
                    side: BorderSide(
                      color: _durationPreset == preset
                          ? palette.primary
                          : palette.cardBorder,
                    ),
                    shape: const StadiumBorder(),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _noteController,
              maxLength: PartnerStatus.maxNoteLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Short status note (optional)',
                hintText: 'Grabbing iced matcha, call me later…',
                prefixIcon: Icon(Icons.chat_bubble_outline_rounded, size: 18),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Vibing / Watching right now (optional)',
              style: text.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final type in NowPlayingType.values)
                  ChoiceChip(
                    showCheckmark: false,
                    backgroundColor: palette.background,
                    label: Text('${type.emoji} ${type.label}'),
                    labelStyle: text.labelMedium?.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                    selected: _nowPlayingType == type,
                    onSelected: (selected) {
                      context.selectionFeedback();
                      setState(() {
                        _nowPlayingType = selected ? type : null;
                        _urlError = null;
                      });
                    },
                    selectedColor: Color.alphaBlend(
                      palette.selectionGlow,
                      palette.surfaceSoft,
                    ),
                    side: BorderSide(
                      color: _nowPlayingType == type
                          ? palette.primary
                          : palette.cardBorder,
                    ),
                    shape: const StadiumBorder(),
                  ),
              ],
            ),
            if (_nowPlayingType != null) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _nowPlayingTitleController,
                maxLength: PartnerStatus.maxNowPlayingTitleLength,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: '${_nowPlayingType!.actionVerb}…',
                  hintText: switch (_nowPlayingType!) {
                    NowPlayingType.music => 'e.g. Laufey — From The Start',
                    NowPlayingType.watching => 'e.g. Spirited Away',
                    NowPlayingType.reading => 'e.g. Cozy mystery novel',
                  },
                  prefixIcon: Padding(
                    padding: const EdgeInsets.only(left: 12, right: 6),
                    child: Text(
                      _nowPlayingType!.emoji,
                      style: const TextStyle(fontSize: 18),
                    ),
                  ),
                  prefixIconConstraints: const BoxConstraints(minWidth: 0),
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _nowPlayingUrlController,
                maxLength: PartnerStatus.maxNowPlayingUrlLength,
                keyboardType: TextInputType.url,
                onChanged: (_) => setState(() => _urlError = null),
                decoration: InputDecoration(
                  labelText: 'Link (optional)',
                  hintText: 'https://open.spotify.com/…',
                  prefixIcon: const Icon(Icons.link_rounded, size: 18),
                  errorText: _urlError,
                ),
              ),
            ],
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _saving ? null : _submit,
              icon: _saving
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: palette.onPrimary,
                      ),
                    )
                  : const Icon(Icons.favorite_rounded, size: 18),
              label: Text(_saving ? 'Sharing…' : 'Share Mood'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PartnerNoteSheet extends StatefulWidget {
  const _PartnerNoteSheet({
    required this.partnerName,
    required this.partnerAvatar,
    this.partnerAvatarUrl,
    this.partnerBio,
    this.partnerProfilePreview,
    required this.partnerStatus,
    this.onReact,
    this.onReplyInChat,
  });

  final String partnerName;
  final AvatarPreset partnerAvatar;
  final String? partnerAvatarUrl;
  final String? partnerBio;
  final ProfilePreviewData? partnerProfilePreview;
  final PartnerStatus? partnerStatus;
  final Future<void> Function(PartnerStatus status, String emoji)? onReact;
  final Future<void> Function(String replyText, String? quotedNote)?
  onReplyInChat;

  @override
  State<_PartnerNoteSheet> createState() => _PartnerNoteSheetState();
}

class _PartnerNoteSheetState extends State<_PartnerNoteSheet> {
  final _replyController = TextEditingController();
  String? _activeReaction;
  bool _sendingReply = false;

  @override
  void initState() {
    super.initState();
    _activeReaction = widget.partnerStatus?.partnerReaction;
  }

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  Future<void> _react(String emoji) async {
    final status = widget.partnerStatus;
    if (status == null || widget.onReact == null) return;
    context.selectionFeedback();
    final previous = _activeReaction;
    setState(() => _activeReaction = previous == emoji ? null : emoji);
    try {
      await widget.onReact!(status, emoji);
    } catch (_) {
      if (mounted) {
        setState(() => _activeReaction = previous);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Couldn’t save reaction right now.')),
        );
      }
    }
  }

  Future<void> _sendReply() async {
    final text = _replyController.text.trim();
    if (text.isEmpty || _sendingReply || widget.onReplyInChat == null) return;
    context.impactFeedback();
    setState(() => _sendingReply = true);
    try {
      final quoted = widget.partnerStatus?.hasNote == true
          ? widget.partnerStatus!.statusNote!
          : widget.partnerStatus?.moodPill;
      await widget.onReplyInChat!(text, quoted);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() => _sendingReply = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Couldn’t send reply right now.')),
        );
      }
    }
  }

  Future<void> _launchNowPlaying(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Couldn’t open that link right now.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final status =
        (widget.partnerStatus != null && widget.partnerStatus!.isExpired())
        ? null
        : widget.partnerStatus;
    final countdown = status?.countdownLabel();

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 4, 24, 24 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                DearlyAvatar(
                  avatarUrl: widget.partnerAvatarUrl,
                  fallbackPreset: widget.partnerAvatar,
                  profilePreview: widget.partnerProfilePreview,
                  size: 56,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.partnerName, style: text.titleLarge),
                      if (widget.partnerBio != null &&
                          widget.partnerBio!.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          widget.partnerBio!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: palette.surfaceSoft.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: palette.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: palette.cardSurface,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: palette.cardBorder),
                        ),
                        child: Text(
                          status?.moodPill ?? 'Quiet right now',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.labelLarge?.copyWith(
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      if (countdown != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: palette.accentGlow.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '⏱ $countdown',
                            style: text.labelSmall?.copyWith(
                              color: palette.emphasis,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      if (status != null)
                        Text(
                          formatRelativeTime(status.updatedAt),
                          style: text.bodySmall?.copyWith(fontSize: 11.5),
                        ),
                    ],
                  ),
                  if (status?.hasNote == true) ...[
                    const SizedBox(height: 12),
                    Text(
                      '“${status!.statusNote!}”',
                      style: text.bodyLarge?.copyWith(
                        fontStyle: FontStyle.italic,
                        height: 1.4,
                      ),
                    ),
                  ],
                  if (status?.hasNowPlaying == true) ...[
                    const SizedBox(height: 12),
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: status!.hasNowPlayingUrl
                          ? () => _launchNowPlaying(status.nowPlayingUrl!)
                          : null,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: palette.cardSurface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: palette.cardBorder),
                        ),
                        child: Row(
                          children: [
                            Text(
                              status.nowPlayingType!.emoji,
                              style: const TextStyle(fontSize: 18),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    status.nowPlayingType!.actionVerb,
                                    style: text.labelSmall?.copyWith(
                                      color: palette.emphasis,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    status.nowPlayingTitle!,
                                    style: text.bodyMedium?.copyWith(
                                      color: palette.textPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (status.hasNowPlayingUrl)
                              Icon(
                                Icons.open_in_new_rounded,
                                size: 18,
                                color: palette.emphasis,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (status != null && widget.onReact != null) ...[
              const SizedBox(height: 16),
              Text('React to status', style: text.titleMedium),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.spaceEvenly,
                runSpacing: 8,
                children: [
                  for (final emoji in PartnerStatus.quickNoteReactions)
                    Semantics(
                      selected: _activeReaction == emoji,
                      button: true,
                      child: CozyPressScale(
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => _react(emoji),
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: _activeReaction == emoji
                                  ? palette.selectionGlow
                                  : palette.surfaceSoft,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _activeReaction == emoji
                                    ? palette.primaryDeep
                                    : palette.cardBorder,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              emoji,
                              style: const TextStyle(fontSize: 21),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
            if (widget.onReplyInChat != null) ...[
              const SizedBox(height: 18),
              Text('Reply in Chat', style: text.titleMedium),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _replyController,
                      enabled: !_sendingReply,
                      maxLength: 300,
                      minLines: 1,
                      maxLines: 3,
                      textInputAction: TextInputAction.send,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: 'Reply to ${widget.partnerName}…',
                      ),
                      onSubmitted: (_) => _sendReply(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _sendingReply ? null : _sendReply,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    child: const Icon(
                      Icons.send_rounded,
                      size: 20,
                      semanticLabel: 'Send reply',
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
