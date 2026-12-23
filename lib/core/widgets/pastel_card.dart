import 'package:material_ui/material_ui.dart';

import '../theme/strawberry_milk_theme.dart';

class PastelCard extends StatelessWidget {
  const PastelCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(28),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: StrawberryMilkColors.creamyWhite,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: StrawberryMilkColors.cardBorder,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: StrawberryMilkColors.strawberryPrimary.withValues(alpha: 0.10),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      padding: padding,
      child: child,
    );
  }
}

class VersionPillBadge extends StatelessWidget {
  const VersionPillBadge({super.key, required this.versionLabel});

  final String versionLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: StrawberryMilkColors.blushSurface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: StrawberryMilkColors.cardBorder),
      ),
      child: Text(
        versionLabel,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: StrawberryMilkColors.strawberryDeep,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
            ),
      ),
    );
  }
}
