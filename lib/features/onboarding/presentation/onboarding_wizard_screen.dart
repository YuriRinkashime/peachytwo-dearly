import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/notifications/notification_providers.dart';
import '../../../core/preferences/device_preferences.dart';
import '../../../core/preferences/device_preferences_provider.dart';
import '../../../core/storage/dearly_media_service.dart';
import '../../../core/theme/dearly_theme.dart';
import '../../../core/widgets/dearly_avatar.dart';
import '../../../core/widgets/graphics_quality_picker.dart';
import '../../../core/widgets/pastel_card.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../monthsary/presentation/widgets/anniversary_monthsary_helper.dart';
import '../../settings/presentation/widgets/pin_lock_overlay.dart';
import '../domain/couple_models.dart';
import 'couple_state_provider.dart';
import 'couple_type_picker.dart';

class OnboardingWizardScreen extends ConsumerStatefulWidget {
  const OnboardingWizardScreen({super.key});

  @override
  ConsumerState<OnboardingWizardScreen> createState() =>
      _OnboardingWizardScreenState();
}

class _OnboardingWizardScreenState
    extends ConsumerState<OnboardingWizardScreen> {
  static const int _lastStep = 4;

  final _nicknameController = TextEditingController();
  final _bioController = TextEditingController();
  final _scroll = ScrollController();

  int _step = 0;
  AvatarPreset _selectedAvatar = AvatarPreset.presets.first;
  String? _customAvatarPath;
  bool _uploadingAvatar = false;
  DateTime? _birthday;
  BirthdayVisibility _birthdayVisibility = BirthdayVisibility.private;
  DearlyThemeId _selectedTheme = DearlyThemeId.strawberryMilk;
  CoupleType _selectedCoupleType = CoupleType.dating;
  DateTime? _anniversaryDate;
  bool _celebrateMonthsary = false;
  bool _saving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final session = ref.read(coupleSessionProvider).asData?.value;
    final profile = session?.profile;
    final draft = ref.read(onboardingDraftProvider);

    if (profile?.nickname != null && profile!.nickname!.isNotEmpty) {
      _nicknameController.text = profile.nickname!;
    }
    if (profile?.bio != null && profile!.bio!.isNotEmpty) {
      _bioController.text = profile.bio!;
    }
    if (DearlyMediaService.isCustomStoragePath(profile?.avatarUrl)) {
      _customAvatarPath = profile!.avatarUrl;
    } else if (profile?.avatarUrl != null) {
      _selectedAvatar = AvatarPreset.fromStorageValue(profile!.avatarUrl);
    }
    _birthday = profile?.birthday;
    _birthdayVisibility =
        profile?.birthdayVisibility ?? BirthdayVisibility.private;
    _selectedTheme = ref.read(themeControllerProvider);
    _selectedCoupleType = draft.coupleType;
    _anniversaryDate = draft.anniversaryDate;
    _celebrateMonthsary = draft.celebrateMonthsary;
  }

  @override
  void dispose() {
    _nicknameController.dispose();
    _bioController.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _uploadCustomAvatar() async {
    if (_uploadingAvatar || _saving) return;
    final userId =
        ref.read(coupleSessionProvider).asData?.value.profile?.id ??
        ref.read(currentUserProvider)?.id;
    final media = ref.read(dearlyMediaServiceProvider);
    if (userId == null || media == null) {
      setState(
        () =>
            _errorMessage = 'Photo upload requires an active cloud connection.',
      );
      return;
    }
    final picked = await media.pickCompressedImage(source: ImageSource.gallery);
    if (picked == null || !mounted) return;
    setState(() {
      _uploadingAvatar = true;
      _errorMessage = null;
    });
    try {
      final path = await media.uploadAvatar(userId: userId, file: picked);
      if (!mounted) return;
      setState(() {
        _customAvatarPath = path;
        _uploadingAvatar = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _uploadingAvatar = false;
        _errorMessage = e is StateError
            ? e.message
            : 'Couldn’t upload your photo right now.';
      });
    }
  }

  Future<void> _pickBirthday() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthday ?? DateTime(now.year - 22, now.month, now.day),
      firstDate: DateTime(1940),
      lastDate: now,
      helpText: 'Select your birthday',
    );
    if (picked != null && mounted) {
      setState(() => _birthday = picked);
    }
  }

  Future<void> _pickAnniversary() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _anniversaryDate ?? now,
      firstDate: DateTime(1970),
      lastDate: DateTime(now.year + 5, 12, 31),
      helpText: 'Select your anniversary date',
    );
    if (picked != null && mounted) {
      setState(() => _anniversaryDate = picked);
    }
  }

  void _selectTheme(DearlyThemeId theme) {
    if (theme == _selectedTheme) return;
    context.selectionFeedback();
    setState(() => _selectedTheme = theme);
    ref.read(themeControllerProvider.notifier).setTheme(theme);
  }

  Future<void> _toggleNotifications(bool enabled) async {
    ref.read(devicePreferencesProvider.notifier).hapticSelection();
    final service = ref.read(notificationServiceProvider);
    final prefsNotifier = ref.read(devicePreferencesProvider.notifier);
    if (enabled) {
      final granted = await service.requestPermission();
      await prefsNotifier.setNotificationsEnabled(granted);
      await prefsNotifier.setHasAskedNotificationPermission(true);
      if (granted) {
        final prefs = ref.read(devicePreferencesProvider);
        await service.scheduleSweetNudges(
          frequency: prefs.nudgeFrequency,
          quietStartHour: prefs.quietStartHour,
          quietEndHour: prefs.quietEndHour,
          enabled: true,
        );
      }
    } else {
      await prefsNotifier.setNotificationsEnabled(false);
      await service.cancelAllNudges();
    }
  }

  Future<void> _setupPin() async {
    final hasPin = ref.read(devicePreferencesProvider).hasPin;
    final newPin = await PinPadSheet.show(
      context,
      mode: PinPadMode.create,
      title: hasPin ? 'Change Privacy PIN' : 'Set a 4-Digit Privacy PIN',
      subtitle: 'Stored locally on this phone only — never synced.',
    );
    if (newPin == null || !mounted) return;
    await ref.read(pinLockControllerProvider.notifier).enablePin(newPin);
  }

  void _nextStep() {
    setState(() => _errorMessage = null);
    if (_step == 0) {
      final nickname = _nicknameController.text.trim();
      if (nickname.isEmpty) {
        setState(() => _errorMessage = 'Please pick a cute nickname first.');
        return;
      }
      if (nickname.length > 32) {
        setState(
          () => _errorMessage = 'Keep your nickname under 32 characters.',
        );
        return;
      }
      if (_bioController.text.trim().length > UserProfile.maxBioLength) {
        setState(
          () => _errorMessage =
              'Keep your bio under ${UserProfile.maxBioLength} characters.',
        );
        return;
      }
    }
    if (_step < _lastStep) {
      _showStep(_step + 1);
    } else {
      _finishSetup();
    }
  }

  void _showStep(int step) {
    FocusScope.of(context).unfocus();
    context.selectionFeedback();
    setState(() {
      _errorMessage = null;
      _step = step;
    });
    if (context.reduceMotion) {
      _scroll.jumpTo(0);
    } else {
      _scroll.animateTo(0, duration: 300.ms, curve: Curves.easeOutCubic);
    }
  }

  Future<void> _finishSetup() async {
    if (_saving) return;
    context.impactFeedback();
    setState(() {
      _saving = true;
      _errorMessage = null;
    });
    try {
      final bio = _bioController.text.trim();
      await ref
          .read(coupleSessionProvider.notifier)
          .completeOnboarding(
            nickname: _nicknameController.text.trim(),
            avatarUrl: _customAvatarPath ?? _selectedAvatar.storageValue,
            bio: bio.isEmpty ? null : bio,
            birthday: _birthday,
            birthdayVisibility: _birthdayVisibility,
            themeId: _selectedTheme,
            coupleType: _selectedCoupleType,
            anniversaryDate: _anniversaryDate,
            celebrateMonthsary: _anniversaryDate != null && _celebrateMonthsary,
          );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _errorMessage =
            'Couldn’t save your profile right now. Please try again.';
      });
    }
  }

  String _formatDateLabel(DateTime date) {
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

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Set up your space'),
        actions: [
          IconButton(
            tooltip: 'Sign Out',
            onPressed: _saving
                ? null
                : () => ref.read(authControllerProvider.notifier).signOut(),
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      extendBodyBehindAppBar: true,
      body: DearlyBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _StepProgressBar(currentStep: _step),
                    const SizedBox(height: 18),
                    PastelCard(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              AnimatedSwitcher(
                                duration: context.reduceMotion
                                    ? Duration.zero
                                    : 300.ms,
                                switchInCurve: Curves.easeOutCubic,
                                child: KeyedSubtree(
                                  key: ValueKey(_step),
                                  child: switch (_step) {
                                    0 => _buildProfileStep(palette, text),
                                    1 => _buildThemeStep(palette, text),
                                    2 => _buildGraphicsStep(palette, text),
                                    3 => _buildNotificationsAndPrivacyStep(
                                      palette,
                                      text,
                                    ),
                                    _ => _buildCoupleStep(palette, text),
                                  },
                                ),
                              ),
                              if (_errorMessage != null) ...[
                                const SizedBox(height: 14),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).colorScheme.error
                                        .withValues(alpha: 0.11),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Text(
                                    _errorMessage!,
                                    style: text.bodySmall?.copyWith(
                                      color: palette.textPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 22),
                              Row(
                                children: [
                                  if (_step > 0) ...[
                                    OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 14,
                                        ),
                                      ),
                                      onPressed: _saving
                                          ? null
                                          : () => _showStep(_step - 1),
                                      child: const Text('Back'),
                                    ),
                                    const SizedBox(width: 12),
                                  ],
                                  Expanded(
                                    child: FilledButton(
                                      style: FilledButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 14,
                                        ),
                                      ),
                                      onPressed: _saving ? null : _nextStep,
                                      child: _saving
                                          ? SizedBox(
                                              width: 20,
                                              height: 20,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.4,
                                                color: palette.onPrimary,
                                              ),
                                            )
                                          : Text(
                                              _step < _lastStep
                                                  ? 'Continue'
                                                  : 'Save & Pair Up',
                                              textAlign: TextAlign.center,
                                            ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        )
                        .animate(value: context.reduceMotion ? 1 : null)
                        .fadeIn(duration: 360.ms, curve: Curves.easeOutCubic)
                        .slideY(
                          begin: 0.04,
                          end: 0,
                          curve: Curves.easeOutCubic,
                        ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileStep(DearlyPalette palette, TextTheme text) {
    final activeAvatarUrl = _customAvatarPath ?? _selectedAvatar.storageValue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Tell us about you', style: text.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'Personalize your profile upfront before pairing with your partner.',
          style: text.bodyMedium,
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            DearlyAvatar(
              avatarUrl: activeAvatarUrl,
              fallbackPreset: _selectedAvatar,
              size: 62,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _uploadingAvatar || _saving
                        ? null
                        : _uploadCustomAvatar,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 42),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                    ),
                    icon: _uploadingAvatar
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.add_a_photo_outlined, size: 17),
                    label: Text(
                      _uploadingAvatar
                          ? 'Uploading…'
                          : _customAvatarPath != null
                          ? 'Change Photo'
                          : 'Upload Photo',
                    ),
                  ),
                  if (_customAvatarPath != null)
                    TextButton(
                      onPressed: () => setState(() => _customAvatarPath = null),
                      child: const Text('Use Preset'),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        TextFormField(
          key: const ValueKey('onboarding-nickname'),
          controller: _nicknameController,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Nickname',
            hintText: 'e.g. Peachy, Honey, Mochi',
            prefixIcon: Icon(Icons.face_retouching_natural_rounded),
          ),
        ),
        const SizedBox(height: 14),
        TextFormField(
          key: const ValueKey('onboarding-bio'),
          controller: _bioController,
          maxLength: UserProfile.maxBioLength,
          minLines: 2,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Short bio (optional)',
            hintText: 'Matcha lover, sunset walks & cozy nights…',
            prefixIcon: Icon(Icons.notes_rounded),
          ),
        ),
        const SizedBox(height: 12),
        _DatePickerTile(
          icon: Icons.cake_rounded,
          label: 'Birthday (optional)',
          valueText: _birthday != null
              ? _formatDateLabel(_birthday!)
              : 'Add your birthday',
          hasValue: _birthday != null,
          onTap: _pickBirthday,
          onClear: () => setState(() => _birthday = null),
        ),
        if (_birthday != null) ...[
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
                    showCheckmark: false,
                    label: Text(vis.label),
                    selected: _birthdayVisibility == vis,
                    onSelected: (_) {
                      context.selectionFeedback();
                      setState(() => _birthdayVisibility = vis);
                    },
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
        ],
        const SizedBox(height: 18),
        Text('Or choose a preset avatar', style: text.titleMedium),
        const SizedBox(height: 10),
        GridView.builder(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: AvatarPreset.presets.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            mainAxisExtent: 60 + MediaQuery.textScalerOf(context).scale(16),
          ),
          itemBuilder: (context, index) {
            final preset = AvatarPreset.presets[index];
            final selected =
                _customAvatarPath == null && _selectedAvatar.id == preset.id;
            return InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () {
                context.selectionFeedback();
                setState(() {
                  _customAvatarPath = null;
                  _selectedAvatar = preset;
                });
              },
              child: AnimatedContainer(
                duration: context.reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                decoration: BoxDecoration(
                  color: selected ? palette.surfaceSoft : palette.background,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: selected ? palette.primary : palette.cardBorder,
                    width: selected ? 2.2 : 1.2,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: preset.tint,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        preset.emoji,
                        style: const TextStyle(fontSize: 22),
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        preset.label,
                        style: text.bodySmall?.copyWith(
                          fontSize: 11,
                          fontWeight: selected
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: selected
                              ? palette.emphasis
                              : palette.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildThemeStep(DearlyPalette palette, TextTheme text) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Pick your vibe', style: text.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'Tap any palette to preview it live across the app.',
          style: text.bodyMedium,
        ),
        const SizedBox(height: 18),
        for (final themeOption in DearlyThemeId.values) ...[
          _ThemeOptionCard(
            option: themeOption,
            selected: _selectedTheme == themeOption,
            onTap: () => _selectTheme(themeOption),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _buildGraphicsStep(DearlyPalette palette, TextTheme text) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Visuals & smoothness', style: text.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'Saved just on this phone — your partner can choose their own setting.',
          style: text.bodyMedium,
        ),
        const SizedBox(height: 18),
        const GraphicsQualityPicker(wizard: true),
      ],
    );
  }

  Widget _buildNotificationsAndPrivacyStep(
    DearlyPalette palette,
    TextTheme text,
  ) {
    final prefs = ref.watch(devicePreferencesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Nudges & Privacy', style: text.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'Configure sweet reminders and an optional 4-digit PIN lock on this phone.',
          style: text.bodyMedium,
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: palette.surfaceSoft.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: palette.cardBorder),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Notifications & Sweet Nudges',
                      style: text.titleSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Partner boops, chat messages & warm reminders',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: prefs.notificationsEnabled,
                activeThumbColor: palette.primaryDeep,
                onChanged: _toggleNotifications,
              ),
            ],
          ),
        ),
        if (prefs.notificationsEnabled) ...[
          const SizedBox(height: 14),
          Text('Sweet Nudge Pace', style: text.titleSmall),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final freq in NudgeFrequency.values) ...[
                if (freq != NudgeFrequency.values.first)
                  const SizedBox(width: 8),
                Expanded(
                  child: ChoiceChip(
                    showCheckmark: false,
                    label: Text(freq.label),
                    selected: prefs.nudgeFrequency == freq,
                    onSelected: (_) {
                      ref
                          .read(devicePreferencesProvider.notifier)
                          .setNudgeFrequency(freq);
                    },
                    selectedColor: palette.surfaceSoft,
                    side: BorderSide(
                      color: prefs.nudgeFrequency == freq
                          ? palette.primary
                          : palette.cardBorder,
                    ),
                    shape: const StadiumBorder(),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(prefs.nudgeFrequency.subtitle, style: text.bodySmall),
        ],
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: palette.surfaceSoft.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: palette.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.lock_outline_rounded, color: palette.primaryDeep),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '4-Digit Privacy PIN (optional)',
                          style: text.titleSmall,
                        ),
                        Text(
                          prefs.hasPin
                              ? 'PIN lock is enabled on this device 🔒'
                              : 'Lock Dearly when returning to the app',
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _setupPin,
                      child: Text(
                        prefs.hasPin ? 'Change PIN' : 'Set Privacy PIN',
                      ),
                    ),
                  ),
                  if (prefs.hasPin) ...[
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () => ref
                          .read(pinLockControllerProvider.notifier)
                          .removePin(),
                      child: const Text('Remove'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCoupleStep(DearlyPalette palette, TextTheme text) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Your story together', style: text.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'How would you describe the two of you right now?',
          style: text.bodyMedium,
        ),
        const SizedBox(height: 18),
        CoupleTypePicker(
          value: _selectedCoupleType,
          onChanged: (type) => setState(() => _selectedCoupleType = type),
        ),
        const SizedBox(height: 18),
        _DatePickerTile(
          icon: Icons.favorite_border_rounded,
          label: 'Anniversary date (optional)',
          valueText: _anniversaryDate != null
              ? _formatDateLabel(_anniversaryDate!)
              : 'Pick a special date',
          hasValue: _anniversaryDate != null,
          onTap: _pickAnniversary,
          onClear: () => setState(() {
            _anniversaryDate = null;
            _celebrateMonthsary = false;
          }),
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
      ],
    );
  }
}

