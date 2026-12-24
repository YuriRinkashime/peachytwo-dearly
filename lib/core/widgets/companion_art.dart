import 'package:material_ui/material_ui.dart';

import '../theme/strawberry_milk_theme.dart';

enum CompanionShape { bunny, bear, cat, puppy }

/// Shared 160-unit drawing grid. The centerline is x=0, eye line is y=76.
/// The small, flat version keeps the same silhouette and highlight placement.
class CompanionArt {
  CompanionArt(this.c, this.shape, this.fur, this.accent, {required this.flat});
  final Canvas c;
  final CompanionShape shape;
  final Color fur;
  final Color accent;
  final bool flat;
  static const cream = StrawberryMilkColors.creamyWhite;
  static const ink = StrawberryMilkColors.warmCocoa;
  static const blush = StrawberryMilkColors.strawberryPrimary;

  final _brush = Paint();
  final _pen = Paint()
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;

  void line(Path path, [double width = 2.7, Color color = ink]) {
    c.drawPath(
      path,
      _pen
        ..color = color
        ..strokeWidth = width,
    );
  }

  void fill(Path path, Color color, [double width = 3.2]) {
    _brush
      ..shader = null
      ..color = color;
    if (!flat && width > 0) {
      final bounds = path.getBounds();
      _brush.shader = RadialGradient(
        center: const Alignment(-.35, -.5),
        radius: 1.12,
        colors: [
          Color.lerp(color, cream, .62)!,
          color,
          Color.lerp(color, StrawberryMilkColors.mutedRose, .23)!,
        ],
        stops: const [0, .56, 1],
      ).createShader(bounds);
    }
    c.drawPath(path, _brush);
    if (width > 0) line(path, width, Color.lerp(ink, color, .22)!);
  }

  void oval(
    double x,
    double y,
    double rx,
    double ry,
    Color color, [
    double width = 0,
  ]) {
    fill(
      Path()..addOval(
        Rect.fromCenter(center: Offset(x, y), width: 2 * rx, height: 2 * ry),
      ),
      color,
      width,
    );
  }

  void _ear() {
    switch (shape) {
      case CompanionShape.bunny:
        fill(
          Path()
            ..moveTo(10, 48)
            ..cubicTo(6, -2, 32, -8, 36, 19)
            ..cubicTo(38, 31, 34, 46, 30, 53)
            ..close(),
          fur,
        );
        fill(
          Path()
            ..moveTo(16, 43)
            ..cubicTo(13, 10, 29, 6, 29, 24)
            ..quadraticBezierTo(29, 36, 25, 45)
            ..close(),
          accent,
          0,
        );
      case CompanionShape.cat:
        fill(
          Path()
            ..moveTo(10, 44)
            ..cubicTo(42, 11, 48, 10, 49, 43)
            ..quadraticBezierTo(50, 56, 46, 69)
            ..close(),
          fur,
        );
        fill(
          Path()
            ..moveTo(23, 43)
            ..cubicTo(42, 23, 43, 27, 41, 55)
            ..close(),
          accent,
          0,
        );
      case CompanionShape.bear:
        fill(
          Path()
            ..moveTo(23, 48)
            ..cubicTo(16, 19, 55, 15, 59, 39)
            ..cubicTo(63, 61, 38, 68, 23, 48),
          fur,
        );
        oval(41, 42, 10, 10, accent);
        oval(45, 36, 3, 1.7, cream);
      case CompanionShape.puppy:
        fill(
          Path()
            ..moveTo(29, 45)
            ..cubicTo(53, 24, 77, 70, 70, 91)
            ..cubicTo(64, 108, 42, 104, 38, 81)
            ..close(),
          accent,
        );
        line(
          Path()
            ..moveTo(65, 81)
            ..quadraticBezierTo(65, 91, 59, 93),
          3,
          fur,
        );
    }
  }

