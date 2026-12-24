import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/preferences/device_preferences_provider.dart';
import '../../../core/theme/dearly_theme.dart';
import '../../../core/widgets/cozy_motion.dart';
import '../../../core/widgets/pastel_card.dart';
import '../../onboarding/presentation/couple_state_provider.dart';
import '../domain/pet_models.dart';
import 'pet_providers.dart';
import 'widgets/couple_pet_illustration.dart';

class CouplePetScreen extends ConsumerStatefulWidget {
  const CouplePetScreen({super.key});

  @override
  ConsumerState<CouplePetScreen> createState() => _CouplePetScreenState();
}

class _CouplePetScreenState extends ConsumerState<CouplePetScreen> {
  PetSpecies _adoptSpecies = PetSpecies.peachCat;
  final _nameController = TextEditingController(text: 'Mochi');
  bool _busy = false;
  (int, PetCareAction)? _reaction;
  Timer? _tickTimer;

  @override
  void initState() {
    super.initState();
    _tickTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _nameController.dispose();
    super.dispose();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message)),
        snackBarAnimationStyle: context.reduceMotion
            ? AnimationStyle.noAnimation
            : null,
      );
  }

  Future<void> _adopt() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      _showSnack('Give your little buddy a sweet name first!');
      return;
    }
    if (_busy) return;
    ref.read(devicePreferencesProvider.notifier).hapticLight();
    setState(() => _busy = true);
    try {
      await ref
          .read(couplePetProvider.notifier)
          .adoptOrRename(species: _adoptSpecies, name: name);
      _showSnack('Welcome home, $name! 🥚💕');
    } catch (_) {
      _showSnack('Couldn’t adopt your pet right now. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _renamePet(CouplePet pet) async {
    final controller = TextEditingController(text: pet.name);
    final newName = await showDearlyDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rename Couple Pet'),
        content: TextField(
          controller: controller,
          maxLength: CouplePet.maxNameLength,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Pet name…'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (newName == null || newName.isEmpty || !mounted) return;
    try {
      await ref
          .read(couplePetProvider.notifier)
          .adoptOrRename(species: pet.species, name: newName);
      _showSnack('Renamed to $newName 💕');
    } catch (_) {
      _showSnack('Couldn’t rename pet right now.');
    }
  }

  Future<void> _care(CouplePet pet, PetCareAction action) async {
    if (_busy) return;
    final cooldown = CouplePetMath.remainingCooldownSeconds(pet, action);
    if (cooldown > 0) {
      _showSnack(
        '${pet.name} is resting — try ${action.label.toLowerCase()} again in ${CouplePetMath.formatCooldown(cooldown)}.',
      );
      return;
    }
    if (action == PetCareAction.feed && pet.treats < 1) {
      _showSnack(
        'Out of Peach Treats! Answer a Daily Question or write a Love Note to earn +1 🍑',
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final result = await ref.read(couplePetProvider.notifier).care(action);
      if (!mounted) return;
      if (!result.ok) {
        if (result.reason == 'no_treats') {
          _showSnack(
            'Need 1 Peach Treat to feed! Earn treats from Daily Questions & Love Notes 🍑',
          );
        } else {
          _showSnack(
            '${pet.name} is still cozy — ready again in ${CouplePetMath.formatCooldown(result.retryAfterSeconds)}.',
          );
        }
        return;
      }
      ref.read(devicePreferencesProvider.notifier).hapticLight();
      _reaction = ((_reaction?.$1 ?? 0) + 1, action);
      if (result.evolved) {
        _showSnack(
          '✨ ${pet.name} evolved into a ${result.pet?.stage.label ?? 'new stage'}! (+${result.xpGained} XP)',
        );
      } else {
        _showSnack(
          '${action.emoji} ${pet.name} loved that! (+${result.xpGained} XP)',
        );
      }
    } catch (_) {
      _showSnack('Couldn’t reach your pet right now. Try again in a moment.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleAccessory(CouplePet pet, PetAccessory accessory) async {
    if (!accessory.isUnlockedFor(pet.xp)) {
      _showSnack('Unlocks at ${accessory.requiredXp} XP!');
      return;
    }
    ref.read(devicePreferencesProvider.notifier).hapticSelection();
    final next = pet.accessory == accessory ? null : accessory;
    try {
      await ref.read(couplePetProvider.notifier).equipAccessory(next);
    } catch (_) {
      _showSnack('Couldn’t update accessory right now.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final petAsync = ref.watch(couplePetProvider);
    final session = ref.watch(coupleSessionProvider).asData?.value;
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    final pet = petAsync.asData?.value;
    final me = session?.profile;
    final partner = session?.partnerProfile;
    final myName = (me?.nickname?.isNotEmpty ?? false) ? me!.nickname! : 'You';
    final partnerName = (partner?.nickname?.isNotEmpty ?? false)
        ? partner!.nickname!
        : 'Your Partner';

    return Scaffold(
      appBar: AppBar(
        title: Text(pet?.name ?? 'Couple Pet'),
        actions: [
          if (pet != null)
            IconButton(
              tooltip: 'Rename pet',
              onPressed: () => _renamePet(pet),
              icon: const Icon(Icons.edit_rounded),
            ),
        ],
      ),
      body: DearlyBackground(
        ambient: true,
        child: SafeArea(
          top: false,
          child: petAsync.isLoading && pet == null
              ? Center(
                  child: Text(
                    'Checking in on your pet…',
                    style: text.bodyMedium,
                  ),
                )
              : RefreshIndicator(
                  color: palette.primaryDeep,
                  backgroundColor: palette.cardSurface,
                  onRefresh: () =>
                      ref.read(couplePetProvider.notifier).refresh(),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
                    children: [
                      if (pet == null)
                        _buildAdoptionView(context, palette, text)
                      else
                        ..._buildHabitatView(
                          context,
                          pet: pet,
                          myUserId: me?.id,
                          myName: myName,
                          partnerName: partnerName,
                          palette: palette,
                          text: text,
                        ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildAdoptionView(
    BuildContext context,
    DearlyPalette palette,
    TextTheme text,
  ) {
    return CozyEntrance(
      child: PastelCard(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: CouplePetIllustration(
                species: _adoptSpecies,
                stage: PetStage.baby,
                size: 124,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Adopt Your Shared Pet',
              style: text.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'Pick a companion to hatch together. Feed, cuddle, play, and tuck them in — they never die, just get sleepy when missed!',
              style: text.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              mainAxisExtent: 96 + MediaQuery.textScalerOf(context).scale(50),
              children: [
                for (final species in PetSpecies.values)
                  InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: () {
                      ref
                          .read(devicePreferencesProvider.notifier)
                          .hapticSelection();
                      setState(() => _adoptSpecies = species);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _adoptSpecies == species
                            ? Color.alphaBlend(
                                palette.selectionGlow,
                                palette.surfaceSoft,
                              )
                            : palette.surfaceSoft.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: _adoptSpecies == species
                              ? palette.primaryDeep
                              : palette.cardBorder,
                          width: _adoptSpecies == species ? 1.8 : 1.1,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CouplePetIllustration(
                            species: species,
                            stage: PetStage.baby,
                            size: 62,
                            animate: false,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            species.label,
                            style: text.titleSmall,
                            textAlign: TextAlign.center,
                          ),
                          Text(
                            species.tagline,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(fontSize: 11),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _nameController,
              maxLength: CouplePet.maxNameLength,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Pet Name',
                hintText: 'e.g. Mochi, Peachy, Boba…',
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy ? null : _adopt,
              icon: const Icon(Icons.favorite_rounded, size: 19),
              label: Text(_busy ? 'Adopting…' : 'Adopt Together'),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildHabitatView(
    BuildContext context, {
    required CouplePet pet,
    required String? myUserId,
    required String myName,
    required String partnerName,
    required DearlyPalette palette,
    required TextTheme text,
  }) {
    final stats = CouplePetMath.effectiveStats(pet);
    final mood = CouplePetMath.moodLabel(stats);
    final progress = CouplePetMath.stageProgress(pet.xp);
    final nextXp = pet.stage.nextStageXp;
    final lastCare = CouplePetMath.formatLastCareNote(
      pet,
      myUserId: myUserId,
      myName: myName,
      partnerName: partnerName,
    );

    return [
      CozyEntrance(
        child: PastelCard(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                runSpacing: 6,
                children: [
                  _PetBadge(
                    label: pet.stage.label,
                    icon: Icons.auto_awesome_rounded,
                  ),
                  _PetBadge(
                    label: '🍑 ${pet.treats} Treats',
                    highlighted: true,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Center(
                child: Container(
                  width: 170,
                  height: 170,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: palette.surfaceSoft.withValues(alpha: 0.72),
                    border: Border.all(color: palette.cardBorder, width: 1.4),
                  ),
                  alignment: Alignment.center,
                  child: CouplePetIllustration(
                    species: pet.species,
                    stage: pet.stage,
                    accessory: pet.accessory,
                    sleepy: stats.isSleepy,
                    size: 146,
                    reaction: _reaction,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                pet.name,
                style: text.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                mood,
                style: text.titleSmall?.copyWith(color: palette.emphasis),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                lastCare,
                style: text.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                mainAxisExtent: 36 + MediaQuery.textScalerOf(context).scale(50),
                children: [
                  for (final action in PetCareAction.values)
                    _CareActionButton(
                      action: action,
                      cooldownSeconds: CouplePetMath.remainingCooldownSeconds(
                        pet,
                        action,
                      ),
                      disabled:
                          _busy ||
                          (action == PetCareAction.feed && pet.treats < 1),
                      onTap: () => _care(pet, action),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      CozyEntrance(
        delayMs: 70,
        child: PastelCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Care Together', style: text.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Earn Peach Treats from Daily Questions, Love Notes and Monthsary tasks, up to the daily limit.',
                style: text.bodySmall,
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Growth XP', style: text.labelLarge),
                  Text(
                    nextXp == null
                        ? '${pet.xp} XP · Max Stage!'
                        : '${pet.xp} / $nextXp XP',
                    style: text.bodySmall?.copyWith(
                      color: palette.emphasis,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: progress,
                minHeight: 10,
                borderRadius: BorderRadius.circular(12),
                backgroundColor: palette.surfaceSoft,
                color: palette.primaryDeep,
              ),
              const SizedBox(height: 18),
              _StatBar(label: 'Fullness', emoji: '🍑', value: stats.fullness),
              const SizedBox(height: 10),
              _StatBar(label: 'Happiness', emoji: '💕', value: stats.happiness),
              const SizedBox(height: 10),
              _StatBar(label: 'Rest', emoji: '🌙', value: stats.rest),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      CozyEntrance(
        delayMs: 130,
        child: PastelCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Cozy Wardrobe', style: text.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Grow your pet to unlock cute accessories!',
                style: text.bodySmall,
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final item in PetAccessory.values)
                    _AccessoryChip(
                      accessory: item,
                      unlocked: item.isUnlockedFor(pet.xp),
                      equipped: pet.accessory == item,
                      onTap: () => _toggleAccessory(pet, item),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    ];
  }
}

class _PetBadge extends StatelessWidget {
  const _PetBadge({required this.label, this.icon, this.highlighted = false});

  final String label;
  final IconData? icon;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: highlighted
            ? Color.lerp(palette.surfaceSoft, palette.accentGlow, 0.55)
            : palette.surfaceSoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: palette.emphasis),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: palette.emphasis,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatBar extends StatelessWidget {
  const _StatBar({
    required this.label,
    required this.emoji,
    required this.value,
  });

  final String label;
  final String emoji;
  final int value;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('$emoji $label', style: text.labelLarge),
            const Spacer(),
            Text(
              '$value%',
              style: text.labelMedium?.copyWith(
                color: palette.emphasis,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        LinearProgressIndicator(
          value: (value / 100).clamp(0.0, 1.0),
          minHeight: 8,
          borderRadius: BorderRadius.circular(10),
          backgroundColor: palette.surfaceSoft,
          color: value <= 35 ? palette.accentGlow : palette.primary,
        ),
      ],
    );
  }
}

class _CareActionButton extends StatelessWidget {
  const _CareActionButton({
    required this.action,
    required this.cooldownSeconds,
    required this.disabled,
    required this.onTap,
  });

  final PetCareAction action;
  final int cooldownSeconds;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final onCooldown = cooldownSeconds > 0;
    final subtitle = onCooldown
        ? CouplePetMath.formatCooldown(cooldownSeconds)
        : action.costTreats > 0
        ? '-${action.costTreats} 🍑 · +${action.xpGain} XP'
        : '+${action.xpGain} XP';

    return CozyPressScale(
      enabled: !disabled && !onCooldown,
      child: Opacity(
        opacity: onCooldown || disabled ? 0.65 : 1,
        child: Material(
          color: onCooldown
              ? palette.surfaceSoft.withValues(alpha: 0.5)
              : palette.surfaceSoft,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: onCooldown ? palette.cardBorder : palette.primary,
                  width: 1.2,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(action.emoji, style: const TextStyle(fontSize: 18)),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(action.label, style: text.titleSmall),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: text.labelSmall?.copyWith(
                      color: onCooldown
                          ? palette.textSecondary
                          : palette.emphasis,
                      fontWeight: FontWeight.w800,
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

class _AccessoryChip extends StatelessWidget {
  const _AccessoryChip({
    required this.accessory,
    required this.unlocked,
    required this.equipped,
    required this.onTap,
  });

  final PetAccessory accessory;
  final bool unlocked;
  final bool equipped;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Opacity(
      opacity: unlocked ? 1 : 0.55,
      child: Material(
        color: equipped
            ? Color.alphaBlend(palette.selectionGlow, palette.surfaceSoft)
            : palette.surfaceSoft,
        shape: StadiumBorder(
          side: BorderSide(
            color: equipped ? palette.primaryDeep : palette.cardBorder,
            width: equipped ? 1.6 : 1.1,
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  unlocked ? accessory.emoji : '🔒',
                  style: const TextStyle(fontSize: 16),
                ),
                const SizedBox(width: 7),
                Text(
                  unlocked
                      ? accessory.label
                      : '${accessory.label} (${accessory.requiredXp} XP)',
                  style: text.labelLarge?.copyWith(
                    fontSize: 13.5,
                    color: equipped ? palette.emphasis : palette.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
