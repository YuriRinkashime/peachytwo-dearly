import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/dearly_icons.dart';
import '../../../../core/widgets/cozy_motion.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../../home/domain/dashboard_models.dart';
import '../../domain/monthsary_models.dart';

/// Cozy Monthsary Countdown & Hub card shown on Home right near Countdowns
/// whenever `celebrate_monthsary` is enabled.
class MonthsaryHomeCard extends StatelessWidget {
  const MonthsaryHomeCard({
    super.key,
    required this.anniversaryDate,
    required this.onOpenHub,
  });

  final DateTime? anniversaryDate;
  final VoidCallback onOpenHub;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final next = anniversaryDate != null
        ? MonthsaryMath.nextMonthsary(anniversaryDate!)
        : null;

    final badgeLabel = next == null
        ? 'Set date'
        : next.isToday
        ? 'Today! 🎉'
        : next.daysUntil == 1
        ? 'Tomorrow'
        : 'In ${next.daysUntil} days';

    return CozyPressScale(
      child: PastelCard(
        padding: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: onOpenHub,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: palette.surfaceSoft,
                        shape: BoxShape.circle,
                        border: Border.all(color: palette.cardBorder),
                      ),
                      alignment: Alignment.center,
                      child: const DearlyIcon(DearlyGlyph.gift),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            next != null
                                ? '${MonthsaryMath.ordinal(next.monthNumber)} Monthsary Hub'
                                : 'Monthsary Hub',
                            style: text.titleLarge,
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 10,
                            runSpacing: 6,
                            children: [
                              MonthsaryBadge(
                                label: badgeLabel,
                                days: next?.daysUntil,
                              ),
                              Text(
                                next != null
                                    ? formatShortDate(next.targetDate)
                                    : 'Add your anniversary date to start counting down',
                                style: text.bodySmall,
                              ),
                            ],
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
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _MiniChip(label: 'Gifts'),
                          _MiniChip(label: 'Proofs'),
                          _MiniChip(label: '✅ Plans'),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: palette.emphasis),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: palette.surfaceSoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: palette.textPrimary, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class MonthsaryBadge extends StatelessWidget {
  const MonthsaryBadge({super.key, required this.label, this.days});
  final int? days;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: StadiumBorder(side: BorderSide(color: p.cardBorder)),
        color: Color.lerp(p.surfaceSoft, p.accentGlow, .6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.favorite_rounded, color: p.emphasis, size: 15),
            const SizedBox(width: 6),
            Flexible(
              child: days != null && days! > 1
                  ? CozyCount(
                      value: days!,
                      format: (n) => 'In $n days',
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(color: p.textPrimary),
                    )
                  : Text(
                      label,
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(color: p.textPrimary),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
