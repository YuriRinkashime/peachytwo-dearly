import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/dearly_theme.dart';
import '../theme/strawberry_milk_theme.dart';

/// Two little companions with a different keepsake above each scene.
class DearlyDuo extends StatelessWidget {
  const DearlyDuo({
    super.key,
    this.symbol = Icons.favorite_rounded,
    this.width = 108,
    this.apart = false,
    this.animate = true,
  });

  final IconData symbol;
  final double width;
  final bool apart;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    final sticker = RepaintBoundary(
      child: SizedBox(
        width: width,
        height: width * .8,
        child: CustomPaint(
          painter: _DuoPainter(p, apart),
          child: Align(
            alignment: Alignment.topCenter,
            child: Icon(symbol, size: width * .27, color: p.primaryDeep),
          ),
        ),
      ),
    );
    return ExcludeSemantics(
      child: !animate || MediaQuery.disableAnimationsOf(context)
          ? sticker
          : sticker
                .animate(key: ValueKey(symbol))
                .scaleXY(
                  begin: .83,
                  end: 1,
                  duration: 400.ms,
                  curve: Curves.easeOutBack,
                )
                .fadeIn(duration: 250.ms),
    );
  }
}

class _DuoPainter extends CustomPainter {
  const _DuoPainter(this.palette, this.apart);

  final DearlyPalette palette;
  final bool apart;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    final ink = Paint()
      ..color = StrawberryMilkColors.warmCocoa
      ..strokeCap = StrokeCap.round;
    final paint = Paint();
    void oval(double x, double y, double w, double h, Color color) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: w, height: h),
        paint..color = color,
      );
    }

    oval(50, 69, 92, 12, palette.selectionGlow);
    for (final x in [12.0, 86.0]) {
      final y = x < 50 ? 20.0 : 29.0;
      canvas.drawPath(
        Path()
          ..moveTo(x, y - 7)
          ..quadraticBezierTo(x + 1, y, x + 6, y)
          ..quadraticBezierTo(x, y + 1, x, y + 7)
          ..quadraticBezierTo(x - 1, y, x - 6, y)
          ..quadraticBezierTo(x, y - 1, x, y - 7),
        paint..color = palette.primary,
      );
    }

    void face(double x, {required bool bunny}) {
      final fur = bunny
          ? StrawberryMilkColors.creamyWhite
          : StrawberryMilkColors.peachGlow;
      canvas.save();
      canvas.translate(x, bunny ? 54 : 55);
      canvas.rotate(bunny ? .12 : -.12);
      final edge = Color.lerp(fur, StrawberryMilkColors.warmCocoa, .24)!;
      for (final side in [-1, 1]) {
        final ear = side * (bunny ? 9.0 : 15.0);
        final top = bunny ? -21.0 : -13.0;
        oval(ear, top, bunny ? 12 : 16, bunny ? 30 : 16, edge);
        oval(ear, top, bunny ? 9 : 13, bunny ? 27 : 13, fur);
        oval(
          ear,
          top,
          bunny ? 4 : 8,
          bunny ? 20 : 8,
          StrawberryMilkColors.cardBorder,
        );
      }
      oval(0, 0, 47, 37, edge);
      oval(0, 0, 44, 34, fur);
      for (final side in [-1, 1]) {
        oval(side * 14, 5, 8, 5, StrawberryMilkColors.strawberryPrimary);
        oval(side * 8, -1, 3.5, 5, ink.color);
      }
      canvas.drawPath(
        Path()
          ..moveTo(-3, 3)
          ..quadraticBezierTo(0, 7, 3, 3),
        ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      canvas.restore();
    }

    face(apart ? 24 : 29, bunny: true);
    face(apart ? 76 : 70, bunny: false);
  }

  @override
  bool shouldRepaint(_DuoPainter oldDelegate) =>
      palette != oldDelegate.palette || apart != oldDelegate.apart;
}
