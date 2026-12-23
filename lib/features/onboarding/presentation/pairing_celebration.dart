import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/dearly_theme.dart';
import '../../../core/widgets/pastel_card.dart';

/// The router immediately replaces /pair, so let the celebration travel
/// across that transition in the root overlay.
void celebratePairing(BuildContext context) {
  HapticFeedback.lightImpact();
  final overlay = Overlay.of(context, rootOverlay: true);
  final reduced = context.reduceMotion;
  final count = context.dearlyGraphicsQuality.enableSparklesAndGlow ? 14 : 6;
  final p = context.dearlyPalette;

  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!overlay.mounted) return;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) {
        return IgnorePointer(
          child:
              Center(
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: [
                        if (!reduced)
                          for (var i = 0; i < count; i++) _particle(i, p),
                        Semantics(
                          liveRegion: true,
                          child: PastelCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 26,
                              vertical: 18,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.favorite_rounded,
                                  color: p.primaryDeep,
                                  size: 36,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'You’re paired!',
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                  .animate(
                    onComplete: (_) {
                      entry.remove();
                      entry.dispose();
                    },
                  )
                  .fadeIn(duration: reduced ? 0.ms : 240.ms)
                  .scaleXY(
                    begin: reduced ? 1 : .8,
                    end: 1,
                    duration: reduced ? 0.ms : 420.ms,
                    curve: Curves.easeOutBack,
                  )
                  .then(delay: 960.ms)
                  .fadeOut(duration: reduced ? 0.ms : 300.ms),
        );
      },
    );
    overlay.insert(entry);
  });
}

Widget _particle(int i, DearlyPalette p) {
  final angle = i * 2.4;
  final radius = 110.0 + (i % 5) * 20;
  return Icon(
        i.isEven ? Icons.favorite_rounded : Icons.auto_awesome_rounded,
        color: [p.primary, p.accentGlow, p.primaryDeep][i % 3],
        size: 12.0 + i % 4 * 3,
      )
      .animate(delay: (i % 4 * 35).ms)
      .move(
        end: Offset(math.cos(angle) * radius, math.sin(angle) * radius * 1.2),
        duration: 1050.ms,
        curve: Curves.easeOutCubic,
      )
      .rotate(end: i.isEven ? .12 : -.25, duration: 1050.ms)
      .fadeOut(delay: 700.ms, duration: 400.ms);
}
