import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/notifications/notification_models.dart';
import '../../core/notifications/notification_providers.dart';
import '../../core/preferences/device_preferences_provider.dart';
import '../../core/theme/dearly_theme.dart';
import '../../core/widgets/pastel_card.dart';
import '../../core/widgets/cozy_motion.dart';
import '../monthsary/presentation/monthsary_hub_screen.dart';
import '../monthsary/presentation/widgets/monthsary_home_card.dart';
import '../onboarding/domain/couple_models.dart';
import '../onboarding/presentation/couple_state_provider.dart';
import '../settings/domain/unlink_models.dart';
import '../settings/presentation/settings_screen.dart';
import '../settings/presentation/unlink_couple_screen.dart';
import '../settings/presentation/unlink_providers.dart';
import 'domain/dashboard_models.dart';
import 'presentation/dashboard_providers.dart';
import 'presentation/widgets/countdown_section.dart';
import 'presentation/widgets/love_notes_section.dart';
import 'presentation/widgets/mood_status_section.dart';
import 'presentation/widgets/moments_inbox_sheet.dart';
import 'presentation/widgets/shared_list_section.dart';

class HomeTabScreen extends ConsumerStatefulWidget {
  const HomeTabScreen({super.key});

  @override
  ConsumerState<HomeTabScreen> createState() => _HomeTabScreenState();
}

