import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/cozy_motion.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../domain/pet_models.dart';
import 'couple_pet_illustration.dart';

/// Compact Couple Pet widget shown on the Home dashboard.
class CouplePetHomeCard extends StatelessWidget {
  const CouplePetHomeCard({
    super.key,
    required this.pet,
    required this.myUserId,
    required this.myName,
    required this.partnerName,
    required this.onTap,
  });

  final CouplePet? pet;
  final String? myUserId;
  final String myName;
  final String partnerName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    if (pet == null) {
      return CozyPressScale(
        child: PastelCard(
          padding: EdgeInsets.zero,
          child: InkWell(
            borderRadius: BorderRadius.circular(28),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      color: palette.surfaceSoft,
                      shape: BoxShape.circle,
                      border: Border.all(color: palette.cardBorder),
                    ),
                    alignment: Alignment.center,
                    child: const CouplePetIllustration(
                      species: PetSpecies.peachCat,
                      stage: PetStage.egg,
                      size: 52,
                      animate: false,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Adopt a Couple Pet', style: text.titleLarge),
                        const SizedBox(height: 4),
                        Text(
                          'Hatch a cozy little companion to feed, cuddle & grow together!',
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
          ),
        ),
      );
    }

    final currentPet = pet!;
    final stats = CouplePetMath.effectiveStats(currentPet);
    final mood = CouplePetMath.moodLabel(stats);
    final lastCare = CouplePetMath.formatLastCareNote(
      currentPet,
      myUserId: myUserId,
      myName: myName,
      partnerName: partnerName,
    );

    return CozyPressScale(
      child: PastelCard(
        padding: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: palette.surfaceSoft,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: palette.cardBorder),
                  ),
                  alignment: Alignment.center,
                  child: CouplePetIllustration(
                    species: currentPet.species,
                    stage: currentPet.stage,
                    accessory: currentPet.accessory,
                    sleepy: stats.isSleepy,
                    size: 62,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(currentPet.name, style: text.titleLarge),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: palette.surfaceSoft,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: palette.cardBorder),
                            ),
                            child: Text(
                              currentPet.stage.label,
                              style: text.labelSmall?.copyWith(
                                color: palette.emphasis,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$mood · 🍑 ${currentPet.treats} treats',
                        style: text.labelMedium?.copyWith(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        lastCare,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.chevron_right_rounded, color: palette.emphasis),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
