import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../features/onboarding/domain/couple_models.dart';
import '../theme/dearly_theme.dart';
import '../theme/strawberry_milk_theme.dart';

/// One portrait at every size, including the small Play answer chips.
class DearlyPresetAvatar extends StatelessWidget {
  const DearlyPresetAvatar({
    super.key,
    required this.preset,
    required this.size,
  });
  final AvatarPreset preset;
  final double size;

  factory DearlyPresetAvatar.fromEmoji(String emoji, {required double size}) =>
      DearlyPresetAvatar(
        preset: AvatarPreset.presets.firstWhere(
          (p) => p.emoji == emoji,
          orElse: () => AvatarPreset.presets.first,
        ),
        size: size,
      );

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: preset.label,
    child: RepaintBoundary(
      child: CustomPaint(size: Size.square(size), painter: _Portrait(preset)),
    ),
  );
}

class _Portrait extends CustomPainter {
  const _Portrait(this.preset);
  final AvatarPreset preset;
  static const ink = StrawberryMilkColors.warmCocoa;
  static const white = StrawberryMilkColors.creamyWhite;
  static const pink = StrawberryMilkColors.strawberryPrimary;
  static const gold = StrawberryMilkColors.butter;
  static const tan = StrawberryMilkColors.honeyWood;
  static const cream = StrawberryMilkColors.warmDawn;

