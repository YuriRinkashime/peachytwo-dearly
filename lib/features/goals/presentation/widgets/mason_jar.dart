import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/cozy_motion.dart';

/// The glass clips a full, pre-painted layer. Only the liquid's vertical
/// position changes, so deposits and withdrawals can retarget mid-fill.
class MasonJar extends StatefulWidget {
  const MasonJar({super.key, required this.progress});
  final double progress;
  @override
  State<MasonJar> createState() => _MasonJarState();
}

class _MasonJarState extends State<MasonJar> {
  int _celebration = 0;
  @override
  void didUpdateWidget(MasonJar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((widget.progress * 4).floor() > (oldWidget.progress * 4).floor() &&
        !context.reduceMotion) {
      _celebration++;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    final high = context.ultraMotion;
    final reduced = context.reduceMotion;
    final jar = SizedBox(
      width: 84,
      height: 100,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            left: 12,
            right: 12,
            top: 23,
            bottom: 9,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: ColoredBox(
                color: p.surfaceSoft,
                child: TweenAnimationBuilder<double>(
                  key: ValueKey((reduced, CozyReplayScope.maybeOf(context))),
                  duration: Duration(
                    milliseconds: reduced
                        ? 0
                        : high
                        ? 750
                        : 450,
                  ),
                  tween: Tween(
                    begin: reduced ? widget.progress : 0.0,
                    end: widget.progress,
                  ),
                  curve: Curves.easeOutCubic,
                  child: RepaintBoundary(
                    child: CustomPaint(painter: _Liquid(p)),
                  ),
                  builder: (_, value, child) => Transform.translate(
                    offset: Offset(0, 68 * (1 - value)),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
          RepaintBoundary(child: CustomPaint(painter: _Glass(p))),
        ],
      ),
    );
    return RepaintBoundary(
      child: Semantics(
        label: 'Date fund',
        value: '${(100 * widget.progress).round()}%',
        child: TweenAnimationBuilder<double>(
          key: ValueKey(reduced),
          tween: Tween(
            begin: _celebration.toDouble(),
            end: _celebration.toDouble(),
          ),
          duration: Duration(milliseconds: high ? 1100 : 680),
          child: jar,
          builder: (_, value, child) {
            final t = value % 1;
            final pulse = math.sin(t * math.pi);
            return Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                Transform.scale(
                  scale: 1 + pulse * (high ? .12 : .055),
                  child: child,
                ),
                if (t > 0)
                  for (final side in [-1, 1])
                    for (int i = 0; i < (high ? 3 : 1); i++)
                      Transform.translate(
                        offset: Offset(
                          side * (24 + 17 * t - i * 9),
                          -12 - 48 * t - i * 7,
                        ),
                        child: Opacity(
                          opacity: pulse,
                          child: Transform.scale(
                            scale: pulse,
                            child: RepaintBoundary(
                              child: Icon(
                                i == 1
                                    ? Icons.favorite_rounded
                                    : Icons.auto_awesome_rounded,
                                color: p.primaryDeep,
                                size: i == 0 ? 20 : 14,
                              ),
                            ),
                          ),
                        ),
                      ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Liquid extends CustomPainter {
  const _Liquid(this.p);
  final DearlyPalette p;
  @override
  void paint(Canvas c, Size size) {
    final paint = Paint()..color = p.primary;
    c.drawRect(Offset.zero & size, paint);
    c.drawPath(
      Path()
        ..moveTo(0, 6)
        ..cubicTo(16, 15, 36, 0, 60, 7)
        ..lineTo(60, 68)
        ..lineTo(0, 68)
        ..close(),
      paint..color = Color.lerp(p.primary, p.primaryDeep, .45)!,
    );
    for (final point in [
      const Offset(18, 14),
      const Offset(45, 35),
      const Offset(24, 57),
    ]) {
      c.save();
      c.translate(point.dx, point.dy);
      c.drawPath(
        Path()
          ..moveTo(0, -5)
          ..lineTo(1, -1)
          ..lineTo(4, 0)
          ..lineTo(1, 1)
          ..lineTo(0, 5)
          ..lineTo(-1, 1)
          ..lineTo(-4, 0)
          ..lineTo(-1, -1)
          ..close(),
        paint..color = p.cardSurface,
      );
      c.restore();
    }
    for (final point in [
      const Offset(35, 18),
      const Offset(17, 32),
      const Offset(40, 52),
    ]) {
      c.drawCircle(point, 2, paint..color = p.accentGlow);
    }
  }

  @override
  bool shouldRepaint(_Liquid old) => old.p != p;
}

class _Glass extends CustomPainter {
  const _Glass(this.p);
  final DearlyPalette p;
  @override
  void paint(Canvas c, Size size) {
    final outline = Paint()
      ..color = p.emphasis
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = p.cardSurface;
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(10, 21, 64, 72),
        const Radius.circular(16),
      ),
      outline,
    );
    c.drawLine(
      const Offset(18, 39),
      const Offset(18, 52),
      outline
        ..color = p.cardSurface
        ..strokeWidth = 4,
    );
    c.drawCircle(const Offset(18, 60), 2, fill);
    for (double y = 39; y < 85; y += 17) {
      c.drawLine(
        Offset(57, y),
        Offset(65, y),
        outline
          ..color = p.emphasis
          ..strokeWidth = 1.5,
      );
    }
    final lid = RRect.fromRectAndRadius(
      const Rect.fromLTWH(14, 8, 56, 16),
      const Radius.circular(6),
    );
    c.drawRRect(lid, fill..color = p.accentGlow);
    c.drawRRect(lid, outline..strokeWidth = 2);
    for (double x = 20; x < 70; x += 6) {
      c.drawLine(Offset(x, 13), Offset(x, 18), outline..strokeWidth = 1.25);
    }
    c.drawLine(
      const Offset(17, 26),
      const Offset(67, 26),
      outline
        ..color = p.primaryDeep
        ..strokeWidth = 3,
    );
    c.drawPath(
      Path()
        ..moveTo(42, 32)
        ..cubicTo(23, 20, 39, 15, 42, 22)
        ..cubicTo(45, 15, 61, 20, 42, 32)
        ..close(),
      fill..color = p.primaryDeep,
    );
  }

  @override
  bool shouldRepaint(_Glass old) => old.p != p;
}
