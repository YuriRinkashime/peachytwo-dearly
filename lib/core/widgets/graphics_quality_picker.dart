import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../preferences/device_preferences.dart';
import '../preferences/device_preferences_provider.dart';
import '../theme/dearly_theme.dart';
import 'cozy_motion.dart';

class GraphicsQualityPicker extends ConsumerWidget {
  const GraphicsQualityPicker({super.key, this.wizard = false});

  final bool wizard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quality = ref.watch(graphicsQualityProvider);
    final p = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    Widget option(GraphicsQuality tier) {
      final selected = quality == tier;
      return Semantics(
        selected: selected,
        inMutuallyExclusiveGroup: true,
        button: true,
        child: CozyPressScale(
          child: Material(
            color: selected ? p.surfaceSoft : p.background,
            animationDuration: context.reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 180),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(
                color: selected ? p.primary : p.cardBorder,
                width: selected ? 2 : 1.2,
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () {
                if (selected) return;
                ref.read(devicePreferencesProvider.notifier)
                  ..hapticSelection()
                  ..setGraphicsQuality(tier);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    _PreviewBadge(tier),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            wizard ? tier.wizardTitle : tier.label,
                            style: text.titleSmall,
                          ),
                          const SizedBox(height: 3),
                          Text(switch (tier) {
                            GraphicsQuality.lite =>
                              'Flat colors, quick taps, no blur.',
                            GraphicsQuality.balanced =>
                              'Soft shadows and springy taps.',
                            GraphicsQuality.high =>
                              'Ultra Cozy · Glass, glow and drifting petals.',
                          }, style: text.bodySmall),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                      size: 20,
                      color: selected ? p.primaryDeep : p.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        for (final tier in GraphicsQuality.values) ...[
          if (tier != GraphicsQuality.lite) const SizedBox(height: 10),
          option(tier),
        ],
      ],
    );
  }
}

/// Flat artwork previews depth without paying for actual blur or shadows.
class _PreviewBadge extends StatelessWidget {
  const _PreviewBadge(this.tier);
  final GraphicsQuality tier;

  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    final high = tier == GraphicsQuality.high;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 46,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (high)
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: [p.accentGlow, p.primary]),
                ),
                child: const SizedBox.expand(),
              ),
            if (tier.enableShadows)
              Transform.translate(
                offset: const Offset(2, 4),
                child: Container(
                  width: 32,
                  height: 27,
                  decoration: BoxDecoration(
                    color: p.selectionGlow,
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
              ),
            Container(
              width: 32,
              height: 27,
              decoration: BoxDecoration(
                color: p.cardSurface.withValues(alpha: high ? .78 : 1),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: high ? p.cardSurface : p.cardBorder),
              ),
              child: Icon(
                Icons.favorite_rounded,
                size: 16,
                color: p.primaryDeep,
              ),
            ),
            if (high)
              Positioned(
                top: 0,
                right: 0,
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: p.emphasis,
                  size: 16,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
