import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/dearly_theme.dart';
import '../../../core/widgets/dearly_duo.dart';
import '../domain/couple_models.dart';

class CoupleTypePicker extends StatelessWidget {
  const CoupleTypePicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final CoupleType value;
  final ValueChanged<CoupleType> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: 12,
      children: [
        for (final start in [0, 2])
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                for (final type in CoupleType.values.skip(start).take(2))
                  Expanded(child: _tile(context, type)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _tile(BuildContext context, CoupleType type) {
    final p = context.dearlyPalette;
    final selected = type == value;
    final duration = context.reduceMotion ? Duration.zero : 300.ms;
    final radius = BorderRadius.circular(22);
    final symbol = switch (type) {
      CoupleType.longDistance => Icons.flight_takeoff_rounded,
      CoupleType.dating => Icons.favorite_rounded,
      CoupleType.livingTogether => Icons.cottage_rounded,
      CoupleType.engagedMarried => Icons.diamond_rounded,
    };

    return Semantics(
      selected: selected,
      button: true,
      inMutuallyExclusiveGroup: true,
      hint: type.subtitle,
      child: AnimatedScale(
        scale: selected ? 1.025 : 1,
        curve: Curves.easeOutBack,
        duration: duration,
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            borderRadius: radius,
            color: selected ? p.surfaceSoft : p.background,
            border: Border.all(
              color: selected ? p.primary : p.cardBorder,
              width: selected ? 2 : 1.2,
            ),
            boxShadow: selected && context.dearlyGraphicsQuality.enableShadows
                ? [
                    BoxShadow(
                      color: p.selectionGlow,
                      blurRadius: 14,
                      spreadRadius: 1,
                    ),
                  ]
                : [],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: radius,
              onTap: () {
                if (selected) return;
                HapticFeedback.selectionClick();
                onChanged(type);
              },
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 14,
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          DearlyDuo(
                            symbol: symbol,
                            width: 76,
                            apart: type == CoupleType.longDistance,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            type.label,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(
                                  color: selected ? p.emphasis : p.textPrimary,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    top: 7,
                    end: 7,
                    child: AnimatedScale(
                      duration: duration,
                      curve: Curves.easeOutBack,
                      scale: selected ? 1 : 0,
                      child: Icon(
                        Icons.check_circle_rounded,
                        color: p.emphasis,
                        size: 18,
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