class _HomeTabScreenState extends ConsumerState<HomeTabScreen> {
  bool _sendingBoop = false;
  bool _promptedNotificationsThisMount = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_maybePromptNotificationsOnce());
    });
  }

  Future<void> _maybePromptNotificationsOnce() async {
    if (!mounted || _promptedNotificationsThisMount) return;
    final service = ref.read(notificationServiceProvider);
    if (!service.supportsRuntimePermissionPrompt) return;
    final prefs = ref.read(devicePreferencesProvider);
    if (!prefs.notificationsEnabled || prefs.hasAskedNotificationPermission) {
      return;
    }
    _promptedNotificationsThisMount = true;

    final allow = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Stay in the loop 💕'),
        content: const Text(
          'Allow notifications so you never miss partner boops, sweet nudges, or Monthsary reminders?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Not Now'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Allow'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    final prefsNotifier = ref.read(devicePreferencesProvider.notifier);
    await prefsNotifier.setHasAskedNotificationPermission(true);

    if (allow == true) {
      final granted = await service.requestPermission();
      if (!mounted) return;
      await prefsNotifier.setNotificationsEnabled(granted);
      if (granted) {
        final updatedPrefs = ref.read(devicePreferencesProvider);
        await service.scheduleSweetNudges(
          frequency: updatedPrefs.nudgeFrequency,
          quietStartHour: updatedPrefs.quietStartHour,
          quietEndHour: updatedPrefs.quietEndHour,
          enabled: true,
        );
        final couple = ref.read(coupleSessionProvider).asData?.value.couple;
        await service.scheduleMonthsaryReminders(
          anniversaryDate: couple?.anniversaryDate,
          celebrateMonthsary: couple?.celebrateMonthsary ?? false,
          quietStartHour: updatedPrefs.quietStartHour,
          quietEndHour: updatedPrefs.quietEndHour,
          enabled: true,
        );
      }
    } else if (allow == false) {
      await prefsNotifier.setNotificationsEnabled(false);
    }
  }

  void _openMonthsaryHub() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/monthsary');
    } else {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const MonthsaryHubScreen()),
      );
    }
  }

  void _openSettings() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/settings');
    } else {
      Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));
    }
  }

  void _openUnlink() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/settings/unlink');
    } else {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const UnlinkCoupleScreen()),
      );
    }
  }

  Future<void> _sendBoop(String partnerName) async {
    if (_sendingBoop) return;
    final remaining = ref.read(boopCooldownProvider);
    if (remaining > 0) {
      _showSnack(
        'You already booped $partnerName! Try again in ${BoopCooldownMath.formatRemaining(remaining)} 💕',
      );
      return;
    }
    if (ref.read(devicePreferencesProvider).hapticsEnabled) {
      HapticFeedback.mediumImpact();
    }
    setState(() => _sendingBoop = true);
    try {
      final result = await ref
          .read(coupleNotificationsProvider.notifier)
          .sendBoop();
      if (!mounted) return;
      if (result == null) throw StateError('Boop unavailable');
      if (!result.sent) {
        final waitLabel = BoopCooldownMath.formatRemaining(
          result.retryAfterSeconds,
        );
        _showSnack(
          'Slow down lovebird! You can boop $partnerName again in $waitLabel 💕',
        );
        return;
      }
      final p = context.dearlyPalette;
      final toast = Text(
        'Booped $partnerName! 🍑💕',
        style: Theme.of(context).textTheme.titleMedium,
        textAlign: TextAlign.center,
      );
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: p.surfaceSoft,
            elevation: 0,
            shape: StadiumBorder(
              side: BorderSide(color: p.cardBorder, width: 1.2),
            ),
            duration: const Duration(milliseconds: 1800),
            content: context.reduceMotion
                ? toast
                : toast
                      .animate()
                      .slideY(
                        begin: .35,
                        end: 0,
                        duration: 320.ms,
                        curve: Curves.easeOutBack,
                      )
                      .fadeIn(duration: 180.ms),
          ),
        );
    } catch (_) {
      if (!mounted) return;
      _showSnack('Couldn’t send boop right now. Try again in a moment.');
    } finally {
      if (mounted) setState(() => _sendingBoop = false);
    }
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      ref.read(coupleSessionProvider.notifier).refresh(),
      ref.read(coupleStatusesProvider.notifier).refresh(),
      ref.read(coupleCountdownsProvider.notifier).refresh(),
      ref.read(loveNotesProvider.notifier).refresh(),
      ref.read(sharedListProvider.notifier).refresh(),
      ref.read(coupleNotificationsProvider.notifier).refresh(),
      ref.read(pendingUnlinkProvider.notifier).refresh(),
    ]);
  }

  Future<void> _runSafe(
    Future<void> Function() action,
    String errorMessage,
  ) async {
    try {
      await action();
    } catch (_) {
      if (mounted) _showSnack(errorMessage);
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(coupleSessionProvider).asData?.value;
    final unreadCount = ref.watch(unreadNotificationCountProvider);
    final boopCooldownSeconds = ref.watch(boopCooldownProvider);
    final pendingUnlink = ref.watch(pendingUnlinkProvider).asData?.value;
    final statuses =
        ref.watch(coupleStatusesProvider).asData?.value ??
        const <PartnerStatus>[];
    final countdowns =
        ref.watch(coupleCountdownsProvider).asData?.value ??
        const <CoupleCountdown>[];
    final loveNotes =
        ref.watch(loveNotesProvider).asData?.value ?? const <LoveNote>[];
    final listItems =
        ref.watch(sharedListProvider).asData?.value ?? const <SharedListItem>[];

    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    final me = session?.profile;
    final partner = session?.partnerProfile;
    final couple = session?.couple;

    final myUserId = me?.id;
    final partnerUserId =
        partner?.id ??
        (myUserId != null ? couple?.partnerIdFor(myUserId) : null);

    final myName = (me?.nickname?.isNotEmpty ?? false) ? me!.nickname! : 'You';
    final partnerName = (partner?.nickname?.isNotEmpty ?? false)
        ? partner!.nickname!
        : 'Your Partner';
    final myAvatar = AvatarPreset.fromStorageValue(me?.avatarUrl);
    final partnerAvatar = AvatarPreset.fromStorageValue(partner?.avatarUrl);

    PartnerStatus? myStatus;
    PartnerStatus? partnerStatus;
    for (final status in statuses) {
      if (myUserId != null && status.userId == myUserId) {
        myStatus = status;
      } else if (partnerUserId != null && status.userId == partnerUserId) {
        partnerStatus = status;
      } else if (partnerStatus == null && status.userId != myUserId) {
        partnerStatus = status;
      }
    }

    return DearlyBackground(
      ambient: true,
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: palette.primaryDeep,
          backgroundColor: palette.cardSurface,
          onRefresh: _refreshAll,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 112),
            children: [
              if (pendingUnlink != null && pendingUnlink.isPending) ...[
                _PendingUnlinkBanner(
                  request: pendingUnlink,
                  isRequestedByMe: pendingUnlink.isRequestedBy(myUserId),
                  partnerName: partnerName,
                  onTap: _openUnlink,
                ),
                const SizedBox(height: 14),
              ],
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Peachytwo Dearly', style: text.headlineSmall),
                        const SizedBox(height: 2),
                        Text(
                          '$myName & $partnerName',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _HeaderCircleButton(
                    tooltip: 'Notifications',
                    badgeCount: unreadCount,
                    onTap: () => MomentsInboxSheet.show(
                      context,
                      onOpenUnlink: _openUnlink,
                    ),
                    icon: unreadCount > 0
                        ? Icons.notifications_active_rounded
                        : Icons.notifications_none_rounded,
                  ),
                  const SizedBox(width: 8),
                  _HeaderCircleButton(
                    tooltip: 'Settings',
                    onTap: _openSettings,
                    icon: Icons.settings_rounded,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: _BoopPartnerPill(
                  partnerName: partnerName,
                  sending: _sendingBoop,
                  cooldownSeconds: boopCooldownSeconds,
                  onTap: () => _sendBoop(partnerName),
                ),
              ),
              const SizedBox(height: 16),
              CozyEntrance(
                child: MoodStatusSection(
                  myName: myName,
                  partnerName: partnerName,
                  myAvatar: myAvatar,
                  partnerAvatar: partnerAvatar,
                  myAvatarUrl: me?.avatarUrl,
                  partnerAvatarUrl: partner?.avatarUrl,
                  myStatus: myStatus,
                  partnerStatus: partnerStatus,
                  onUpdateMyStatus: (mood, note) => ref
                      .read(coupleStatusesProvider.notifier)
                      .setMyStatus(mood: mood, statusNote: note),
                ),
              ),
              const SizedBox(height: 16),
              CozyEntrance(
                delayMs: 60,
                child: CountdownSection(
                  coupleType: couple?.coupleType ?? CoupleType.dating,
                  anniversaryDate: couple?.anniversaryDate,
                  celebrateMonthsary: couple?.celebrateMonthsary ?? false,
                  countdowns: countdowns,
                  onUpdateAnniversary: couple == null
                      ? null
                      : ({anniversaryDate, required celebrateMonthsary}) async {
                          await ref
                              .read(coupleSessionProvider.notifier)
                              .updateCoupleDetails(
                                coupleType: couple.coupleType,
                                anniversaryDate: anniversaryDate,
                                celebrateMonthsary: celebrateMonthsary,
                              );
                        },
                  onAddCountdown:
                      ({
                        required title,
                        required targetDate,
                        required iconEmoji,
                        required isPrimary,
                      }) => ref
                          .read(coupleCountdownsProvider.notifier)
                          .addCountdown(
                            title: title,
                            targetDate: targetDate,
                            iconEmoji: iconEmoji,
                            isPrimary: isPrimary,
                          ),
                  onEditCountdown:
                      ({
                        required id,
                        required title,
                        required targetDate,
                        required iconEmoji,
                        required isPrimary,
                      }) => ref
                          .read(coupleCountdownsProvider.notifier)
                          .editCountdown(
                            id: id,
                            title: title,
                            targetDate: targetDate,
                            iconEmoji: iconEmoji,
                            isPrimary: isPrimary,
                          ),
                  onDeleteCountdown: (id) => ref
                      .read(coupleCountdownsProvider.notifier)
                      .removeCountdown(id),
                ),
              ),
              if (couple?.celebrateMonthsary == true) ...[
                const SizedBox(height: 16),
                CozyEntrance(
                  delayMs: 90,
                  child: MonthsaryHomeCard(
                    anniversaryDate: couple?.anniversaryDate,
                    onOpenHub: _openMonthsaryHub,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              CozyEntrance(
                delayMs: 120,
                child: LoveNotesSection(
                  myUserId: myUserId,
                  myName: myName,
                  partnerName: partnerName,
                  notes: loveNotes,
                  onCreateNote: (content, tint) => ref
                      .read(loveNotesProvider.notifier)
                      .postNote(content: content, paperTint: tint),
                  onToggleHeart: (note) => _runSafe(
                    () =>
                        ref.read(loveNotesProvider.notifier).toggleHeart(note),
                    'Couldn’t update heart reaction right now.',
                  ),
                  onDeleteNote: (id) => _runSafe(
                    () => ref.read(loveNotesProvider.notifier).deleteNote(id),
                    'Couldn’t delete note right now.',
                  ),
                ),
              ),
              const SizedBox(height: 16),
              CozyEntrance(
                delayMs: 180,
                child: SharedListSection(
                  items: listItems,
                  onAddItem: (title, category) => ref
                      .read(sharedListProvider.notifier)
                      .addItem(title: title, category: category),
                  onToggleItem: (item) => _runSafe(
                    () =>
                        ref.read(sharedListProvider.notifier).toggleItem(item),
                    'Couldn’t update item right now.',
                  ),
                  onDeleteItem: (id) => _runSafe(
                    () => ref.read(sharedListProvider.notifier).deleteItem(id),
                    'Couldn’t remove item right now.',
                  ),
                  onClearCompleted: () => _runSafe(
                    () =>
                        ref.read(sharedListProvider.notifier).clearCompleted(),
                    'Couldn’t clear completed items right now.',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderCircleButton extends StatelessWidget {
  const _HeaderCircleButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.badgeCount = 0,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    return Tooltip(
      message: tooltip,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: palette.cardSurface,
            shape: CircleBorder(
              side: BorderSide(color: palette.cardBorder, width: 1.2),
            ),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(
                width: 48,
                height: 48,
                child: Icon(icon, size: 22, color: palette.emphasis),
              ),
            ),
          ),
          if (badgeCount > 0)
            Positioned(
              right: 2,
              top: 2,
              child: IgnorePointer(
                child: Container(
                  constraints: const BoxConstraints(
                    minWidth: 18,
                    minHeight: 18,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(
                    color: palette.primaryDeep,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: palette.cardSurface, width: 1.6),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    badgeCount > 9 ? '9+' : '$badgeCount',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: palette.onPrimary,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BoopPartnerPill extends StatelessWidget {
  const _BoopPartnerPill({
    required this.partnerName,
    required this.sending,
    required this.cooldownSeconds,
    required this.onTap,
  });

  final String partnerName;
  final bool sending;
  final int cooldownSeconds;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final onCooldown = cooldownSeconds > 0;
    final disabled = sending || onCooldown;
    final label = sending
        ? 'Sending boop…'
        : onCooldown
        ? 'Booped · ${BoopCooldownMath.formatRemaining(cooldownSeconds)}'
        : 'Boop $partnerName';

    return CozyPressScale(
      enabled: !disabled,
      child: Opacity(
        opacity: onCooldown ? 0.72 : 1.0,
        child: Material(
          color: palette.surfaceSoft,
          shape: StadiumBorder(
            side: BorderSide(
              color: onCooldown
                  ? palette.cardBorder
                  : palette.primary.withValues(alpha: 0.55),
            ),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: disabled ? null : onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    onCooldown ? '💕' : '🍑',
                    style: const TextStyle(fontSize: 16),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.labelLarge?.copyWith(
                        color: onCooldown
                            ? palette.textSecondary
                            : palette.emphasis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PendingUnlinkBanner extends StatelessWidget {
  const _PendingUnlinkBanner({
    required this.request,
    required this.isRequestedByMe,
    required this.partnerName,
    required this.onTap,
  });

  final UnlinkRequest request;
  final bool isRequestedByMe;
  final String partnerName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: palette.surfaceSoft,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: palette.primary.withValues(alpha: 0.7),
            width: 1.4,
          ),
        ),
        child: Row(
          children: [
            const Text('🕊️', style: TextStyle(fontSize: 22)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isRequestedByMe
                        ? 'Gentle unlink check-in pending'
                        : '$partnerName asked to gently check in',
                    style: text.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isRequestedByMe
                        ? 'Tap to view status or withdraw anytime.'
                        : 'Tap to read their note and respond whenever you’re ready.',
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right_rounded, color: palette.emphasis),
          ],
        ),
      ),
    );
  }
}