  @override
  void paint(Canvas canvas, Size size) {
    final id = preset.portraitId;
    final unit = size.shortestSide / 100;
    canvas.save();
    canvas.translate(
      (size.width - size.shortestSide) / 2,
      (size.height - size.shortestSide) / 2,
    );
    canvas.scale(unit);
    final paint = Paint();
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6
      ..color = ink;
    void shape(Path path, Color color, {bool outline = true}) {
      canvas.drawPath(path, paint..color = color);
      if (outline) canvas.drawPath(path, pen);
    }

    void oval(
      double x,
      double y,
      double rx,
      double ry,
      Color color, {
      bool outline = false,
    }) {
      final rect = Rect.fromCenter(
        center: Offset(x, y),
        width: 2 * rx,
        height: 2 * ry,
      );
      canvas.drawOval(rect, paint..color = color);
      if (outline) canvas.drawOval(rect, pen);
    }

    void mirror(VoidCallback draw) {
      draw();
      canvas.save();
      canvas.translate(100, 0);
      canvas.scale(-1, 1);
      draw();
      canvas.restore();
    }

    oval(50, 50, 50, 50, preset.tint);
    final bear = id == 'teddy';
    final panda = id == 'panda';
    final bunny = id == 'bunny';
    final cat = id == 'cat';
    final puppy = id == 'puppy';
    final animal = bear || bunny || cat || panda || puppy;
    final coat = bear
        ? Color.lerp(tan, cream, .36)!
        : cat
        ? gold
        : puppy
        ? cream
        : white;
    switch (id) {
      case 'star':
        // Rounded five-point outline, with generous room for the cheeks.
        shape(
          Path()
            ..moveTo(43, 16)
            ..quadraticBezierTo(50, 4, 57, 16)
            ..lineTo(66, 32)
            ..lineTo(84, 35)
            ..quadraticBezierTo(98, 38, 88, 49)
            ..lineTo(75, 62)
            ..lineTo(78, 80)
            ..quadraticBezierTo(79, 93, 67, 87)
            ..lineTo(50, 78)
            ..lineTo(33, 87)
            ..quadraticBezierTo(21, 93, 22, 80)
            ..lineTo(25, 62)
            ..lineTo(12, 49)
            ..quadraticBezierTo(2, 38, 16, 35)
            ..lineTo(34, 32)
            ..close(),
          gold,
        );
      case 'cloud':
        shape(
          Path()
            ..moveTo(29, 78)
            ..cubicTo(4, 78, 1, 45, 22, 43)
            ..cubicTo(20, 29, 35, 24, 42, 29)
            ..cubicTo(54, 11, 80, 23, 77, 43)
            ..cubicTo(100, 45, 96, 78, 73, 78)
            ..close(),
          white,
        );
      case 'blossom':
        final petals = Path();
        for (var i = 0; i < 5; i++) {
          final a = i * math.pi * 2 / 5;
          Offset point(double x, double y) => Offset(
            50 + x * math.cos(a) - y * math.sin(a),
            51 + x * math.sin(a) + y * math.cos(a),
          );
          void curve(
            double x,
            double y,
            double u,
            double v,
            double dx,
            double dy,
          ) {
            final p = point(x, y), q = point(u, v), r = point(dx, dy);
            petals.cubicTo(p.dx, p.dy, q.dx, q.dy, r.dx, r.dy);
          }

          if (i == 0) petals.moveTo(33, 27.6);
          curve(-18, -41, -8, -49, 0, -40);
          curve(8, -49, 18, -41, 17, -23.4);
        }
        shape(petals..close(), Color.lerp(pink, white, .48)!);
        oval(50, 53, 23, 20, cream);
      case 'peach' || 'strawberry':
        final berry = id == 'strawberry';
        if (berry) {
          shape(
            Path()
              ..moveTo(50, 25)
              ..cubicTo(112, 14, 80, 86, 50, 90)
              ..cubicTo(20, 86, -12, 14, 50, 25)
              ..close(),
            pink,
          );
          mirror(() {
            oval(24, 45, 1.8, 3, cream);
            oval(35, 71, 1.8, 3, cream);
          });
          oval(50, 78, 1.8, 3, cream);
          shape(
            Path()
              ..moveTo(50, 21)
              ..quadraticBezierTo(32, -1, 32, 23)
              ..lineTo(21, 27)
              ..quadraticBezierTo(28, 36, 42, 32)
              ..quadraticBezierTo(50, 45, 58, 32)
              ..quadraticBezierTo(73, 36, 79, 27)
              ..lineTo(65, 22)
              ..quadraticBezierTo(70, 2, 50, 21)
              ..close(),
            StrawberryMilkColors.matcha,
          );
        } else {
          shape(
            Path()
              ..moveTo(49, 30)
              ..quadraticBezierTo(50, 5, 78, 14)
              ..quadraticBezierTo(71, 32, 49, 30)
              ..close(),
            StrawberryMilkColors.matcha,
          );
          shape(
            Path()
              ..moveTo(51, 32)
              ..cubicTo(6, 5, -9, 74, 48, 88)
              ..cubicTo(103, 82, 101, 9, 51, 32)
              ..close(),
            Color.lerp(pink, cream, .52)!,
          );
          canvas.drawPath(
            Path()
              ..moveTo(51, 32)
              ..quadraticBezierTo(59, 37, 58, 43),
            pen,
          );
        }
        oval(31, 37, 5, 2.5, white);
      default:
        mirror(() {
          if (bunny) {
            canvas.save();
            canvas.translate(34, 30);
            canvas.rotate(-.26);
            oval(0, 0, 10, 23, white, outline: true);
            oval(0, 0, 4, 15, pink);
            canvas.restore();
          } else if (cat) {
            shape(
              Path()
                ..moveTo(17, 48)
                ..quadraticBezierTo(13, 4, 29, 19)
                ..lineTo(46, 32)
                ..close(),
              coat,
            );
            shape(
              Path()
                ..moveTo(23, 39)
                ..lineTo(23, 25)
                ..lineTo(35, 35)
                ..close(),
              pink,
              outline: false,
            );
          } else if (!puppy) {
            oval(26, 30, 14, 14, panda ? ink : coat, outline: true);
            if (bear) oval(26, 30, 7, 7, cream);
          }
        });
        oval(
          50,
          bunny ? 61 : 55,
          puppy ? 34 : 38,
          bunny ? 26 : 31,
          coat,
          outline: true,
        );
        if (cat) {
          mirror(() {
            canvas.drawLine(const Offset(7, 56), const Offset(18, 58), pen);
            canvas.drawLine(const Offset(9, 67), const Offset(18, 64), pen);
          });
          oval(50, 31, 3, 6, tan);
        }
        if (puppy) {
          mirror(
            () => shape(
              Path()
                ..moveTo(30, 31)
                ..cubicTo(6, 18, -2, 74, 18, 62)
                ..quadraticBezierTo(24, 58, 30, 31)
                ..close(),
              tan,
            ),
          );
          oval(36, 52, 11, 13, Color.lerp(tan, cream, .4)!);
        }
        if (bear || puppy) oval(50, 65, 14, 11, white);
    }
    final y = bunny
        ? 60.0
        : id == 'star'
        ? 51.0
        : 54.0;
    mirror(() {
      if (panda) oval(35, y, 10, 12, ink);
      oval(29, y + 9, 5.8, 3.6, pink);
      if (panda) oval(36, y, 5.6, 6.6, white);
      oval(36, y, 4.3, 5.3, ink);
      oval(34.8, y - 1.9, 1.65, 1.65, white);
      if (size.shortestSide >= 42) oval(37.6, y + 2, .85, .85, white);
    });
    if (animal) {
      oval(50, y + 5, 3.3, 2.4, ink);
      mirror(
        () => canvas.drawPath(
          Path()
            ..moveTo(50, y + 6)
            ..quadraticBezierTo(48, y + 13, 43, y + 9),
          pen,
        ),
      );
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(45, y + 5)
          ..quadraticBezierTo(50, y + 12, 55, y + 5),
        pen,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Portrait oldDelegate) => oldDelegate.preset != preset;
}

class DearlyPresetPicker extends StatelessWidget {
  const DearlyPresetPicker({
    super.key,
    required this.selected,
    required this.onSelect,
  });
  final AvatarPreset? selected;
  final ValueChanged<AvatarPreset> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 5,
      runSpacing: 5,
      children: [
        for (final preset in AvatarPreset.presets)
          Builder(
            builder: (context) {
              final active = selected?.portraitId == preset.id;
              return Semantics(
                selected: active,
                button: true,
                child: Tooltip(
                  message: preset.label,
                  excludeFromSemantics: true,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () {
                      context.selectionFeedback();
                      onSelect(preset);
                    },
                    child: Container(
                      width: 48,
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: p.cardSurface,
                        border: Border.all(
                          color: active ? p.emphasis : p.cardBorder,
                          width: active ? 2.5 : 1,
                        ),
                      ),
                      child: DearlyPresetAvatar(preset: preset, size: 42),
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}
