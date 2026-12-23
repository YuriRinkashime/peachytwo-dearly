import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/notifications/notification_providers.dart';
import '../../../core/notifications/sweet_nudge_scheduler.dart';
import '../../../core/preferences/device_preferences.dart';
import '../../../core/preferences/device_preferences_provider.dart';
import '../../../core/theme/dearly_theme.dart';
import '../../../core/updater/update_controller.dart';
import '../../../core/widgets/graphics_quality_picker.dart';
import '../../../core/widgets/pastel_card.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../onboarding/domain/couple_models.dart';
import '../../onboarding/presentation/couple_state_provider.dart';
import '../../onboarding/presentation/couple_type_picker.dart';
import 'unlink_providers.dart';
import 'widgets/pin_lock_overlay.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _sendingReset = false;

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
      final prefs = ref.read(devicePreferencesProvider);
      await service.scheduleSweetNudges(
        frequency: prefs.nudgeFrequency,
        quietStartHour: prefs.quietStartHour,
        quietEndHour: prefs.quietEndHour,
        enabled: true,
      );
      _showSnack('Lively notifications enabled 💕');
    } else {
      await prefsNotifier.setNotificationsEnabled(false);
      await service.cancelAllNudges();
      _showSnack('Local notifications paused.');
    }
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
    await ref
        .read(notificationServiceProvider)
        .scheduleSweetNudges(
          frequency: updated.nudgeFrequency,
          quietStartHour: updated.quietStartHour,
          quietEndHour: updated.quietEndHour,
          enabled: updated.notificationsEnabled,
        );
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
    final confirmed = await showDialog<bool>(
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
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _EditProfileSheet(
        profile: profile,
        onSave: ({required nickname, required avatarUrl, birthday}) async {
          await ref
              .read(coupleSessionProvider.notifier)
              .updateProfileDetails(
                nickname: nickname,
                avatarUrl: avatarUrl,
                birthday: birthday,
              );
          _showSnack('Profile updated 💕');
        },
      ),
    );
  }

  Future<void> _openEditCoupleSheet(CoupleSpace couple) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _EditCoupleSheet(
        couple: couple,
        onSave: ({required coupleType, anniversaryDate}) async {
          await ref
              .read(coupleSessionProvider.notifier)
              .updateCoupleDetails(
                coupleType: coupleType,
                anniversaryDate: anniversaryDate,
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
    final avatar = AvatarPreset.fromStorageValue(profile?.avatarUrl);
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
              const _SectionHeader(
                icon: Icons.person_outline_rounded,
                title: 'Profile & Account',
              ),
              PastelCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: avatar.tint,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: palette.cardBorder,
                              width: 1.4,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            avatar.emoji,
                            style: const TextStyle(fontSize: 28),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(displayName, style: text.titleLarge),
                              const SizedBox(height: 2),
                              Text(
                                email,
                                style: text.bodySmall,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (profile?.birthday != null) ...[
                                const SizedBox(height: 2),
                                Text(
                                  '🎂 ${_formatDate(profile!.birthday)}',
                                  style: text.bodySmall,
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (profile != null)
                          TextButton(
                            onPressed: () => _openEditProfileSheet(profile),
                            child: const Text('Edit'),
                          ),
                      ],
                    ),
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
              const _SectionHeader(
                icon: Icons.favorite_border_rounded,
                title: 'Our Space',
              ),
              PastelCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SettingsActionRow(
                      icon: Icons.favorite_outline_rounded,
                      title: couple != null
                          ? '${couple.coupleType.emoji} ${couple.coupleType.label}'
                          : 'Couple Details',
                      subtitle:
                          'Anniversary: ${_formatDate(couple?.anniversaryDate)}',
                      trailing: Icon(
                        Icons.edit_outlined,
                        size: 20,
                        color: palette.emphasis,
                      ),
                      onTap: couple == null
                          ? null
                          : () => _openEditCoupleSheet(couple),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 3. Visuals & Performance
              const _SectionHeader(
                icon: Icons.palette_outlined,
                title: 'Visuals & Performance',
              ),
              PastelCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Personal Theme', style: text.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      'Pick a pastel mood for your screen.',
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
              const _SectionHeader(
                icon: Icons.notifications_none_rounded,
                title: 'Lively Notifications',
              ),
              PastelCard(
                padding: const EdgeInsets.all(18),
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
              const _SectionHeader(
                icon: Icons.lock_outline_rounded,
                title: 'Privacy',
              ),
              PastelCard(
                padding: const EdgeInsets.all(18),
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
              const _SectionHeader(
                icon: Icons.system_update_rounded,
                title: 'App & Updates',
              ),
              PastelCard(
                padding: const EdgeInsets.all(18),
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
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 7. Gentle Care Zone
              const _SectionHeader(
                icon: Icons.spa_outlined,
                title: 'Unlinking',
              ),
              PastelCard(
                padding: const EdgeInsets.all(18),
                child: _SettingsActionRow(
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
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.icon});

  final IconData icon;

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
      child: Semantics(
        header: true,
        child: Row(
          children: [
            Icon(icon, size: 18, color: context.dearlyPalette.emphasis),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title.toUpperCase(),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: context.dearlyPalette.emphasis,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.9,
                ),
              ),
            ),
          ],
        ),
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
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: palette.surfaceSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 20, color: palette.primaryDeep),
            ),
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
      child: AnimatedContainer(
        duration: context.reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 180),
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

class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet({required this.profile, required this.onSave});

  final UserProfile profile;
  final Future<void> Function({
    required String nickname,
    required String avatarUrl,
    DateTime? birthday,
  })
  onSave;

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  late final TextEditingController _nicknameController;
  late AvatarPreset _avatar;
  DateTime? _birthday;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nicknameController = TextEditingController(
      text: widget.profile.nickname ?? '',
    );
    _avatar = AvatarPreset.fromStorageValue(widget.profile.avatarUrl);
    _birthday = widget.profile.birthday;
  }

  @override
  void dispose() {
    _nicknameController.dispose();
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

  Future<void> _save() async {
    final nickname = _nicknameController.text.trim();
    if (nickname.isEmpty || nickname.length > 32) {
      setState(
        () => _error = 'Please enter a nickname between 1 and 32 characters.',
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
        avatarUrl: _avatar.storageValue,
        birthday: _birthday,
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
              const SizedBox(height: 16),
              TextField(
                controller: _nicknameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nickname',
                  prefixIcon: Icon(Icons.face_retouching_natural_rounded),
                ),
              ),
              const SizedBox(height: 14),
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
              const SizedBox(height: 16),
              Text('Choose Avatar', style: text.titleSmall),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final preset in AvatarPreset.presets)
                    InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => setState(() => _avatar = preset),
                      child: Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: preset.tint,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: _avatar.id == preset.id
                                ? palette.primaryDeep
                                : palette.cardBorder,
                            width: _avatar.id == preset.id ? 2.4 : 1.2,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          preset.emoji,
                          style: const TextStyle(fontSize: 26),
                        ),
                      ),
                    ),
                ],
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
  })
  onSave;

  @override
  State<_EditCoupleSheet> createState() => _EditCoupleSheetState();
}

class _EditCoupleSheetState extends State<_EditCoupleSheet> {
  late CoupleType _coupleType;
  DateTime? _anniversaryDate;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _coupleType = widget.couple.coupleType;
    _anniversaryDate = widget.couple.anniversaryDate;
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
                          onPressed: () =>
                              setState(() => _anniversaryDate = null),
                          icon: const Icon(Icons.close_rounded, size: 18),
                        ),
                    ],
                  ),
                ),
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
