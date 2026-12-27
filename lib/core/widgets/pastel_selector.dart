import 'package:material_ui/material_ui.dart';

import 'dearly_icons.dart';
import '../preferences/device_preferences.dart';
import '../theme/dearly_theme.dart';
import 'pastel_card.dart';

/// The same sliding selection for forms and the floating tab bar.
class PastelSelector extends StatelessWidget {
  const PastelSelector({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.icons,
    this.pages,
    this.counts,
    this.dots,
    this.flat = false,
    this.quality,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int>? onChanged;
  final List<DearlyGlyph>? icons;
  final PageController? pages;
  final List<int>? counts;
  final List<bool>? dots;
  final bool flat;
  final GraphicsQuality? quality;

  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    final navigation = pages != null;
    final tier = quality ?? context.dearlyGraphicsQuality;
    final high =
        tier.enableSparklesAndGlow && !MediaQuery.disableAnimationsOf(context);
    final duration =
        tier.reduceMotion || MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Duration(milliseconds: high ? 410 : 280);

    const curve = DearlySpring();
    final content = Padding(
      padding: EdgeInsets.all(navigation ? 7 : 5),
      child: Stack(
        children: [
          Positioned.fill(
            child: ListenableBuilder(
              listenable: pages ?? kAlwaysCompleteAnimation,
              builder: (context, thumb) {
                final controller = pages;
                final tracking =
                    controller != null &&
                    controller.hasClients &&
                    controller.position.hasContentDimensions &&
                    !tier.reduceMotion &&
                    !MediaQuery.disableAnimationsOf(context);
                final index = tracking
                    ? controller.page!
                    : selectedIndex.toDouble();
                return Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: RepaintBoundary(
                    child: AnimatedSlide(
                      key: ValueKey(duration == Duration.zero),
                      offset: Offset(
                        Directionality.of(context) == TextDirection.rtl
                            ? -index
                            : index,
                        0,
                      ),
                      duration: tracking ? Duration.zero : duration,
                      curve: curve,
                      child: thumb,
                    ),
                  ),
                );
              },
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
                    color: high && navigation
                        ? null
                        : navigation
                        ? p.surfaceSoft
                        : p.cardSurface,
                    gradient: high && navigation
                        ? LinearGradient(
                            colors: [
                              p.accentGlow,
                              Color.alphaBlend(p.selectionGlow, p.surfaceSoft),
                              p.surfaceSoft,
                            ],
                          )
                        : null,
                    shadows: flat || !tier.enableShadows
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
                final color = selected
                    ? p.textPrimary
                    : Color.lerp(p.textSecondary, p.textPrimary, .25);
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
                              if (!selected && duration != Duration.zero) {
                                context.selectionFeedback();
                              }
                              onChanged!(i);
                            },
                      child: Container(
                        height: navigation
                            ? 60
                            : icons == null
                            ? 48
                            : 54,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (icons case final symbols?) ...[
                              RepaintBoundary(
                                child: AnimatedScale(
                                  key: ValueKey(duration == Duration.zero),
                                  scale: duration == Duration.zero
                                      ? 1
                                      : selected
                                      ? (high ? 1.18 : 1.12)
                                      : .96,
                                  curve: curve,
                                  duration: duration,
                                  child: DearlyIcon(
                                    symbols[i],
                                    active: selected,
                                    size: navigation ? 23 : 20,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 3),
                            ],
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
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
                                    if ((counts?[i] ?? 0) > 0) ...[
                                      const SizedBox(width: 8),
                                      Badge(
                                        backgroundColor: p.primary,
                                        textColor: p.onPrimary,
                                        label: Text(counts![i].toString()),
                                      ),
                                    ] else if (dots != null &&
                                        i < dots!.length &&
                                        dots![i]) ...[
                                      const SizedBox(width: 6),
                                      Semantics(
                                        label: 'Partner waiting',
                                        child: Container(
                                          key: ValueKey('segment-dot-$i'),
                                          width: 7,
                                          height: 7,
                                          decoration: BoxDecoration(
                                            color: p.primaryDeep,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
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
    );
    if (navigation) {
      return PastelSurface(quality: tier, pill: true, child: content);
    }
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: StadiumBorder(side: BorderSide(color: p.cardBorder, width: 1.2)),
        color: p.surfaceSoft,
      ),
      child: content,
    );
  }
}
