import 'package:material_ui/material_ui.dart';

import '../theme/dearly_theme.dart';

/// Enter once per mount. Keep forms mounted when the graphics tier changes.
class CozyEntrance extends StatefulWidget {
  const CozyEntrance({super.key, required this.child, this.delayMs = 0});

  final Widget child;
  final int delayMs;

  @override
  State<CozyEntrance> createState() => _CozyEntranceState();
}

class _CozyEntranceState extends State<CozyEntrance>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _progress;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion) {
      _progress = kAlwaysCompleteAnimation;
      _controller?.stop();
    } else if (_progress == null) {
      final high = context.dearlyGraphicsQuality.enableSparklesAndGlow;
      final total = widget.delayMs + (high ? 420 : 300);
      final controller = _controller = AnimationController(vsync: this);
      _progress = controller.drive(
        CurveTween(
          curve: Interval(
            widget.delayMs / total,
            1,
            curve: Curves.easeOutCubic,
          ),
        ),
      );
      controller
        ..duration = Duration(milliseconds: total)
        ..forward();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final high = context.dearlyGraphicsQuality.enableSparklesAndGlow;
    return RepaintBoundary(
      child: FadeTransition(
        opacity: _progress!,
        child: SlideTransition(
          position: _progress!.drive(
            Tween(begin: Offset(0, high ? .085 : .04), end: Offset.zero),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Keeps the ink response and semantics of the underlying Material button.
class CozyPressScale extends StatefulWidget {
  const CozyPressScale({super.key, required this.child, this.enabled = true});
  final Widget child;
  final bool enabled;

  @override
  State<CozyPressScale> createState() => _CozyPressScaleState();
}

class _CozyPressScaleState extends State<CozyPressScale>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double> _scale(Curve curve) => TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: .94), weight: 25),
    TweenSequenceItem(
      tween: Tween(begin: .94, end: 1.0).chain(CurveTween(curve: curve)),
      weight: 75,
    ),
  ]).animate(_controller!);

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final animated = widget.enabled && !context.reduceMotion;
    if (animated) {
      _controller ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 320),
      );
    } else if (_controller != null && !_controller!.isDismissed) {
      // A disabled button can miss the release event while held.
      _controller!.reset();
    }
    return Listener(
      // Pause at the bottom of a press while held. A quick tap still
      // completes both parts of the sequence.
      onPointerDown: animated
          ? (_) {
              _controller!.reset();
              _controller!.animateTo(.25);
            }
          : null,
      onPointerUp: animated ? (_) => _controller!.forward() : null,
      onPointerCancel: animated ? (_) => _controller!.reverse() : null,
      child: RepaintBoundary(
        child: ScaleTransition(
          scale: animated
              ? _scale(
                  context.ultraMotion
                      ? const DearlySpring()
                      : Curves.easeOutBack,
                )
              : kAlwaysCompleteAnimation,
          child: widget.child,
        ),
      ),
    );
  }
}