class _StepProgressBar extends StatelessWidget {
  const _StepProgressBar({required this.currentStep});
  final int currentStep;

  @override
  Widget build(BuildContext context) {
    const steps = ['Profile', 'Theme', 'Visuals', 'Care', 'Story'];
    final p = context.dearlyPalette;
    final duration = context.reduceMotion ? Duration.zero : 320.ms;
    return Semantics(
      label:
          'Step ${currentStep + 1} of ${steps.length}, ${steps[currentStep]}',
      liveRegion: true,
      excludeSemantics: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < steps.length; i++) ...[
            if (i > 0)
              AnimatedContainer(
                duration: duration,
                width: 10,
                height: 4,
                color: i <= currentStep ? p.primary : p.cardBorder,
              ),
            AnimatedContainer(
              duration: duration,
              curve: Curves.easeOutCubic,
              width: i == currentStep ? 86 : 30,
              height: 32,
              decoration: ShapeDecoration(
                shape: const StadiumBorder(),
                color: i == currentStep ? p.primary : p.surfaceSoft,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    children: [
                      AnimatedScale(
                        scale: i == currentStep ? 1.1 : .88,
                        duration: duration,
                        curve: context.motionCurve,
                        child: Icon(
                          i <= currentStep
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 16,
                          color: i == currentStep ? p.onPrimary : p.primaryDeep,
                        ),
                      ),
                      if (i == currentStep) ...[
                        const SizedBox(width: 6),
                        Text(
                          steps[i],
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: p.onPrimary,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DatePickerTile extends StatelessWidget {
  const _DatePickerTile({
    required this.icon,
    required this.label,
    required this.valueText,
    required this.hasValue,
    required this.onTap,
    required this.onClear,
  });

  final IconData icon;
  final String label;
  final String valueText;
  final bool hasValue;
  final VoidCallback onTap;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: palette.surfaceSoft.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: palette.cardBorder, width: 1.2),
        ),
        child: Row(
          children: [
            Icon(icon, color: palette.primaryDeep),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: text.bodySmall),
                  const SizedBox(height: 2),
                  Text(
                    valueText,
                    style: text.titleMedium?.copyWith(
                      color: hasValue
                          ? palette.textPrimary
                          : palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (hasValue)
              IconButton(
                tooltip: 'Clear date',
                onPressed: onClear,
                icon: Icon(Icons.close_rounded, color: palette.textSecondary),
              )
            else
              Icon(
                Icons.calendar_today_rounded,
                size: 18,
                color: palette.textSecondary,
              ),
          ],
        ),
      ),
    );
  }
}

class _ThemeOptionCard extends StatelessWidget {
  const _ThemeOptionCard({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final DearlyThemeId option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final activePalette = context.dearlyPalette;
    final preview = option.palette;
    final text = Theme.of(context).textTheme;

    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: AnimatedContainer(
        duration: context.reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: preview.cardSurface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? activePalette.primary : preview.cardBorder,
            width: selected ? 2.4 : 1.2,
          ),
        ),
        child: Row(
          children: [
            Row(
              children: [
                _SwatchDot(
                  color: preview.background,
                  border: preview.cardBorder,
                ),
                const SizedBox(width: 4),
                _SwatchDot(color: preview.primary, border: preview.cardBorder),
                const SizedBox(width: 4),
                _SwatchDot(
                  color: preview.accentGlow,
                  border: preview.cardBorder,
                ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    option.label,
                    style: text.titleMedium?.copyWith(
                      color: preview.textPrimary,
                    ),
                  ),
                  Text(
                    option.tagline,
                    style: text.bodySmall?.copyWith(
                      color: preview.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(Icons.check_circle_rounded, color: preview.primaryDeep),
          ],
        ),
      ),
    );
  }
}

class _SwatchDot extends StatelessWidget {
  const _SwatchDot({required this.color, required this.border});

  final Color color;
  final Color border;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: border, width: 1.2),
      ),
    );
  }
}
