import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/theme/strawberry_milk_theme.dart';
import '../../../../core/widgets/ambient_petals.dart';
import '../../domain/pet_models.dart';

/// The room and its props share a single static layer behind the pet.
class CozyRoom extends StatelessWidget {
  const CozyRoom({
    super.key,
    required this.backdrop,
    required this.props,
    required this.child,
  });
  final PetRoomBackdrop backdrop;
  final Set<PetRoomProp> props;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: AspectRatio(
            aspectRatio: 280 / 196,
            child: Stack(
              fit: StackFit.expand,
              children: [
                RepaintBoundary(
                  child: CustomPaint(
                    painter: _RoomPainter(
                      backdrop,
                      props,
                      context.reduceMotion,
                    ),
                  ),
                ),
                if (context.ultraMotion)
                  const IgnorePointer(child: AmbientPetals(count: 6)),
                Align(
                  alignment: const Alignment(0, .46),
                  child: FractionallySizedBox(
                    heightFactor: .69,
                    child: FittedBox(child: child),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Static shop preview using the same paint geometry as the equipped room.
class RoomPreview extends StatelessWidget {
  const RoomPreview({super.key, required this.backdrop});
  final PetRoomBackdrop backdrop;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: RepaintBoundary(
      child: CustomPaint(
        size: const Size(60, 42),
        painter: _RoomPainter(backdrop, const {}, context.reduceMotion),
      ),
    ),
  );
}

class _RoomPainter extends CustomPainter {
  _RoomPainter(this.room, this.props, this.flat);
  final PetRoomBackdrop room;
  final Set<PetRoomProp> props;
  final bool flat;
  static const cream = StrawberryMilkColors.creamyWhite;
  static const rose = StrawberryMilkColors.strawberryPrimary;
  static const peach = StrawberryMilkColors.peachGlow;
  static const pink = StrawberryMilkColors.blushSurface;
  static const wood = StrawberryMilkColors.honeyWood;
  static const green = StrawberryMilkColors.sage;
  static const leaf = StrawberryMilkColors.matcha;
  static const gold = StrawberryMilkColors.butter;
  static const ink = StrawberryMilkColors.warmCocoa;
  static const sky = StrawberryMilkColors.sky;
  static const violet = StrawberryMilkColors.twilight;

  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 280, size.height / 196);
    final paint = Paint();
    void box(double x, double y, double w, double h, double r, Color color) =>
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            Radius.circular(r),
          ),
          paint..color = color,
        );
    void oval(double x, double y, double rx, double ry, Color color) =>
        c.drawOval(
          Rect.fromCenter(center: Offset(x, y), width: 2 * rx, height: 2 * ry),
          paint..color = color,
        );
    void dot(double x, double y, double r, Color color) =>
        c.drawCircle(Offset(x, y), r, paint..color = color);
    void line(double x, double y, double u, double v, double w, Color color) =>
        c.drawLine(
          Offset(x, y),
          Offset(u, v),
          Paint()
            ..color = color
            ..strokeWidth = w
            ..strokeCap = StrokeCap.round,
        );
    void moon(double x, double y, double r, Color bg) {
      dot(x, y, r, gold);
      dot(x + r * .35, y - r * .27, r * .82, bg);
    }

    void cloud(double x, double y) {
      oval(x, y, 22, 5, cream);
      dot(x - 6, y - 4, 8, cream);
      dot(x + 5, y - 2, 6, cream);
    }

    const wall = Rect.fromLTWH(0, 0, 280, 196);
    c.drawRect(
      wall,
      flat
          ? (Paint()..color = room.topColor)
          : (Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [room.topColor, room.bottomColor],
              ).createShader(wall)),
    );

    // Retain the persisted shop IDs. Each scene illustrates its original theme.
    switch (room) {
      case PetRoomBackdrop.sunnyWindow:
        for (double x = 8; x < 280; x += 16) {
          box(x, 0, 4, 140, 0, peach.withValues(alpha: .42));
        }
        box(46, 8, 188, 112, 16, cream);
        box(52, 14, 176, 100, 12, sky);
        dot(184, 45, 20, gold);
        for (final x in [178.0, 190.0]) {
          dot(x, 44, 1.5, ink);
        }
        c.drawArc(
          const Rect.fromLTWH(181, 44, 6, 6),
          0,
          math.pi,
          false,
          Paint()
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3,
        );
        cloud(90, 43);
        cloud(196, 76);
        box(137, 10, 6, 106, 0, cream);
        box(52, 59, 176, 5, 0, cream);
        box(38, 115, 204, 7, 3, wood);
        for (final side in [0, 1]) {
          c.save();
          if (side == 1) {
            c.translate(280, 0);
            c.scale(-1, 1);
          }
          c.drawPath(
            Path()
              ..moveTo(24, 0)
              ..lineTo(85, 0)
              ..quadraticBezierTo(76, 52, 45, 77)
              ..lineTo(60, 115)
              ..quadraticBezierTo(40, 128, 20, 116)
              ..close(),
            paint..color = peach,
          );
          box(23, 74, 26, 7, 3, rose);
          c.restore();
        }
      case PetRoomBackdrop.starryLoft:
        for (int i = 0; i < 27; i++) {
          final x = (i * 79 % 280).toDouble(),
              y = (i * 41 % 114).toDouble() + 7;
          if (i % 3 == 0) {
            line(x - 3, y, x + 3, y, 1.5, cream);
            line(x, y - 4, x, y + 4, 1.5, cream);
          } else {
            dot(x, y, 1.3, cream);
          }
        }
        dot(140, 51, 46, violet);
        dot(140, 51, 41, room.topColor);
        moon(140, 43, 22, room.topColor);
        for (final side in [-1, 1]) {
          line(140 + side * 82, -3, 140 + side * 144, 62, 10, violet);
          line(140 + side * 82, 0, 140 + side * 144, 65, 2, room.accentColor);
        }
      case PetRoomBackdrop.peachMeadow:
        // Matcha cafe with a view across the meadow.
        box(0, 0, 280, 119, 0, sky);
        cloud(81, 53);
        cloud(217, 63);
        oval(58, 114, 123, 45, leaf);
        oval(240, 118, 136, 42, green);
        for (double x = 0; x < 280; x += 14) {
          dot(x, 88 + math.sin(x) * 7, 2, cream);
        }
        for (double x = 0; x < 280; x += 28) {
          box(x, -12, 28, 47, 13, x % 56 == 0 ? green : cream);
        }
        box(0, 107, 280, 32, 0, peach);
        box(0, 104, 280, 7, 0, wood);
        box(18, 46, 40, 47, 4, wood);
        box(21, 49, 34, 40, 3, green);
        oval(38, 74, 11, 2, cream);
        box(30, 62, 16, 11, 5, cream);
        line(37, 54, 37, 58, 2, cream);
        for (final x in [224.0, 245.0]) {
          box(x, 81, 16, 23, 4, cream);
          box(x, 78, 16, 5, 2, wood);
          box(x + 2, 91, 12, 11, 3, leaf);
        }
      case PetRoomBackdrop.sakuraCafe:
        // Blossom-lined cafe balcony.
        oval(140, 140, 154, 64, peach);
        for (double x = 0; x < 280; x += 18) {
          box(x, 91, 5, 52, 2, cream);
        }
        box(0, 88, 280, 7, 3, cream);
        for (final side in [-1, 1]) {
          final x = 140 + side * 124.0;
          line(x, 140, x - side * 9, 23, 10, wood);
          line(x, 64, x - side * 70, 11, 6, wood);
          for (int i = 0; i < 22; i++) {
            final u = x - side * (i * 47 % 114 - 21),
                v = (i * 37 % 45).toDouble();
            dot(u, v, 15, i % 2 == 0 ? room.bottomColor : room.accentColor);
            for (int j = 0; j < 5; j++) {
              dot(
                u + math.cos(j * 1.257) * 5,
                v + math.sin(j * 1.257) * 5,
                4,
                pink,
              );
            }
            dot(u, v, 2, gold);
          }
        }
      case PetRoomBackdrop.cozyLibrary:
        for (double y = 12; y < 130; y += 40) {
          for (double x = 8; x < 275; x += 14) {
            final h = 20 + (x + y) % 13;
            box(
              x,
              y + 32 - h,
              12,
              h,
              2,
              [green, rose, peach, violet][(x + y).toInt() % 7 % 4],
            );
            box(x + 2, y + 26, 8, 2, 1, cream);
          }
          box(0, y + 32, 280, 6, 0, wood);
        }
    }
    final floor = room.isDark ? violet : StrawberryMilkColors.warmDawn;
    box(0, 137, 280, 59, 0, floor);
    for (double x = -40; x <= 320; x += 40) {
      line(x, 138, 140 + (x - 140) * 1.4, 196, 1, wood.withValues(alpha: .34));
    }
    box(0, 133, 280, 6, 0, room.isDark ? room.accentColor : wood);
    oval(140, 167, 91, 22, room.accentColor);
    oval(140, 166, 85, 19, cream);
    oval(140, 166, 81, 16, pink);

    if (props.contains(PetRoomProp.fairyLights)) {
      double y(double x) => 5 + 19 * math.sin(x * math.pi / 280);
      for (double x = 0; x < 280; x += 4) {
        line(x, y(x), x + 4, y(x + 4), 1.6, ink);
      }
      for (double x = 10; x < 280; x += 20) {
        final v = y(x);
        line(x, v, x, v + 5, 2, ink);
        if (!flat) dot(x, v + 8, 8, gold.withValues(alpha: .32));
        dot(x, v + 8, 4.5, x % 40 == 10 ? gold : rose);
        dot(x - 1, v + 7, 1.6, cream);
      }
    }
    if (props.contains(PetRoomProp.moonLamp)) {
      // The lamp sits on a two-tier scratching tree.
      box(223, 148, 51, 8, 4, wood);
      box(244, 76, 10, 75, 4, wood);
      for (double y = 82; y < 148; y += 5) {
        line(244, y, 254, y + 2, 1.6, peach);
      }
      box(220, 111, 42, 8, 4, wood);
      box(234, 72, 40, 8, 4, wood);
      line(268, 80, 268, 99, 1.6, ink);
      dot(268, 101, 5, rose);
      dot(254, 56, 17, violet);
      moon(254, 56, 12, violet);
    }
    if (props.contains(PetRoomProp.vinylPlayer)) {
      box(9, 78, 53, 8, 4, wood);
      box(13, 52, 45, 26, 5, peach);
      dot(31, 65, 12, ink);
      dot(31, 65, 5, rose);
      dot(31, 65, 1.6, cream);
      line(52, 57, 44, 70, 3, wood);
    }
    if (props.contains(PetRoomProp.pottedMonstera)) {
      for (int i = -2; i <= 2; i++) {
        c.save();
        c.translate(33, 142);
        c.rotate(i * .54);
        line(0, 0, 0, -32, 2, green);
        oval(0, -29, 8, 15, i.isEven ? green : leaf);
        line(0, -18, 0, -34, 1, cream);
        c.restore();
      }
      box(18, 137, 30, 25, 7, wood);
      box(15, 134, 36, 9, 4, peach);
      dot(33, 151, 4, cream);
    }
    if (props.contains(PetRoomProp.teaSet)) {
      oval(57, 181, 36, 7, wood);
      oval(57, 179, 32, 5, peach);
      for (final x in [44.0, 69.0]) {
        dot(x + 10, 171, 6, cream);
        dot(x + 10, 171, 3, wood);
        box(x - 10, 165, 20, 15, 7, cream);
        oval(x, 165, 10, 4, cream);
        oval(x, 165, 8, 2.8, green);
      }
    }
    if (props.contains(PetRoomProp.plushCushion)) {
      oval(223, 178, 29, 10, rose);
      oval(223, 175, 29, 8, peach);
      oval(223, 161, 16, 15, wood);
      oval(223, 162, 9, 11, cream);
      for (final x in [210.0, 236.0]) {
        dot(x, 132, 7, wood);
        dot(x, 132, 4, peach);
        dot(x, 170, 7, wood);
      }
      oval(223, 143, 19, 16, wood);
      for (final x in [216.0, 230.0]) {
        dot(x, 142, 2, ink);
      }
      oval(223, 149, 7, 5, cream);
      oval(223, 147, 3, 2, ink);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_RoomPainter old) =>
      room != old.room || flat != old.flat || !setEquals(props, old.props);
}
