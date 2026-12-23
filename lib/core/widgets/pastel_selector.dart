import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/dearly_theme.dart';

/// The same sliding selection for forms and the floating tab bar.
class PastelSelector extends StatelessWidget {
  const PastelSelector({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.icons,
    this.flat = false,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int>? onChanged;
  final List<(IconData, IconData)>? icons;
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    final navigation = icons != null;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 280);

    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: StadiumBorder(side: BorderSide(color: p.cardBorder, width: 1.2)),
        color: navigation ? p.cardSurface : p.surfaceSoft,
        shadows: navigation ? p.shadows : null,
      ),
      child: Padding(
        padding: EdgeInsets.all(navigation ? 7 : 5),
        child: Stack(
          children: [
            Positioned.fill(
              child: AnimatedAlign(
                alignment: AlignmentDirectional(
                  2 * selectedIndex / (labels.length - 1) - 1,
                  0,
                ),
                duration: duration,
                curve: Curves.easeOutCubic,
                child: FractionallySizedBox(
                  widthFactor: 1 / labels.length,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      shape: StadiumBorder(
                        side: flat
                            ? BorderSide(color: p.cardBorder)
                            : BorderSide.none,
                      ),
                      color: navigation ? p.surfaceSoft : p.cardSurface,
                      shadows: flat
                          ? null
                          : [
                              BoxShadow(
                                color: p.shadow,
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                    ),
                  ),
                ),
              ),
            ),
            Material(
              type: MaterialType.transparency,
              child: Row(
                children: List.generate(labels.length, (i) {
                  final selected = i == selectedIndex;
                  final color = selected ? p.emphasis : p.textSecondary;
                  return Expanded(
                    child: Semantics(
                      button: true,
                      selected: selected,
                      inMutuallyExclusiveGroup: true,
                      child: InkWell(
                        overlayColor: flat
                            ? WidgetStatePropertyAll(p.selectionGlow)
                            : null,
                        splashFactory: flat ? NoSplash.splashFactory : null,
                        customBorder: const StadiumBorder(),
                        onTap: onChanged == null
                            ? null
                            : () {
                                if (!selected) HapticFeedback.selectionClick();
                                onChanged!(i);
                              },
                        child: Container(
                          height: navigation ? 60 : 48,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (icons case final symbols?) ...[
                                AnimatedScale(
                                  scale: selected ? 1.08 : 0.96,
                                  curve: Curves.easeOutBack,
                                  duration: duration,
                                  child: Icon(
                                    selected ? symbols[i].$2 : symbols[i].$1,
                                    color: color,
                                    size: 23,
                                  ),
                                ),
                                const SizedBox(height: 3),
                              ],
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    labels[i],
                                    maxLines: 1,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge
                                        ?.copyWith(
                                          color: color,
                                          fontSize: navigation ? 12 : 15,
                                          fontWeight: selected
                                              ? FontWeight.w800
                                              : FontWeight.w600,
                                        ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
