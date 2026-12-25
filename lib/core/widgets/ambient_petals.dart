import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/dearly_theme.dart';

/// Each particle moves as a cached layer. Pause off-route and in background.
class AmbientPetals extends StatefulWidget {
  const AmbientPetals({super.key, this.count = 14});
  final int count;

  @override
  State<AmbientPetals> createState() => _AmbientPetalsState();
}

class _AmbientPetalsState extends State<AmbientPetals>
    with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  );
  late final AppLifecycleListener _lifecycle;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: _sync);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible =
        context.ultraMotion &&
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true);
    _sync(WidgetsBinding.instance.lifecycleState);
  }

  void _sync(AppLifecycleState? state) {
    final running =
        _visible && (state == null || state == AppLifecycleState.resumed);
    if (running == _clock.isAnimating) return;
    if (running) {
      _clock.repeat();
    } else {
      _clock.stop();
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          for (var i = 0; i < widget.count; i++)
            Align(
              alignment: Alignment(switch (i % 4) {
                0 => -.96,
                2 => .96,
                _ => -.7 + ((i * 5) % 14) * .1,
              }, 2 * (i + .5) / widget.count - 1),
              child: AnimatedBuilder(
                animation: _clock,
                child: RepaintBoundary(
                  child: CustomPaint(
                    size: const Size.square(16),
                    painter: _PetalPainter(
                      i.isEven,
                      i.isEven ? p.primaryDeep : p.primary,
                    ),
                  ),
                ),
                builder: (_, child) {
                  final phase = _clock.value * 2 * math.pi + i * 2.4;
                  final wave = math.sin(phase);
                  final drift = math.cos(phase);
                  return Transform.translate(
                    offset: Offset((i.isEven ? 6 : 22) * drift, 38 * wave),
                    child: Transform.rotate(
                      angle: .45 * wave + (i.isEven ? 0 : .65),
                      child: Transform.scale(
                        scale: 1.1 + .16 * drift,
                        child: Opacity(
                          opacity: .39 + .15 * drift,
                          child: child,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _PetalPainter extends CustomPainter {
  _PetalPainter(this.spark, this.color);
  final bool spark;
  final Color color;

  final _spark = Path()
    ..moveTo(0, -7)
    ..quadraticBezierTo(1, -1, 5, 0)
    ..quadraticBezierTo(1, 1, 0, 7)
    ..quadraticBezierTo(-1, 1, -5, 0)
    ..quadraticBezierTo(-1, -1, 0, -7);
  final _petal = Path()
    ..moveTo(0, -6)
    ..quadraticBezierTo(7, 1, 0, 6)
    ..quadraticBezierTo(-7, 1, 0, -6);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.drawPath(spark ? _spark : _petal, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PetalPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.spark != spark;
}