  void head({bool sleepy = false}) {
    for (final side in [-1.0, 1.0]) {
      c.save();
      c.scale(side, 1);
      if (shape == CompanionShape.bunny) {
        c.translate(22, 44);
        c.rotate(side < 0 ? -.23 : .09);
        c.translate(-22, -44);
      }
      _ear();
      c.restore();
    }
    fill(
      Path()
        ..moveTo(0, 37)
        ..cubicTo(28, 37, 43, 46, 50, 65)
        ..cubicTo(68, 101, 42, 115, 0, 115)
        ..cubicTo(-42, 115, -68, 101, -50, 65)
        ..cubicTo(-43, 46, -28, 37, 0, 37),
      fur,
    );
    if (shape == CompanionShape.cat) {
      for (final x in [-11.0, 0.0, 11.0]) {
        oval(x, 49, 3.4, x == 0 ? 8 : 6, accent);
      }
    } else if (shape == CompanionShape.puppy) {
      fill(
        Path()
          ..moveTo(-34, 56)
          ..cubicTo(-9, 40, 1, 86, -23, 87)
          ..cubicTo(-43, 88, -48, 65, -34, 56),
        accent,
        0,
      );
    } else {
      line(
        Path()
          ..moveTo(-30, 54)
          ..quadraticBezierTo(-25, 49, -17, 48),
        4,
        cream,
      );
    }
    face(sleepy);
  }

  void face(bool sleepy) {
    final muzzle =
        shape == CompanionShape.bear || shape == CompanionShape.puppy;
    if (muzzle) oval(0, 89, 17, 13, cream);
    for (final side in [-1.0, 1.0]) {
      final x = 21 * side;
      oval(34 * side, 89, 10, 5.8, blush.withValues(alpha: .66));
      for (final d in [-3.0, 2.0]) {
        final cx = 34 * side + d;
        line(
          Path()
            ..moveTo(cx, 90)
            ..lineTo(cx + 1.4, 87),
          1.6,
          cream,
        );
      }
      if (sleepy) {
        line(
          Path()
            ..moveTo(x - 8, 75)
            ..cubicTo(x - 6, 82, x + 6, 82, x + 8, 75),
          3.6,
        );
      } else {
        oval(x, 76, 7.3, 9.1, ink);
        oval(x + .4, 80, 4.6, 3.6, StrawberryMilkColors.mutedRose);
        oval(x - 2.2, 72.5, 3.1, 3.1, cream);
        oval(x + 2.6, 78.7, 1.5, 1.5, cream);
      }
      if (shape == CompanionShape.cat) {
        line(
          Path()
            ..moveTo(47 * side, 85)
            ..lineTo(60 * side, 82)
            ..moveTo(47 * side, 91)
            ..lineTo(59 * side, 95),
          2.2,
        );
      }
    }
    oval(0, 84, muzzle ? 5.5 : 3.6, 3.1, ink);
    oval(-1.2, 83, 1.2, .75, cream);
    if (sleepy) {
      oval(0, 93, 3, 3.5, ink);
    } else {
      if (shape == CompanionShape.puppy) oval(0, 95, 5, 6, blush, 2);
      line(
        Path()
          ..moveTo(-9, 90)
          ..quadraticBezierTo(-5, 97, 0, 89)
          ..quadraticBezierTo(5, 97, 9, 90),
      );
    }
  }

  void paw(double x, double y, {double angle = 0, bool wave = false}) {
    c.save();
    c.translate(x, y);
    c.rotate(angle);
    oval(0, 0, 11, 10, fur, 2.8);
    if (wave) {
      oval(0, 2, 5, 4, blush);
      for (final dx in [-5.0, 0.0, 5.0]) {
        oval(dx, -4, 1.7, 2, blush);
      }
    } else {
      for (final dx in [-3.0, 3.0]) {
        line(
          Path()
            ..moveTo(dx, 6)
            ..lineTo(dx, 9),
          1.8,
          StrawberryMilkColors.mutedRose,
        );
      }
    }
    c.restore();
  }
}
