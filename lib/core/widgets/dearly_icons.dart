import 'package:material_ui/material_ui.dart';

import '../notifications/notification_models.dart';
import '../theme/dearly_theme.dart';

enum DearlyGlyph {
  peach,
  heart,
  chat,
  community,
  home,
  decide,
  play,
  photos,
  goals,
  bucket,
  jar,
  letter,
  gift,
  link,
  voucher,
  paw,
  moon,
  star,
  medal,
  lock,
  pen,
  bell,
}

/// Rounded, two-tone artwork on a 24-unit grid. The outline carries the
/// silhouette even on unselected tabs and pale themes.
class DearlyIcon extends StatelessWidget {
  const DearlyIcon(this.glyph, {super.key, this.size = 24, this.active = true});
  final DearlyGlyph glyph;
  final double size;
  final bool active;
  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    return CustomPaint(
      size: Size.square(size),
      painter: _GlyphPainter(
        glyph,
        active ? p.emphasis : p.textSecondary,
        active ? Color.lerp(p.primary, p.surfaceSoft, .37)! : p.surfaceSoft,
        p.cardSurface,
      ),
    );
  }
}

/// Shared badge for illustrated features and standard Android actions.
class DearlyIconBadge extends StatelessWidget {
  const DearlyIconBadge({super.key, required this.child, this.size = 40});
  final Widget child;
  final double size;
  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Color.lerp(p.surfaceSoft, p.accentGlow, .22),
        borderRadius: BorderRadius.circular(size * .4),
        border: Border.all(color: p.cardBorder),
      ),
      child: IconTheme(
        data: IconThemeData(color: p.emphasis, size: size * .56),
        child: child,
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.ink, this.fill, this.paper);
  final DearlyGlyph glyph;
  final Color ink, fill, paper;

  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 24, size.height / 24);
    final pen = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final paint = Paint();
    void line(Path path) => c.drawPath(path, pen);
    void draw(Path path, [Color? color]) {
      c.drawPath(path, paint..color = color ?? fill);
      line(path);
    }

    void box(
      double x,
      double y,
      double w,
      double h,
      double r, [
      Color? color,
    ]) => draw(
      Path()..addRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
      ),
      color,
    );
    void dot(double x, double y, double r, [Color? color]) =>
        c.drawCircle(Offset(x, y), r, paint..color = color ?? ink);
    void ring(double x, double y, double r, [Color? color]) => draw(
      Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r)),
      color,
    );
    void heart() {
      draw(
        Path()
          ..moveTo(12, 21)
          ..cubicTo(-7, 10, 6, -1, 12, 7)
          ..cubicTo(18, -1, 31, 10, 12, 21)
          ..close(),
      );
      dot(7.5, 9, 1.5, paper);
    }

    void star() {
      draw(
        Path()
          ..moveTo(12, 2)
          ..lineTo(15.4, 8)
          ..lineTo(22, 9.5)
          ..lineTo(17.5, 14.5)
          ..lineTo(18.3, 21)
          ..lineTo(12, 18)
          ..lineTo(5.7, 21)
          ..lineTo(6.5, 14.5)
          ..lineTo(2, 9.5)
          ..lineTo(8.6, 8)
          ..close(),
      );
    }

    switch (glyph) {
      case DearlyGlyph.peach:
        draw(
          Path()
            ..moveTo(12, 8)
            ..quadraticBezierTo(12, 1, 20, 2)
            ..quadraticBezierTo(19, 8, 12, 8)
            ..close(),
          paper,
        );
        draw(
          Path()
            ..moveTo(12, 8)
            ..cubicTo(1, 1, -3, 18, 12, 22)
            ..cubicTo(27, 19, 23, 3, 12, 8)
            ..close(),
        );
        line(
          Path()
            ..moveTo(12, 8)
            ..quadraticBezierTo(15, 10, 14, 13),
        );
        dot(7, 11, 1.5, paper);
      case DearlyGlyph.heart:
        heart();
      case DearlyGlyph.home:
        draw(
          Path()
            ..moveTo(3, 11)
            ..quadraticBezierTo(3, 9, 5, 8)
            ..lineTo(10, 4)
            ..quadraticBezierTo(12, 2, 14, 4)
            ..lineTo(19, 8)
            ..quadraticBezierTo(21, 9, 21, 11)
            ..lineTo(21, 17)
            ..quadraticBezierTo(21, 21, 17, 21)
            ..lineTo(7, 21)
            ..quadraticBezierTo(3, 21, 3, 17)
            ..close(),
        );
        c.translate(6, 7);
        c.scale(.5);
        pen.strokeWidth = 2.8;
        heart();
      case DearlyGlyph.chat:
        draw(
          Path()
            ..moveTo(6, 17)
            ..cubicTo(-1, 13, 2, 3, 12, 3)
            ..cubicTo(26, 3, 25, 20, 11, 19)
            ..lineTo(5, 22)
            ..close(),
        );
        for (final x in [8.0, 12.0, 16.0]) {
          dot(x, 11, 1.2);
        }
      case DearlyGlyph.community:
        ring(16, 8, 4, paper);
        box(10, 13, 12, 7, 3, paper);
        ring(8.5, 7, 4.5);
        box(2, 13, 13, 8, 4);
      case DearlyGlyph.decide:
        ring(12, 12, 9.5);
        draw(
          Path()
            ..moveTo(16.5, 7.5)
            ..lineTo(14, 14)
            ..lineTo(7.5, 16.5)
            ..lineTo(10, 10)
            ..close(),
          paper,
        );
      case DearlyGlyph.play:
        draw(
          Path()
            ..moveTo(8, 6)
            ..lineTo(16, 6)
            ..cubicTo(24, 5, 25, 26, 17, 17)
            ..lineTo(15, 15)
            ..lineTo(9, 15)
            ..lineTo(7, 17)
            ..cubicTo(-1, 26, 0, 5, 8, 6)
            ..close(),
        );
        line(
          Path()
            ..moveTo(6, 11)
            ..lineTo(10, 11)
            ..moveTo(8, 9)
            ..lineTo(8, 13),
        );
        dot(15, 12, 1.15);
        dot(18, 10, 1.15);
      case DearlyGlyph.photos:
        box(2.5, 3.5, 19, 17, 4);
        dot(8, 9, 2, paper);
        line(
          Path()
            ..moveTo(3, 17)
            ..lineTo(8, 14)
            ..lineTo(11, 16)
            ..lineTo(16, 11)
            ..lineTo(21, 15),
        );
      case DearlyGlyph.goals:
        draw(
          Path()
            ..moveTo(5, 5)
            ..cubicTo(11, 0, 14, 9, 21, 4)
            ..lineTo(21, 15)
            ..cubicTo(14, 20, 11, 11, 5, 16)
            ..close(),
        );
        line(
          Path()
            ..moveTo(5, 3)
            ..lineTo(5, 22),
        );
      case DearlyGlyph.bucket:
        box(4, 4, 16, 18, 4);
        box(8, 2, 8, 5, 2, paper);
        line(
          Path()
            ..moveTo(8, 14)
            ..lineTo(11, 17)
            ..lineTo(16, 11),
        );
      case DearlyGlyph.jar:
        box(4, 6, 16, 16, 5);
        box(5, 2, 14, 5, 2, paper);
        c.translate(6, 8);
        c.scale(.5);
        pen.strokeWidth = 2.8;
        heart();
      case DearlyGlyph.letter:
        box(2, 5, 20, 15, 4);
        line(
          Path()
            ..moveTo(3, 7)
            ..lineTo(12, 14)
            ..lineTo(21, 7),
        );
        ring(12, 14, 2.4, paper);
      case DearlyGlyph.link:
        c.translate(12, 12);
        c.rotate(.7854);
        box(-5, -11, 10, 10, 4);
        box(-5, 1, 10, 10, 4);
        line(
          Path()
            ..moveTo(0, -5)
            ..lineTo(0, 5),
        );
      case DearlyGlyph.gift:
        draw(
          Path()
            ..moveTo(12, 8)
            ..cubicTo(0, 7, 8, -4, 12, 8)
            ..cubicTo(16, -4, 24, 7, 12, 8),
          paper,
        );
        box(4, 10, 16, 12, 3);
        box(2, 8, 20, 5, 2, paper);
        line(
          Path()
            ..moveTo(12, 8)
            ..lineTo(12, 22),
        );
      case DearlyGlyph.voucher:
        draw(
          Path()
            ..moveTo(2, 5)
            ..lineTo(22, 5)
            ..lineTo(22, 9)
            ..cubicTo(18, 9, 18, 15, 22, 15)
            ..lineTo(22, 19)
            ..lineTo(2, 19)
            ..lineTo(2, 15)
            ..cubicTo(6, 15, 6, 9, 2, 9)
            ..close(),
        );
        for (final y in [8.0, 12.0, 16.0]) {
          dot(14, y, 1);
        }
      case DearlyGlyph.paw:
        draw(
          Path()
            ..moveTo(12, 20)
            ..cubicTo(-3, 26, 7, 10, 12, 10)
            ..cubicTo(17, 10, 27, 26, 12, 20)
            ..close(),
        );
        dot(4, 10, 2.2);
        dot(9, 5, 2.4);
        dot(15, 5, 2.4);
        dot(20, 10, 2.2);
      case DearlyGlyph.moon:
        draw(
          Path()
            ..moveTo(11, 3)
            ..cubicTo(-4, 6, 4, 28, 17, 20)
            ..quadraticBezierTo(20, 18, 21, 15)
            ..cubicTo(13, 17, 7, 11, 11, 3)
            ..close(),
        );
        dot(17, 7, 2);
      case DearlyGlyph.star:
        star();
      case DearlyGlyph.medal:
        draw(
          Path()
            ..moveTo(5, 21)
            ..lineTo(8, 12)
            ..lineTo(16, 12)
            ..lineTo(19, 21)
            ..lineTo(12, 18)
            ..close(),
        );
        ring(12, 9, 7, paper);
        dot(12, 9, 4, fill);
      case DearlyGlyph.lock:
        box(7, 3, 10, 14, 5, paper);
        box(4, 10, 16, 12, 4);
        dot(12, 16, 2);
      case DearlyGlyph.pen:
        draw(
          Path()
            ..moveTo(3, 21)
            ..lineTo(5, 14)
            ..lineTo(16, 3)
            ..cubicTo(19, 0, 24, 5, 21, 8)
            ..lineTo(10, 19)
            ..close(),
        );
        line(
          Path()
            ..moveTo(14, 5)
            ..lineTo(19, 10)
            ..moveTo(5, 14)
            ..lineTo(10, 19),
        );
      case DearlyGlyph.bell:
        ring(12, 18, 3.5, paper);
        draw(
          Path()
            ..moveTo(5, 10)
            ..cubicTo(5, 0, 19, 0, 19, 10)
            ..quadraticBezierTo(19, 14, 21, 16)
            ..quadraticBezierTo(12, 20, 3, 16)
            ..quadraticBezierTo(5, 14, 5, 10),
        );
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter oldDelegate) =>
      glyph != oldDelegate.glyph ||
      ink != oldDelegate.ink ||
      fill != oldDelegate.fill ||
      paper != oldDelegate.paper;
}

extension NotificationGlyph on CoupleNotificationType {
  DearlyGlyph get glyph => switch (this) {
    CoupleNotificationType.boop => DearlyGlyph.peach,
    CoupleNotificationType.chat ||
    CoupleNotificationType.comment => DearlyGlyph.chat,
    CoupleNotificationType.petCare => DearlyGlyph.paw,
    CoupleNotificationType.doodle => DearlyGlyph.pen,
    CoupleNotificationType.capsule => DearlyGlyph.lock,
    CoupleNotificationType.loveNote => DearlyGlyph.letter,
    CoupleNotificationType.match => DearlyGlyph.star,
    CoupleNotificationType.dailyAnswer => DearlyGlyph.play,
    CoupleNotificationType.mood ||
    CoupleNotificationType.unlinkRequest ||
    CoupleNotificationType.unlinkCancelled ||
    CoupleNotificationType.unlinkCompleted => DearlyGlyph.heart,
    CoupleNotificationType.system => DearlyGlyph.bell,
  };
}
