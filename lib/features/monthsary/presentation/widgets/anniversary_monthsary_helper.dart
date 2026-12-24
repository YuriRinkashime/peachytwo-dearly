import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../domain/monthsary_models.dart';

/// Displays "X days until your next anniversary" and a clear toggle for
/// "Celebrate Monthsaries too?" whenever an anniversary date is chosen.
class AnniversaryMonthsaryHelper extends StatelessWidget {
  const AnniversaryMonthsaryHelper({
    super.key,
    required this.anniversaryDate,
    required this.celebrateMonthsary,
    required this.onCelebrateMonthsaryChanged,
  });

  final DateTime anniversaryDate;
  final bool celebrateMonthsary;
  final ValueChanged<bool> onCelebrateMonthsaryChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final daysUntilAnniv = MonthsaryMath.daysUntilNextAnniversary(
      anniversaryDate,
    );
    final nextMonth = MonthsaryMath.nextMonthsary(anniversaryDate);

    final annivCopy = switch (daysUntilAnniv) {
      0 => 'Happy Anniversary today! 🎉',
      1 => '1 day until your next anniversary',
      _ => '$daysUntilAnniv days until your next anniversary',
    };

    final monthsarySubtitle = nextMonth.isToday
        ? '${MonthsaryMath.ordinal(nextMonth.monthNumber)} Monthsary is today! 🎉'
        : 'Next up: ${MonthsaryMath.ordinal(nextMonth.monthNumber)} Monthsary in ${nextMonth.daysUntil} ${nextMonth.daysUntil == 1 ? 'day' : 'days'}';

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
      decoration: BoxDecoration(
        color: palette.surfaceSoft.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.cardBorder, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Text('🎉', style: TextStyle(fontSize: 18)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  annivCopy,
                  style: text.titleSmall?.copyWith(
                    color: palette.emphasis,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => onCelebrateMonthsaryChanged(!celebrateMonthsary),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Celebrate Monthsaries too?',
                          style: text.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          celebrateMonthsary
                              ? '$monthsarySubtitle · reminders & hub ON'
                              : 'Unlock a monthly hub, reminders, gift links & proof photos',
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Switch.adaptive(
                    value: celebrateMonthsary,
                    activeThumbColor: palette.primaryDeep,
                    onChanged: onCelebrateMonthsaryChanged,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
