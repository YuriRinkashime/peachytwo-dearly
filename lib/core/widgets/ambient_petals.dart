import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/dearly_theme.dart';

/// Only the painter listens to the clock. Navigator and branch TickerModes
/// mute it when covered, and the lifecycle listener stops it in background.
class AmbientPetals extends StatefulWidget {
  const AmbientPetals({super.key});

  @override
  State<AmbientPetals> createState() => _AmbientPetalsState();
}

class _AmbientPetalsState extends State<AmbientPetals>
    with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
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
  Widget build(BuildContext context) =>
      CustomPaint(painter: _PetalPainter(_clock, context.dearlyPalette));
}

class _PetalPainter extends CustomPainter {
  _PetalPainter(this.clock, this.palette) : super(repaint: clock);

  final Animation<double> clock;
  final DearlyPalette palette;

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
    final paint = Paint();
    for (var i = 0; i < 12; i++) {
      final phase = clock.value * 2 * math.pi + i * 2.4;
      final x = (.06 + ((i * 7) % 12) * .08) * size.width;
      final y = (i + .5) * size.height / 12;
      canvas.save();
      canvas.translate(x + 12 * math.cos(phase), y + 26 * math.sin(phase));
      canvas.rotate(.45 * math.sin(phase) + (i.isEven ? 0 : .65));
      canvas.scale(.75 + .12 * (i % 4));
      paint.color = (i.isEven ? palette.primaryDeep : palette.primary)
          .withValues(alpha: .26 + .1 * math.cos(phase));
      canvas.drawPath(i.isEven ? _spark : _petal, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_PetalPainter oldDelegate) =>
      oldDelegate.palette != palette || oldDelegate.clock != clock;
}
