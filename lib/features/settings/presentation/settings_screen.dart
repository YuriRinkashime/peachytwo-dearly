import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/notifications/notification_providers.dart';
import '../../../core/notifications/sweet_nudge_scheduler.dart';
import '../../../core/preferences/device_preferences.dart';
import '../../../core/preferences/device_preferences_provider.dart';
import '../../../core/storage/dearly_media_service.dart';
import '../../../core/theme/dearly_theme.dart';
import '../../../core/updater/update_controller.dart';
import '../../../core/widgets/dearly_icons.dart';
import '../../../core/widgets/dearly_preset_avatars.dart';
import '../../../core/widgets/cozy_motion.dart';
import '../../../core/widgets/dearly_avatar.dart';
import '../../../core/widgets/graphics_quality_picker.dart';
import '../../../core/widgets/home_widget_sync.dart';
import '../../../core/widgets/pastel_card.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../chat/presentation/widgets/chat_wallpaper_layer.dart';
import '../../home/domain/dashboard_models.dart';
import '../../home/presentation/dashboard_providers.dart';
import '../../monthsary/presentation/widgets/anniversary_monthsary_helper.dart';
import '../../onboarding/domain/couple_models.dart';
import '../../onboarding/presentation/couple_state_provider.dart';
import '../../onboarding/presentation/couple_type_picker.dart';
import '../../pet/presentation/pet_providers.dart';
import 'developer_feedback_screen.dart';
import 'feedback_providers.dart';
import 'unlink_providers.dart';
import 'widgets/feedback_report_sheet.dart';
import 'widgets/pin_lock_overlay.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _sendingReset = false;
  bool _deletingAccount = false;

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Not set';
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

  Future<void> _selectTheme(DearlyThemeId themeId) async {
    ref.read(devicePreferencesProvider.notifier).hapticSelection();
    try {
      await ref.read(coupleSessionProvider.notifier).updateTheme(themeId);
    } catch (_) {
      _showSnack('Previewed locally, but couldn’t save theme to cloud.');
    }
  }

  Future<void> _toggleNotifications(bool enabled) async {
    ref.read(devicePreferencesProvider.notifier).hapticSelection();
    final service = ref.read(notificationServiceProvider);
    final prefsNotifier = ref.read(devicePreferencesProvider.notifier);

    if (enabled) {
      final granted = await service.requestPermission();
      if (!granted) {
        await prefsNotifier.setNotificationsEnabled(false);
        _showSnack(
          'Notification permission was not granted. You can allow it anytime in Android settings.',
        );
        return;
      }
      await prefsNotifier.setNotificationsEnabled(true);
      await prefsNotifier.setHasAskedNotificationPermission(true);
      final prefs = ref.read(devicePreferencesProvider);
      await service.scheduleSweetNudges(
        frequency: prefs.nudgeFrequency,
        quietStartHour: prefs.quietStartHour,
        quietEndHour: prefs.quietEndHour,
        enabled: true,
      );
      final couple = ref.read(coupleSessionProvider).asData?.value.couple;
      await service.scheduleMonthsaryReminders(
        anniversaryDate: couple?.anniversaryDate,
        celebrateMonthsary: couple?.celebrateMonthsary ?? false,
        quietStartHour: prefs.quietStartHour,
        quietEndHour: prefs.quietEndHour,
        enabled: true,
      );
      final pet = ref.read(couplePetProvider).asData?.value;
      await service.syncPetCareNotifications(pet, prefs);
      _showSnack('Lively notifications enabled 💕');
    } else {
      await prefsNotifier.setNotificationsEnabled(false);
      await service.cancelAllNudges();
      await service.cancelMonthsaryReminders();
      await service.cancelPetCareNotifications();
      _showSnack('Local notifications paused.');
    }
  }

  Future<void> _togglePetReminders(bool enabled) async {
    ref.read(devicePreferencesProvider.notifier).hapticSelection();
    await ref
        .read(devicePreferencesProvider.notifier)
        .setPetRemindersEnabled(enabled);
    final updated = ref.read(devicePreferencesProvider);
    final pet = ref.read(couplePetProvider).asData?.value;
    await ref
        .read(notificationServiceProvider)
        .syncPetCareNotifications(pet, updated);
  }

  Future<void> _selectNudgeFrequency(NudgeFrequency frequency) async {
    ref.read(devicePreferencesProvider.notifier).hapticSelection();
    await ref
        .read(devicePreferencesProvider.notifier)
        .setNudgeFrequency(frequency);
    final prefs = ref.read(devicePreferencesProvider);
    await ref
        .read(notificationServiceProvider)
        .scheduleSweetNudges(
          frequency: frequency,
          quietStartHour: prefs.quietStartHour,
          quietEndHour: prefs.quietEndHour,
          enabled: prefs.notificationsEnabled,
        );
  }

  Future<void> _pickQuietHour({required bool isStart}) async {
    final prefs = ref.read(devicePreferencesProvider);
    final currentHour = isStart ? prefs.quietStartHour : prefs.quietEndHour;
    final picked = await showModalBottomSheet<int>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (context) => _HourPickerSheet(
        title: isStart ? 'Quiet Hours Start' : 'Quiet Hours End',
        selectedHour: currentHour,
      ),
    );
    if (picked == null) return;
    final newStart = isStart ? picked : prefs.quietStartHour;
    final newEnd = isStart ? prefs.quietEndHour : picked;
    await ref
        .read(devicePreferencesProvider.notifier)
        .setQuietHours(startHour: newStart, endHour: newEnd);
    final updated = ref.read(devicePreferencesProvider);
    final service = ref.read(notificationServiceProvider);
    await service.scheduleSweetNudges(
      frequency: updated.nudgeFrequency,
      quietStartHour: updated.quietStartHour,
      quietEndHour: updated.quietEndHour,
      enabled: updated.notificationsEnabled,
    );
    final couple = ref.read(coupleSessionProvider).asData?.value.couple;
    await service.scheduleMonthsaryReminders(
      anniversaryDate: couple?.anniversaryDate,
      celebrateMonthsary: couple?.celebrateMonthsary ?? false,
      quietStartHour: updated.quietStartHour,
      quietEndHour: updated.quietEndHour,
      enabled: updated.notificationsEnabled,
    );
    final pet = ref.read(couplePetProvider).asData?.value;
    await service.syncPetCareNotifications(pet, updated);
  }

  Future<void> _sendTestNudge() async {
    ref.read(devicePreferencesProvider.notifier).hapticLight();
    final msg = await ref.read(notificationServiceProvider).showTestNudge();
    _showSnack('Test nudge sent: ${msg.title}');
  }

  Future<void> _sendPasswordReset(String email) async {
    if (_sendingReset) return;
    setState(() => _sendingReset = true);
    final ok = await ref
        .read(authControllerProvider.notifier)
        .sendPasswordResetEmail(email);
    if (!mounted) return;
    setState(() => _sendingReset = false);
    if (ok) {
      _showSnack('Password reset link sent to $email');
    } else {
      _showSnack('Couldn’t send reset email right now. Please try again.');
    }
  }

  Future<void> _confirmSignOut() async {
    final confirmed = await showDearlyDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'Your couple space stays safely saved in the cloud whenever you sign back in.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(authControllerProvider.notifier).signOut();
    }
  }

  Future<void> _confirmDeleteAccount() async {
    if (_deletingAccount) return;
    final confirmed = await showDearlyDialog<bool>(
      context: context,
      builder: (_) => const _DeleteAccountConfirmDialog(),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deletingAccount = true);
    try {
      final ok = await ref
          .read(authControllerProvider.notifier)
          .deleteAccount();
      if (!mounted) return;
      if (!ok) {
        _showSnack(
          'Couldn’t delete your account right now. Please check your connection and try again.',
        );
        return;
      }
      final router = GoRouter.maybeOf(context);
      router?.go('/welcome');
    } catch (_) {
      if (mounted) {
        _showSnack('Couldn’t delete your account right now.');
      }
    } finally {
      if (mounted) setState(() => _deletingAccount = false);
    }
  }

  Future<void> _setupOrChangePin() async {
    final hasPin = ref.read(devicePreferencesProvider).hasPin;
    if (hasPin) {
      final current = await PinPadSheet.show(
        context,
        mode: PinPadMode.verify,
        title: 'Verify Current PIN',
        subtitle: 'Enter your existing 4-digit PIN first.',
      );
      if (current == null || !mounted) return;
      final valid = PinHasher.verifyPin(
        current,
        ref.read(devicePreferencesProvider).pinHash,
      );
      if (!valid) {
        _showSnack('Current PIN did not match.');
        return;
      }
    }

    if (!mounted) return;
    final newPin = await PinPadSheet.show(
      context,
      mode: PinPadMode.create,
      title: hasPin ? 'Choose New PIN' : 'Set a 4-Digit Privacy PIN',
      subtitle: 'Stored locally on this phone only — never synced.',
    );
    if (newPin == null || !mounted) return;
    await ref.read(pinLockControllerProvider.notifier).enablePin(newPin);
    _showSnack('Privacy PIN enabled on this device 🔒');
  }

  Future<void> _removePin() async {
    final current = await PinPadSheet.show(
      context,
      mode: PinPadMode.verify,
      title: 'Remove Privacy PIN',
      subtitle: 'Enter your current 4-digit PIN to disable lock.',
    );
    if (current == null || !mounted) return;
    final valid = PinHasher.verifyPin(
      current,
      ref.read(devicePreferencesProvider).pinHash,
    );
    if (!valid) {
      _showSnack('Current PIN did not match.');
      return;
    }
    await ref.read(pinLockControllerProvider.notifier).removePin();
    _showSnack('Privacy PIN removed.');
  }

  Future<void> _openEditProfileSheet(UserProfile profile) async {
    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => _EditProfileSheet(
        profile: profile,
        onSave:
            ({
              required nickname,
              required avatarUrl,
              bio,
              birthday,
              required birthdayVisibility,
            }) async {
              await ref
                  .read(coupleSessionProvider.notifier)
                  .updateProfileDetails(
                    nickname: nickname,
                    avatarUrl: avatarUrl,
                    bio: bio,
                    birthday: birthday,
                    birthdayVisibility: birthdayVisibility,
                  );
              _showSnack('Profile updated 💕');
            },
      ),
    );
  }

  Future<void> _openCustomizeHomeSheet() async {
    ref.read(devicePreferencesProvider.notifier).hapticSelection();
    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => const _CustomizeHomeSheet(),
    );
  }

  Future<void> _openHomeWidgetsSheet() async {
    ref.read(devicePreferencesProvider.notifier).hapticSelection();
    final widgetSync = ref.read(dearlyHomeWidgetSyncProvider);
    final pinSupported = await widgetSync.isRequestPinWidgetSupported();
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => _HomeWidgetsSheet(
        pinSupported: pinSupported,
        onPinWidget: (widgetId) async {
          await _syncAllHomeWidgetsNow(silent: true);
          final pinned = await widgetSync.requestPinWidget(widgetId);
          if (!mounted) return;
          if (pinned) {
            _showSnack('Requested pin for ${widgetId.title} widget ✨');
          } else {
            _showSnack(
              'Long-press your Android home screen → Widgets → Peachytwo Dearly to add ${widgetId.title}.',
            );
          }
        },
        onSyncNow: () => _syncAllHomeWidgetsNow(silent: false),
      ),
    );
  }

  Future<void> _syncAllHomeWidgetsNow({required bool silent}) async {
    final widgetSync = ref.read(dearlyHomeWidgetSyncProvider);
    final session = ref.read(coupleSessionProvider).asData?.value;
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
    final statuses =
        ref.read(coupleStatusesProvider).asData?.value ??
        const <PartnerStatus>[];
    PartnerStatus? partnerStatus;
    for (final s in statuses) {
      if (partnerUserId != null && s.userId == partnerUserId) {
        partnerStatus = s;
        break;
      } else if (partnerStatus == null && s.userId != myUserId) {
        partnerStatus = s;
      }
    }
    final countdowns =
        ref.read(coupleCountdownsProvider).asData?.value ??
        const <CoupleCountdown>[];
    final notes =
        ref.read(loveNotesProvider).asData?.value ?? const <LoveNote>[];
    final pet = ref.read(couplePetProvider).asData?.value;

    await Future.wait([
      widgetSync.syncMoodWidget(
        partnerName: partnerName,
        partnerStatus: partnerStatus,
        countdowns: countdowns,
        anniversaryDate: couple?.anniversaryDate,
        celebrateMonthsary: couple?.celebrateMonthsary ?? false,
      ),
      widgetSync.syncNoteWidget(
        latestNote: notes.isNotEmpty ? notes.first : null,
        myUserId: myUserId,
        myName: myName,
        partnerName: partnerName,
      ),
      widgetSync.syncPetWidget(pet: pet),
    ]);
    if (!silent && mounted) {
      _showSnack(
        widgetSync.isSupported
            ? 'Home screen widgets refreshed ✨'
            : 'Home screen widgets are available on Android devices.',
      );
    }
  }

  Future<void> _openEditCoupleSheet(CoupleSpace couple) async {
    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => _EditCoupleSheet(
        couple: couple,
        onSave:
            ({
              required coupleType,
              anniversaryDate,
              required celebrateMonthsary,
            }) async {
              await ref
                  .read(coupleSessionProvider.notifier)
                  .updateCoupleDetails(
                    coupleType: coupleType,
                    anniversaryDate: anniversaryDate,
                    celebrateMonthsary: celebrateMonthsary,
                  );
              _showSnack('Our space details updated ✨');
            },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final session = ref.watch(coupleSessionProvider).asData?.value;
    final prefs = ref.watch(devicePreferencesProvider);
    final activeTheme = ref.watch(themeControllerProvider);
    final pendingUnlink = ref.watch(pendingUnlinkProvider).asData?.value;
    final isDeveloper =
        ref.watch(isAppDeveloperProvider).asData?.value ?? false;
    final versionAsync = ref.watch(appVersionProvider);
    final versionText = versionAsync.maybeWhen(
      data: (v) => 'v$v',
      orElse: () => 'v$kFallbackVersion',
    );
    final isCheckingUpdate = ref.watch(
      updateControllerProvider.select((s) => s.isManualChecking),
    );

    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    final profile = session?.profile;
    final couple = session?.couple;
    final displayName = (profile?.nickname?.isNotEmpty ?? false)
        ? profile!.nickname!
        : 'You';
    final email = user?.email ?? 'Signed in';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
      ),
      body: DearlyBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
            children: [
              // 1. Profile & Account
              _SettingsGroup(
                delayMs: 0,
                icon: Icons.person_outline_rounded,
                title: 'Profile & Account',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        CozyPressScale(
                          enabled: profile != null,
                          child: Tooltip(
                            message: 'Edit profile',
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: profile == null
                                  ? null
                                  : () => _openEditProfileSheet(profile),
                              child: Stack(
                                alignment: Alignment.bottomRight,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: palette.surfaceSoft,
                                      border: Border.all(
                                        color: palette.primary,
                                        width: 2,
                                      ),
                                    ),
                                    child: DearlyAvatar(
                                      avatarUrl: profile?.avatarUrl,
                                      size: 64,
                                    ),
                                  ),
                                  if (profile != null)
                                    Container(
                                      padding: const EdgeInsets.all(5),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: palette.primary,
                                        border: Border.all(
                                          color: palette.cardSurface,
                                          width: 2,
                                        ),
                                      ),
                                      child: Icon(
                                        Icons.edit_rounded,
                                        size: 15,
                                        color: palette.onPrimary,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                displayName,
                                style: text.titleLarge,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                email,
                                style: text.bodySmall,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (profile?.hasBio == true) ...[
                                const SizedBox(height: 6),
                                Text(
                                  profile!.bio!,
                                  style: text.bodyMedium?.copyWith(
                                    color: palette.textPrimary,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (profile != null) ...[
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            profile.birthday == null
                                ? 'Birthday'
                                : '🎂 ${_formatDate(profile.birthday)}',
                            style: text.bodySmall,
                          ),
                          Tooltip(
                            message: profile.birthdayVisibility.subtitle,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: ShapeDecoration(
                                shape: const StadiumBorder(),
                                color: palette.surfaceSoft,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    profile.birthdayVisibility ==
                                            BirthdayVisibility.private
                                        ? Icons.lock_outline_rounded
                                        : Icons.people_outline_rounded,
                                    size: 15,
                                    color: palette.emphasis,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    profile.birthdayVisibility.label,
                                    style: text.labelMedium?.copyWith(
                                      color: palette.emphasis,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const Divider(height: 24),
                    _SettingsActionRow(
                      icon: Icons.mark_email_read_outlined,
                      title: 'Reset Password',
                      subtitle: 'Send a reset link to your email',
                      trailing: _sendingReset
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              Icons.chevron_right_rounded,
                              color: palette.textSecondary,
                            ),
                      onTap: user?.email == null || _sendingReset
                          ? null
                          : () => _sendPasswordReset(user!.email!),
                    ),
                    const Divider(height: 16),
                    _SettingsActionRow(
                      icon: Icons.logout_rounded,
                      title: 'Sign Out',
                      subtitle: 'Keep your space safe in the cloud',
                      onTap: _confirmSignOut,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 2. Our Space
              _SettingsGroup(
                delayMs: 45,
                icon: Icons.favorite_border_rounded,
                title: 'Our Space',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SettingsActionRow(
                      icon: Icons.favorite_outline_rounded,
                      title: couple != null
                          ? couple.coupleType.label
                          : 'Couple Details',
                      subtitle: couple?.celebrateMonthsary == true
                          ? 'Anniversary: ${_formatDate(couple?.anniversaryDate)} · Monthsaries ON'
                          : 'Anniversary: ${_formatDate(couple?.anniversaryDate)}',
                      trailing: Icon(
                        Icons.edit_outlined,
                        size: 20,
                        color: palette.emphasis,
                      ),
                      onTap: couple == null
                          ? null
                          : () => _openEditCoupleSheet(couple),
                    ),
                    if (couple?.celebrateMonthsary == true) ...[
                      const Divider(height: 16),
                      _SettingsActionRow(
                        icon: Icons.celebration_outlined,
                        title: 'Monthsary Hub',
                        subtitle:
                            'Plans, gift links, proof photos & prep tasks',
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: palette.textSecondary,
                        ),
                        onTap: () => context.push('/monthsary'),
                      ),
                    ],
                    const Divider(height: 16),
                    _SettingsActionRow(
                      icon: Icons.widgets_outlined,
                      title: 'Home Screen Widgets',
                      subtitle: 'Pin Us Right Now, Sticky Love Note & Couple Pet to your Android home screen',
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        color: palette.textSecondary,
                      ),
                      onTap: _openHomeWidgetsSheet,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 3. Appearance & Personalization
              _SettingsGroup(
                delayMs: 90,
                icon: Icons.palette_outlined,
                title: 'Appearance & Personalization',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Personal Theme', style: text.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      'Pick from 6 curated pastel moods for your screen.',
                      style: text.bodySmall,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final themeOption in DearlyThemeId.values)
                          ChoiceChip(
                            label: Text(themeOption.label),
                            selected: activeTheme == themeOption,
                            onSelected: (_) => _selectTheme(themeOption),
                            avatar: CircleAvatar(
                              radius: 8,
                              backgroundColor: themeOption.palette.primary,
                            ),
                            selectedColor: palette.surfaceSoft,
                            side: BorderSide(
                              color: activeTheme == themeOption
                                  ? palette.primary
                                  : palette.cardBorder,
                            ),
                            shape: const StadiumBorder(),
                          ),
                      ],
                    ),
                    const Divider(height: 24),
                    Text('Graphics Quality', style: text.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      'Choose how Dearly looks and moves on this phone.',
                      style: text.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    const GraphicsQualityPicker(),
                    const Divider(height: 24),
                    Text('Card Style', style: text.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      'Switch between cozy soft corners and crisp modern edges.',
                      style: text.bodySmall,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        for (
                          var i = 0;
                          i < CardCornerStyle.values.length;
                          i++
                        ) ...[
                          if (i > 0) const SizedBox(width: 10),
                          Expanded(
                            child: _CardStyleTile(
                              style: CardCornerStyle.values[i],
                              selected:
                                  prefs.cardCornerStyle ==
                                  CardCornerStyle.values[i],
                              onTap: () {
                                ref
                                    .read(devicePreferencesProvider.notifier)
                                    .hapticSelection();
                                ref
                                    .read(devicePreferencesProvider.notifier)
                                    .setCardCornerStyle(
                                      CardCornerStyle.values[i],
                                    );
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Chat Wallpaper', style: text.titleMedium),
                              const SizedBox(height: 2),
                              Text(
                                'Cozy local pattern painted behind your private chat bubbles.',
                                style: text.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            ref
                                .read(devicePreferencesProvider.notifier)
                                .hapticSelection();
                            ChatWallpaperPickerSheet.show(context);
                          },
                          child: Container(
                            width: 52,
                            height: 48,
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              color: palette.background,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: palette.primary,
                                width: 1.4,
                              ),
                            ),
                            child: ChatWallpaperLayer(
                              style: prefs.chatWallpaper,
                              preview: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final style in ChatWallpaperStyle.values)
                          ChoiceChip(
                            key: ValueKey(
                              'settings-chat-wallpaper-${style.storageValue}',
                            ),
                            label: Text(style.label),
                            selected: prefs.chatWallpaper == style,
                            onSelected: (_) {
                              ref
                                  .read(devicePreferencesProvider.notifier)
                                  .hapticSelection();
                              ref
                                  .read(devicePreferencesProvider.notifier)
                                  .setChatWallpaper(style);
                            },
                            selectedColor: palette.surfaceSoft,
                            side: BorderSide(
                              color: prefs.chatWallpaper == style
                                  ? palette.primary
                                  : palette.cardBorder,
                            ),
                            shape: const StadiumBorder(),
                          ),
                      ],
                    ),
                    const Divider(height: 24),
                    Text('Double-Tap Reaction', style: text.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      'Default emoji when you double-tap photos, voice notes, chat bubbles & doodles.',
                      style: text.bodySmall,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final emoji in kDefaultReactionChoices)
                          InkWell(
                            key: ValueKey('settings-default-reaction-$emoji'),
                            customBorder: const CircleBorder(),
                            onTap: () {
                              ref
                                  .read(devicePreferencesProvider.notifier)
                                  .hapticSelection();
                              ref
                                  .read(devicePreferencesProvider.notifier)
                                  .setDefaultReactionEmoji(emoji);
                            },
                            child: Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: prefs.defaultReactionEmoji == emoji
                                    ? palette.selectionGlow
                                    : palette.surfaceSoft,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: prefs.defaultReactionEmoji == emoji
                                      ? palette.primaryDeep
                                      : palette.cardBorder,
                                  width: prefs.defaultReactionEmoji == emoji
                                      ? 1.8
                                      : 1.1,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                emoji,
                                style: const TextStyle(fontSize: 21),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const Divider(height: 24),
                    _SettingsActionRow(
                      icon: Icons.dashboard_customize_outlined,
                      title: 'Customize Home',
                      subtitle:
                          '${prefs.visibleOptionalHomeSectionCount} of 4 optional cards shown · Us Right Now always stays visible',
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        color: palette.textSecondary,
                      ),
                      onTap: _openCustomizeHomeSheet,
                    ),
                    const Divider(height: 24),
                    _SettingsSwitchRow(
                      title: 'Gentle Haptics',
                      subtitle: 'Soft tactile taps for buttons and boops',
                      value: prefs.hapticsEnabled,
                      onChanged: (val) => ref
                          .read(devicePreferencesProvider.notifier)
                          .setHapticsEnabled(val),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 4. Lively Notifications
              _SettingsGroup(
                delayMs: 135,
                icon: Icons.notifications_none_rounded,
                title: 'Lively Notifications',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SettingsSwitchRow(
                      title: 'Partner Pings & Sweet Nudges',
                      subtitle:
                          'Allow Android notifications for boops and reminders',
                      value: prefs.notificationsEnabled,
                      onChanged: _toggleNotifications,
                    ),
                    const Divider(height: 20),
                    _SettingsSwitchRow(
                      title: 'Living Pet Care Reminders',
                      subtitle: 'Remind you when your pet gets hungry, sleepy, or returns from adventures',
                      value: prefs.petRemindersEnabled,
                      onChanged: _togglePetReminders,
                    ),
                    const Divider(height: 20),
                    Text('Random Sweet Nudges', style: text.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      'Warm little reminders to leave notes or check in.',
                      style: text.bodySmall,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        for (
                          var i = 0;
                          i < NudgeFrequency.values.length;
                          i++
                        ) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Expanded(
                            child: _SelectablePill(
                              label: NudgeFrequency.values[i].label,
                              selected:
                                  prefs.nudgeFrequency ==
                                  NudgeFrequency.values[i],
                              onTap: () => _selectNudgeFrequency(
                                NudgeFrequency.values[i],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(prefs.nudgeFrequency.subtitle, style: text.bodySmall),
                    const Divider(height: 22),
                    Text('Quiet Hours', style: text.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      'Sweet nudges never fire during your rest window.',
                      style: text.bodySmall,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _QuietHourButton(
                            label: 'Starts',
                            value: SweetNudgeScheduler.formatHour(
                              prefs.quietStartHour,
                            ),
                            onTap: () => _pickQuietHour(isStart: true),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _QuietHourButton(
                            label: 'Ends',
                            value: SweetNudgeScheduler.formatHour(
                              prefs.quietEndHour,
                            ),
                            onTap: () => _pickQuietHour(isStart: false),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: _sendTestNudge,
                      icon: const Icon(
                        Icons.notifications_active_outlined,
                        size: 18,
                      ),
                      label: const Text('Send Test Nudge'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 5. Privacy
              _SettingsGroup(
                delayMs: 180,
                icon: Icons.lock_outline_rounded,
                title: 'Privacy',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SettingsActionRow(
                      icon: Icons.pin_outlined,
                      title: '4-Digit Privacy PIN Lock',
                      subtitle: prefs.hasPin
                          ? 'Active on this device only'
                          : 'Lock Dearly when you return to the app',
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: palette.surfaceSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          prefs.hasPin ? 'On' : 'Off',
                          style: text.labelSmall?.copyWith(
                            color: palette.emphasis,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      onTap: _setupOrChangePin,
                    ),
                    if (prefs.hasPin) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _setupOrChangePin,
                              child: const Text('Change PIN'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextButton(
                              onPressed: _removePin,
                              child: const Text('Remove PIN'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 6. App & Updates
              _SettingsGroup(
                delayMs: 180,
                icon: Icons.system_update_rounded,
                title: 'App & Updates',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Peachytwo Dearly', style: text.titleMedium),
                              const SizedBox(height: 2),
                              Text(
                                'Android private release channel',
                                style: text.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        VersionPillBadge(versionLabel: versionText),
                      ],
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: palette.surfaceSoft,
                        foregroundColor: palette.textPrimary,
                      ),
                      onPressed: isCheckingUpdate
                          ? null
                          : () => ref
                                .read(updateControllerProvider.notifier)
                                .checkManually(context),
                      icon: const Icon(Icons.system_update_rounded, size: 18),
                      label: Text(
                        isCheckingUpdate ? 'Checking…' : 'Check for Updates',
                      ),
                    ),
                    const Divider(height: 22),
                    _SettingsActionRow(
                      icon: Icons.tips_and_updates_outlined,
                      title: 'Show Tips Again',
                      subtitle: 'Restore dismissed helper hints across Home, Play, Decide & Monthsary',
                      trailing: Icon(
                        Icons.refresh_rounded,
                        size: 20,
                        color: palette.emphasis,
                      ),
                      onTap: () async {
                        await ref
                            .read(devicePreferencesProvider.notifier)
                            .resetAllTips();
                        _showSnack('All helper tips restored ✨');
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 6.5 Feedback & Bug Reports (+ Developer-Only Inbox)
              _SettingsGroup(
                delayMs: 180,
                icon: Icons.feedback_outlined,
                title: 'Feedback & Bug Reports',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SettingsActionRow(
                      icon: Icons.bug_report_outlined,
                      title: 'Feedback & Bug Reports',
                      subtitle:
                          'Send a private note or bug report to the developer',
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        color: palette.textSecondary,
                      ),
                      onTap: () async {
                        final sent = await FeedbackReportSheet.show(context);
                        if (sent == true && mounted) {
                          _showSnack('Thank you! Your feedback was sent 💕');
                        }
                      },
                    ),
                    if (isDeveloper) ...[
                      const Divider(height: 18),
                      _SettingsActionRow(
                        icon: Icons.admin_panel_settings_outlined,
                        title: 'Developer Feedback Inbox',
                        subtitle:
                            'Review feedback and moderate Community reports',
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: palette.emphasis,
                        ),
                        onTap: () {
                          final router = GoRouter.maybeOf(context);
                          if (router != null) {
                            router.push('/settings/developer-feedback');
                          } else {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const DeveloperFeedbackScreen(),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 7. Gentle Care & Danger Zone
              _SettingsGroup(
                delayMs: 180,
                icon: Icons.spa_outlined,
                title: 'Danger Zone',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SettingsActionRow(
                      icon: Icons.spa_outlined,
                      title: 'Close This Chapter (Unlink Partner)',
                      subtitle: pendingUnlink == null
                          ? 'Review what happens before you send a request.'
                          : pendingUnlink.isRequestedBy(profile?.id)
                          ? 'Request pending · View or withdraw'
                          : 'Request pending · Read and respond',
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        color: palette.textSecondary,
                      ),
                      onTap: () => context.push('/settings/unlink'),
                    ),
                    const Divider(height: 20),
                    InkWell(
                      key: const ValueKey('settings-delete-account-row'),
                      borderRadius: BorderRadius.circular(16),
                      onTap: _deletingAccount ? null : _confirmDeleteAccount,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 6,
                          horizontal: 2,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.error
                                    .withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.delete_forever_outlined,
                                color: Theme.of(context).colorScheme.error,
                                size: 21,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _deletingAccount
                                        ? 'Deleting Account…'
                                        : 'Delete Account',
                                    style: text.titleSmall?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .error,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Safely unlink your space and permanently remove your account data',
                                    style: text.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (_deletingAccount)
                              const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            else
                              Icon(
                                Icons.chevron_right_rounded,
                                color: Theme.of(context).colorScheme.error,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({
    required this.title,
    required this.icon,
    required this.delayMs,
    required this.child,
  });
  final int delayMs;
  final Widget child;

  final IconData icon;

  final String title;

  @override
  Widget build(BuildContext context) {
    return CozyEntrance(
      delayMs: delayMs,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            child: Semantics(
              header: true,
              child: Row(
                children: [
                  DearlyIconBadge(size: 34, child: _settingsGlyph(icon)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title.toUpperCase(),
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: context.dearlyPalette.emphasis,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          PastelCard(
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 20),
            child: child,
          ),
        ],
      ),
    );
  }
}

class _SettingsSwitchRow extends StatelessWidget {
  const _SettingsSwitchRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: text.titleSmall),
                  const SizedBox(height: 2),
                  Text(subtitle, style: text.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Switch.adaptive(
              value: value,
              activeThumbColor: palette.primaryDeep,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsActionRow extends StatelessWidget {
  const _SettingsActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return CozyPressScale(
      enabled: onTap != null,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Row(
            children: [
              DearlyIconBadge(child: _settingsGlyph(icon)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleSmall),
                    const SizedBox(height: 2),
                    Text(subtitle, style: text.bodySmall),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectablePill extends StatelessWidget {
  const _SelectablePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? palette.primary : palette.surfaceSoft,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? palette.primary : palette.cardBorder,
            width: 1.2,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            fontSize: 13,
            color: selected ? palette.onPrimary : palette.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _QuietHourButton extends StatelessWidget {
  const _QuietHourButton({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: palette.surfaceSoft.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: palette.cardBorder, width: 1.2),
        ),
        child: Row(
          children: [
            Icon(Icons.bedtime_outlined, size: 18, color: palette.primaryDeep),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: text.bodySmall?.copyWith(fontSize: 11)),
                  Text(value, style: text.titleSmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HourPickerSheet extends StatelessWidget {
  const _HourPickerSheet({required this.title, required this.selectedHour});

  final String title;
  final int selectedHour;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.56,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: 24,
                itemBuilder: (context, hour) {
                  final selected = hour == selectedHour;
                  return ListTile(
                    title: Text(SweetNudgeScheduler.formatHour(hour)),
                    trailing: selected
                        ? Icon(
                            Icons.check_circle_rounded,
                            color: palette.primaryDeep,
                          )
                        : null,
                    onTap: () => Navigator.of(context).pop(hour),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditProfileSheet extends ConsumerStatefulWidget {
  const _EditProfileSheet({required this.profile, required this.onSave});

  final UserProfile profile;
  final Future<void> Function({
    required String nickname,
    required String avatarUrl,
    String? bio,
    DateTime? birthday,
    required BirthdayVisibility birthdayVisibility,
  })
  onSave;

  @override
  ConsumerState<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends ConsumerState<_EditProfileSheet> {
  late final TextEditingController _nicknameController;
  late final TextEditingController _bioController;
  late AvatarPreset _avatar;
  String? _customAvatarPath;
  DateTime? _birthday;
  late BirthdayVisibility _birthdayVisibility;
  bool _uploadingPhoto = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nicknameController = TextEditingController(
      text: widget.profile.nickname ?? '',
    );
    _bioController = TextEditingController(text: widget.profile.bio ?? '');
    if (DearlyMediaService.isCustomStoragePath(widget.profile.avatarUrl)) {
      _customAvatarPath = widget.profile.avatarUrl;
      _avatar = AvatarPreset.presets.first;
    } else {
      _customAvatarPath = null;
      _avatar = AvatarPreset.fromStorageValue(widget.profile.avatarUrl);
    }
    _birthday = widget.profile.birthday;
    _birthdayVisibility = widget.profile.birthdayVisibility;
  }

  @override
  void dispose() {
    _nicknameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _pickBirthday() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthday ?? DateTime(now.year - 22, now.month, now.day),
      firstDate: DateTime(1940),
      lastDate: now,
    );
    if (picked != null && mounted) {
      setState(() => _birthday = picked);
    }
  }

  Future<void> _uploadCustomPhoto() async {
    if (_uploadingPhoto || _saving) return;
    final media = ref.read(dearlyMediaServiceProvider);
    if (media == null) {
      setState(
        () => _error = 'Photo upload requires an active cloud connection.',
      );
      return;
    }
    final picked = await media.pickCompressedImage(source: ImageSource.gallery);
    if (picked == null || !mounted) return;
    setState(() {
      _uploadingPhoto = true;
      _error = null;
    });
    try {
      final path = await media.uploadAvatar(
        userId: widget.profile.id,
        file: picked,
      );
      if (!mounted) return;
      setState(() {
        _customAvatarPath = path;
        _uploadingPhoto = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _uploadingPhoto = false;
        _error = e is StateError
            ? e.message
            : 'Couldn’t upload your photo right now.';
      });
    }
  }

  Future<void> _save() async {
    final nickname = _nicknameController.text.trim();
    if (nickname.isEmpty || nickname.length > 32) {
      setState(
        () => _error = 'Please enter a nickname between 1 and 32 characters.',
      );
      return;
    }
    final bio = _bioController.text.trim();
    if (bio.length > UserProfile.maxBioLength) {
      setState(
        () => _error =
            'Keep your bio under ${UserProfile.maxBioLength} characters.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(
        nickname: nickname,
        avatarUrl: _customAvatarPath ?? _avatar.storageValue,
        bio: bio.isEmpty ? null : bio,
        birthday: _birthday,
        birthdayVisibility: _birthdayVisibility,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Couldn’t save changes right now. Please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final activeAvatarUrl = _customAvatarPath ?? _avatar.storageValue;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          4,
          24,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Edit Your Profile', style: text.titleLarge),
              const SizedBox(height: 14),
              Row(
                children: [
                  DearlyAvatar(
                    avatarUrl: activeAvatarUrl,
                    fallbackPreset: _avatar,
                    size: 64,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _uploadingPhoto || _saving
                              ? null
                              : _uploadCustomPhoto,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 42),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                          ),
                          icon: _uploadingPhoto
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(
                                  Icons.add_a_photo_outlined,
                                  size: 17,
                                ),
                          label: Text(
                            _uploadingPhoto
                                ? 'Uploading…'
                                : _customAvatarPath != null
                                ? 'Change Photo'
                                : 'Upload Photo',
                          ),
                        ),
                        if (_customAvatarPath != null)
                          TextButton(
                            onPressed: _saving
                                ? null
                                : () =>
                                      setState(() => _customAvatarPath = null),
                            child: const Text('Use Preset'),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _nicknameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nickname',
                  prefixIcon: Icon(Icons.face_retouching_natural_rounded),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _bioController,
                maxLength: UserProfile.maxBioLength,
                minLines: 2,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Bio (optional)',
                  hintText: 'A tiny note about you…',
                  prefixIcon: Icon(Icons.notes_rounded),
                ),
              ),
              const SizedBox(height: 10),
              InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: _pickBirthday,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surfaceSoft.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: palette.cardBorder),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.cake_rounded, color: palette.primaryDeep),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _birthday != null
                              ? 'Birthday: ${formatSqlDate(_birthday!)}'
                              : 'Add birthday (optional)',
                          style: text.titleSmall,
                        ),
                      ),
                      if (_birthday != null)
                        IconButton(
                          tooltip: 'Clear birthday',
                          onPressed: () => setState(() => _birthday = null),
                          icon: const Icon(Icons.close_rounded, size: 18),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text('Birthday Visibility', style: text.titleSmall),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (final vis in BirthdayVisibility.values) ...[
                    if (vis != BirthdayVisibility.values.first)
                      const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: Text(vis.label),
                        selected: _birthdayVisibility == vis,
                        onSelected: (_) =>
                            setState(() => _birthdayVisibility = vis),
                        selectedColor: palette.surfaceSoft,
                        side: BorderSide(
                          color: _birthdayVisibility == vis
                              ? palette.primary
                              : palette.cardBorder,
                        ),
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              Text('Or Pick a Preset Avatar', style: text.titleSmall),
              const SizedBox(height: 10),
              DearlyPresetPicker(
                selected: _customAvatarPath == null ? _avatar : null,
                onSelect: (preset) => setState(() {
                  _customAvatarPath = null;
                  _avatar = preset;
                }),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: text.bodySmall?.copyWith(color: palette.primaryDeep),
                ),
              ],
              const SizedBox(height: 18),
              FilledButton(
                onPressed: (_saving || _uploadingPhoto) ? null : _save,
                child: _saving
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: palette.onPrimary,
                        ),
                      )
                    : const Text('Save Profile'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditCoupleSheet extends StatefulWidget {
  const _EditCoupleSheet({required this.couple, required this.onSave});

  final CoupleSpace couple;
  final Future<void> Function({
    required CoupleType coupleType,
    DateTime? anniversaryDate,
    required bool celebrateMonthsary,
  })
  onSave;

  @override
  State<_EditCoupleSheet> createState() => _EditCoupleSheetState();
}

class _EditCoupleSheetState extends State<_EditCoupleSheet> {
  late CoupleType _coupleType;
  DateTime? _anniversaryDate;
  late bool _celebrateMonthsary;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _coupleType = widget.couple.coupleType;
    _anniversaryDate = widget.couple.anniversaryDate;
    _celebrateMonthsary = widget.couple.celebrateMonthsary;
  }

  Future<void> _pickAnniversary() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _anniversaryDate ?? now,
      firstDate: DateTime(1970),
      lastDate: DateTime(now.year + 5, 12, 31),
    );
    if (picked != null && mounted) {
      setState(() => _anniversaryDate = picked);
    }
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(
        coupleType: _coupleType,
        anniversaryDate: _anniversaryDate,
        celebrateMonthsary: _anniversaryDate != null && _celebrateMonthsary,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Couldn’t update your space details right now.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Edit Our Space', style: text.titleLarge),
              const SizedBox(height: 14),
              CoupleTypePicker(
                value: _coupleType,
                onChanged: (value) => setState(() => _coupleType = value),
              ),
              const SizedBox(height: 14),
              InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: _pickAnniversary,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surfaceSoft.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: palette.cardBorder),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.favorite_border_rounded,
                        color: palette.primaryDeep,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _anniversaryDate != null
                              ? 'Anniversary: ${formatSqlDate(_anniversaryDate!)}'
                              : 'Set anniversary date (optional)',
                          style: text.titleSmall,
                        ),
                      ),
                      if (_anniversaryDate != null)
                        IconButton(
                          tooltip: 'Clear anniversary',
                          onPressed: () => setState(() {
                            _anniversaryDate = null;
                            _celebrateMonthsary = false;
                          }),
                          icon: const Icon(Icons.close_rounded, size: 18),
                        ),
                    ],
                  ),
                ),
              ),
              if (_anniversaryDate != null) ...[
                const SizedBox(height: 12),
                AnniversaryMonthsaryHelper(
                  anniversaryDate: _anniversaryDate!,
                  celebrateMonthsary: _celebrateMonthsary,
                  onCelebrateMonthsaryChanged: (v) =>
                      setState(() => _celebrateMonthsary = v),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: text.bodySmall?.copyWith(color: palette.primaryDeep),
                ),
              ],
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: palette.onPrimary,
                        ),
                      )
                    : const Text('Save Changes'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeWidgetsSheet extends StatefulWidget {
  const _HomeWidgetsSheet({
    required this.pinSupported,
    required this.onPinWidget,
    required this.onSyncNow,
  });

  final bool pinSupported;
  final Future<void> Function(DearlyHomeWidgetId widgetId) onPinWidget;
  final Future<void> Function() onSyncNow;

  @override
  State<_HomeWidgetsSheet> createState() => _HomeWidgetsSheetState();
}

class _HomeWidgetsSheetState extends State<_HomeWidgetsSheet> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() task) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await task();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Android Home Screen Widgets', style: text.titleLarge),
              const SizedBox(height: 6),
              Text(
                widget.pinSupported
                    ? 'Pin your favorite couple widgets in one tap, or add them anytime from your home screen widget picker.'
                    : 'Long-press an empty space on your Android home screen → tap Widgets → choose Peachytwo Dearly.',
                style: text.bodyMedium,
              ),
              const SizedBox(height: 16),
              for (final item in DearlyHomeWidgetId.values) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: palette.surfaceSoft.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: palette.cardBorder),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: palette.cardSurface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: palette.cardBorder),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          item.emoji,
                          style: const TextStyle(fontSize: 22),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item.title, style: text.titleSmall),
                            const SizedBox(height: 2),
                            Text(item.subtitle, style: text.bodySmall),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _busy
                            ? null
                            : () => _run(() => widget.onPinWidget(item)),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(64, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        child: Text(widget.pinSupported ? 'Pin' : 'How'),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _run(widget.onSyncNow),
                icon: const Icon(Icons.sync_rounded, size: 18),
                label: Text(_busy ? 'Syncing…' : 'Sync Widgets Now'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardStyleTile extends StatelessWidget {
  const _CardStyleTile({
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final CardCornerStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Material(
      color: selected ? palette.surfaceSoft : palette.background,
      borderRadius: BorderRadius.circular(style.radius),
      child: InkWell(
        key: ValueKey('settings-card-style-${style.storageValue}'),
        borderRadius: BorderRadius.circular(style.radius),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(style.radius),
            border: Border.all(
              color: selected ? palette.primaryDeep : palette.cardBorder,
              width: selected ? 1.8 : 1.1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 22,
                    height: 16,
                    decoration: BoxDecoration(
                      color: palette.cardSurface,
                      borderRadius: BorderRadius.circular(
                        style == CardCornerStyle.cozy ? 8 : 4,
                      ),
                      border: Border.all(
                        color: selected
                            ? palette.primaryDeep
                            : palette.textSecondary,
                        width: 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      style.label,
                      style: text.titleSmall?.copyWith(
                        color: selected
                            ? palette.emphasis
                            : palette.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                style.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(fontSize: 11.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CustomizeHomeSheet extends ConsumerWidget {
  const _CustomizeHomeSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(devicePreferencesProvider);
    final notifier = ref.read(devicePreferencesProvider.notifier);
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Customize Home', style: text.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Choose which optional cards show on your Home tab on this device. Us Right Now always stays visible 💕',
              style: text.bodySmall,
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: palette.surfaceSoft.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: palette.cardBorder),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 18,
                    color: palette.emphasis,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Us Right Now (Mood & Status) · Always Visible',
                      style: text.labelLarge?.copyWith(color: palette.emphasis),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _HomeToggleTile(
              key: const ValueKey('home-toggle-couple-pet'),
              title: 'Couple Pet Card',
              subtitle: 'Quick status & tap-through to your shared pet',
              value: prefs.showHomeCouplePet,
              onChanged: (v) {
                notifier.hapticSelection();
                notifier.setShowHomeCouplePet(v);
              },
            ),
            const Divider(height: 14),
            _HomeToggleTile(
              key: const ValueKey('home-toggle-monthsary'),
              title: 'Monthsary Card',
              subtitle:
                  'Monthly milestone reminder when Monthsaries are enabled',
              value: prefs.showHomeMonthsary,
              onChanged: (v) {
                notifier.hapticSelection();
                notifier.setShowHomeMonthsary(v);
              },
            ),
            const Divider(height: 14),
            _HomeToggleTile(
              key: const ValueKey('home-toggle-latest-doodle'),
              title: 'Latest Doodle Card',
              subtitle: 'Pinned couple drawing polaroid on Home',
              value: prefs.showHomeLatestDoodle,
              onChanged: (v) {
                notifier.hapticSelection();
                notifier.setShowHomeLatestDoodle(v);
              },
            ),
            const Divider(height: 14),
            _HomeToggleTile(
              key: const ValueKey('home-toggle-quick-list'),
              title: 'Quick-List Card',
              subtitle: 'Shared groceries, errands & little to-dos',
              value: prefs.showHomeQuickList,
              onChanged: (v) {
                notifier.hapticSelection();
                notifier.setShowHomeQuickList(v);
              },
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeToggleTile extends StatelessWidget {
  const _HomeToggleTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return _SettingsSwitchRow(
      title: title,
      subtitle: subtitle,
      value: value,
      onChanged: onChanged,
    );
  }
}

Widget _settingsGlyph(IconData icon) => switch (icon) {
  Icons.notifications_none_rounded => const DearlyIcon(DearlyGlyph.bell),
  Icons.mark_email_read_outlined => const DearlyIcon(DearlyGlyph.letter),
  Icons.lock_outline_rounded ||
  Icons.pin_outlined => const DearlyIcon(DearlyGlyph.lock),
  Icons.favorite_border_rounded ||
  Icons.favorite_outline_rounded => const DearlyIcon(DearlyGlyph.heart),
  Icons.celebration_outlined => const DearlyIcon(DearlyGlyph.gift),
  Icons.feedback_outlined => const DearlyIcon(DearlyGlyph.chat),
  Icons.tips_and_updates_outlined => const DearlyIcon(DearlyGlyph.star),
  Icons.dashboard_customize_outlined => const DearlyIcon(DearlyGlyph.home),
  _ => Icon(icon),
};

class _DeleteAccountConfirmDialog extends StatefulWidget {
  const _DeleteAccountConfirmDialog();

  @override
  State<_DeleteAccountConfirmDialog> createState() =>
      _DeleteAccountConfirmDialogState();
}

class _DeleteAccountConfirmDialogState
    extends State<_DeleteAccountConfirmDialog> {
  final _controller = TextEditingController();

  bool get _canConfirm => _controller.text.trim().toUpperCase() == 'DELETE';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final errorColor = Theme.of(context).colorScheme.error;
    final text = Theme.of(context).textTheme;

    return AlertDialog(
      title: const Text('Delete Account Permanently?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'This permanently removes your profile and the shared space for both of you, including notes and chat. Your partner keeps their account. You can’t undo this.',
              style: text.bodyMedium,
            ),
            const SizedBox(height: 14),
            Text(
              'Type DELETE below to confirm:',
              style: text.labelLarge?.copyWith(color: errorColor),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('delete-account-confirm-field'),
              controller: _controller,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(hintText: 'DELETE'),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('delete-account-confirm-btn'),
          style: FilledButton.styleFrom(
            backgroundColor: errorColor,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: _canConfirm ? () => Navigator.of(context).pop(true) : null,
          child: const Text('Delete Account'),
        ),
      ],
    );
  }
}
