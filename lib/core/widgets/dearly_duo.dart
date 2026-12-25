import 'dart:math' as math;

import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/dearly_theme.dart';
import '../theme/strawberry_milk_theme.dart';
import 'companion_art.dart';

/// Two little companions with a different keepsake above each scene.
class DearlyDuo extends StatelessWidget {
  const DearlyDuo({
    super.key,
    this.symbol = Icons.favorite_rounded,
    this.width = 108,
    this.apart = false,
    this.farewellProgress,
    this.animate = true,
  });

  final IconData symbol;
  final double width;
  final bool apart;
  final double? farewellProgress;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    // Separate boxes guarantee a minimum 10% gap even at peak bounce.
    final sticker = FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: width,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              key: const ValueKey('duo-badge'),
              width: width * .28,
              height: width * .28,
              decoration: BoxDecoration(
                color: p.surfaceSoft,
                shape: BoxShape.circle,
                border: Border.all(color: p.cardBorder, width: 1.2),
              ),
              child: Icon(symbol, size: width * .18, color: p.emphasis),
            ),
            SizedBox(height: width * .1),
            RepaintBoundary(
              child: CustomPaint(
                key: const ValueKey('duo-characters'),
                size: Size(width, width * .56),
                painter: _DuoPainter(
                  p,
                  apart,
                  farewellProgress,
                  context.reduceMotion,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return ExcludeSemantics(
      child: !animate || !context.ultraMotion
          ? sticker
          : RepaintBoundary(
              child: sticker
                  .animate(key: ValueKey(symbol))
                  .scaleXY(
                    begin: .82,
                    end: 1,
                    duration: 440.ms,
                    curve: const DearlySpring(),
                  )
                  .fadeIn(duration: 230.ms),
            ),
    );
  }
}

class _DuoPainter extends CustomPainter {
  const _DuoPainter(this.palette, this.apart, this.progress, this.flat);
  final DearlyPalette palette;
  final double? progress;
  final bool apart;
  final bool flat;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 250);
    final t = progress ?? (apart ? 1.0 : 0.0);
    final wave = math.sin(t * math.pi);
    canvas.drawOval(
      const Rect.fromLTWH(13, 116, 224, 20),
      Paint()..color = palette.selectionGlow,
    );
    for (final side in [-1.0, 1.0]) {
      final bunny = side < 0;
      final art = CompanionArt(
        canvas,
        bunny ? CompanionShape.bunny : CompanionShape.bear,
        bunny
            ? StrawberryMilkColors.creamyWhite
            : StrawberryMilkColors.peachGlow,
        bunny
            ? StrawberryMilkColors.cardBorder
            : StrawberryMilkColors.strawberryPrimary,
        flat: flat,
      );
      canvas.save();
      canvas.translate(125 + side * (53 + 12 * t), 79 - 4 * wave);
      canvas.scale(1 - .12 * t);
      canvas.rotate(-side * .08);
      canvas.translate(0, -76);
      art.head();
      art.paw(side * 31, 115, angle: -side * .22);
      art.paw(
        -side * (20 + 18 * wave),
        116 - 19 * wave,
        angle: side * wave * math.sin(4 * math.pi * t),
        wave: progress != null,
      );
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DuoPainter old) =>
      old.palette != palette ||
      old.apart != apart ||
      old.progress != progress ||
      old.flat != flat;
}
