import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/dearly_theme.dart';
import '../../../core/widgets/graphics_quality_picker.dart';
import '../../../core/widgets/pastel_card.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../monthsary/presentation/widgets/anniversary_monthsary_helper.dart';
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
  final _nicknameController = TextEditingController();
  final _scroll = ScrollController();

  int _step = 0;
  AvatarPreset _selectedAvatar = AvatarPreset.presets.first;
  DateTime? _birthday;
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
    if (profile?.avatarUrl != null) {
      _selectedAvatar = AvatarPreset.fromStorageValue(profile!.avatarUrl);
    }
    _birthday = profile?.birthday;
    _selectedTheme = ref.read(themeControllerProvider);
    _selectedCoupleType = draft.coupleType;
    _anniversaryDate = draft.anniversaryDate;
    _celebrateMonthsary = draft.celebrateMonthsary;
  }

  @override
  void dispose() {
    _nicknameController.dispose();
    _scroll.dispose();
    super.dispose();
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
    HapticFeedback.selectionClick();
    setState(() => _selectedTheme = theme);
    ref.read(themeControllerProvider.notifier).setTheme(theme);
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
    }
    if (_step < 3) {
      _showStep(_step + 1);
    } else {
      _finishSetup();
    }
  }

  void _showStep(int step) {
    FocusScope.of(context).unfocus();
    HapticFeedback.selectionClick();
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
    HapticFeedback.lightImpact();
    setState(() {
      _saving = true;
      _errorMessage = null;
    });
    try {
      await ref
          .read(coupleSessionProvider.notifier)
          .completeOnboarding(
            nickname: _nicknameController.text.trim(),
            avatarUrl: _selectedAvatar.storageValue,
            birthday: _birthday,
            themeId: _selectedTheme,
            coupleType: _selectedCoupleType,
            anniversaryDate: _anniversaryDate,
            celebrateMonthsary:
                _anniversaryDate != null && _celebrateMonthsary,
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
                                              _step < 3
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Tell us about you', style: text.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'Choose a nickname and a little face to go with it.',
          style: text.bodyMedium,
        ),
        const SizedBox(height: 20),
        TextFormField(
          controller: _nicknameController,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: 'Nickname',
            hintText: 'e.g. Peachy, Honey, Mochi',
            prefixIcon: Icon(Icons.face_retouching_natural_rounded),
          ),
        ),
        const SizedBox(height: 16),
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
        const SizedBox(height: 20),
        Text('Choose your avatar', style: text.titleMedium),
        const SizedBox(height: 12),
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
            final selected = _selectedAvatar.id == preset.id;
            return InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () {
                if (selected) return;
                HapticFeedback.selectionClick();
                setState(() => _selectedAvatar = preset);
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
    const steps = ['Profile', 'Theme', 'Visuals', 'Story'];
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
                width: 14,
                height: 4,
                color: i <= currentStep ? p.primary : p.cardBorder,
              ),
            AnimatedContainer(
              duration: duration,
              curve: Curves.easeOutCubic,
              width: i == currentStep ? 94 : 34,
              height: 34,
              decoration: ShapeDecoration(
                shape: const StadiumBorder(),
                color: i == currentStep ? p.primary : p.surfaceSoft,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  children: [
                    AnimatedScale(
                      scale: i == currentStep ? 1.1 : .88,
                      duration: duration,
                      curve: Curves.easeOutBack,
                      child: Icon(
                        i <= currentStep
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 18,
                        color: i == currentStep ? p.onPrimary : p.primaryDeep,
                      ),
                    ),
                    if (i == currentStep) ...[
                      const SizedBox(width: 7),
                      Text(
                        steps[i],
                        style: Theme.of(context).textTheme.labelLarge
                            ?.copyWith(color: p.onPrimary),
                      ),
                    ],
                  ],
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
