import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';

/// The reader plays this only after the server returns the opened letter.
class WaxLetter extends StatelessWidget {
  const WaxLetter({super.key, this.open = false, this.reveal = false});
  final bool open;
  final bool reveal;

  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    final animate = open && reveal && !context.reduceMotion;
    final size = open ? 86.0 : 72.0;
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: TweenAnimationBuilder<double>(
          key: ValueKey((open, animate)),
          tween: Tween(
            begin: animate
                ? 0.0
                : open
                ? 1.0
                : 0.0,
            end: open ? 1.0 : 0.0,
          ),
          duration: Duration(milliseconds: context.ultraMotion ? 980 : 620),
          child: RepaintBoundary(
            child: CustomPaint(painter: _Envelope(p, flap: false)),
          ),
          builder: (_, t, body) {
            final lift = const Interval(
              .32,
              1,
              curve: Curves.easeOutCubic,
            ).transform(t);
            final seal = const Interval(
              .14,
              .6,
              curve: Curves.easeInOut,
            ).transform(t);
            return Stack(
              fit: StackFit.expand,
              children: [
                body!,
                Transform.scale(
                  scaleY: 1 - 2 * lift,
                  scaleX: 1,
                  alignment: const Alignment(0, -.32),
                  child: RepaintBoundary(
                    child: CustomPaint(painter: _Envelope(p, flap: true)),
                  ),
                ),
                if (lift > 0)
                  Transform.translate(
                    offset: Offset(0, -size * .17 * lift),
                    child: Opacity(
                      opacity: lift,
                      child: Center(
                        child: RepaintBoundary(
                          child: Container(
                            width: size * .72,
                            height: size * .45,
                            decoration: BoxDecoration(
                              color: p.cardSurface,
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(color: p.cardBorder),
                            ),
                            child: Icon(
                              Icons.favorite_rounded,
                              color: p.primaryDeep,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (seal < 1)
                  Transform.translate(
                    offset: Offset(0, size * (.12 - .28 * seal)),
                    child: Opacity(
                      opacity: 1 - seal,
                      child: Transform.rotate(
                        angle: -.45 * seal,
                        child: Transform.scale(
                          scale: 1 + seal * .28,
                          child: Center(
                            child: RepaintBoundary(
                              child: DecoratedBox(
                                decoration: ShapeDecoration(
                                  color: p.primaryDeep,
                                  shape: StarBorder(
                                    points: 11,
                                    innerRadiusRatio: .87,
                                    pointRounding: .6,
                                    valleyRounding: .4,
                                    side: BorderSide(
                                      color: p.emphasis,
                                      width: 1.3,
                                    ),
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(7),
                                  child: Icon(
                                    Icons.favorite_rounded,
                                    size: 15,
                                    color: p.cardSurface,
                                  ),
                                ),
                              ),
                            ),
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

class _Envelope extends CustomPainter {
  const _Envelope(this.p, {required this.flap});
  final DearlyPalette p;
  final bool flap;
  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 100, size.height / 100);
    final pen = Paint()
      ..color = p.primaryDeep
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    if (flap) {
      final fold = Path()
        ..moveTo(3, 34)
        ..lineTo(97, 34)
        ..lineTo(55, 66)
        ..quadraticBezierTo(50, 70, 45, 66)
        ..close();
      c.drawPath(fold, Paint()..color = p.surfaceSoft);
      c.drawPath(fold, pen);
    } else {
      final paper = RRect.fromRectAndRadius(
        const Rect.fromLTWH(3, 34, 94, 59),
        const Radius.circular(6),
      );
      c.drawRRect(paper, Paint()..color = p.accentGlow);
      c.drawRRect(paper, pen);
      c.drawPath(
        Path()
          ..moveTo(5, 91)
          ..lineTo(50, 54)
          ..lineTo(95, 91),
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(_Envelope old) => p != old.p || flap != old.flap;
}
