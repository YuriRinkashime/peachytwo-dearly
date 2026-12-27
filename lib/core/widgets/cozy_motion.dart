import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/dearly_theme.dart';

/// Broadcasts a monotonically increasing [token] whenever an enclosing tab,
/// bottom-nav branch, or segmented section becomes active so descendant
/// [CozyEntrance] widgets smoothly replay their entrance animation.
class CozyReplayScope extends InheritedWidget {
  const CozyReplayScope({super.key, required this.token, required super.child});

  final int token;

  static int? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CozyReplayScope>()?.token;

  @override
  bool updateShouldNotify(CozyReplayScope oldWidget) =>
      oldWidget.token != token;
}

/// GPU-composited fade + subtle vertical slide entrance.
///
/// Plays on mount and, when [replayOnTabSwitch] is `true`, smoothly replays
/// whenever an ancestor [CozyReplayScope.token] increments. Always instant in
/// `GraphicsQuality.lite` or when reduced motion is enabled, and never replays
/// spuriously when only graphics tier changes.
class CozyEntrance extends StatefulWidget {
  const CozyEntrance({
    super.key,
    required this.child,
    this.delayMs = 0,
    this.replayOnTabSwitch = true,
  });

  final Widget child;
  final int delayMs;
  final bool replayOnTabSwitch;

  @override
  State<CozyEntrance> createState() => _CozyEntranceState();
}

class _CozyEntranceState extends State<CozyEntrance>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double> _progress = kAlwaysCompleteAnimation;
  bool _hasStartedOnce = false;
  bool _replaying = false;
  int? _lastReplayToken;

  void _startAnimation({required bool isReplay}) {
    final high = context.dearlyGraphicsQuality.enableSparklesAndGlow;
    _replaying = isReplay;
    final baseMs = high ? 320 : 260;
    final effectiveDelay = isReplay
        ? math.min(widget.delayMs, 90)
        : math.min(widget.delayMs, 180);
    final totalMs = effectiveDelay + baseMs;

    final controller = _controller ??= AnimationController(vsync: this);
    controller.duration = Duration(milliseconds: totalMs);
    _progress = controller.drive(
      CurveTween(
        curve: Interval(effectiveDelay / totalMs, 1.0, curve: Curves.linear),
      ),
    );
    controller.forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scopeToken = widget.replayOnTabSwitch
        ? CozyReplayScope.maybeOf(context)
        : null;

    if (context.reduceMotion || !TickerMode.valuesOf(context).enabled) {
      _progress = kAlwaysCompleteAnimation;
      _controller?.stop();
      _hasStartedOnce = true;
      _lastReplayToken = scopeToken;
      return;
    }

    final shouldPlayInitial = !_hasStartedOnce;
    final shouldReplay =
        widget.replayOnTabSwitch &&
        scopeToken != null &&
        _lastReplayToken != null &&
        scopeToken != _lastReplayToken;

    _lastReplayToken = scopeToken;

    if (shouldPlayInitial || shouldReplay) {
      _hasStartedOnce = true;
      _startAnimation(isReplay: shouldReplay);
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
        // A swipe can already have exposed this page before it settles.
        opacity: _progress
            .drive(CurveTween(curve: Curves.easeOutCubic))
            .drive(Tween(begin: _replaying ? .55 : 0.0, end: 1.0)),
        // Fixed travel keeps a long list as quiet as a short card.
        child: AnimatedBuilder(
          animation: _progress,
          child: RepaintBoundary(child: widget.child),
          builder: (context, child) => Transform.translate(
            offset: Offset(
              0,
              (high ? 12 : 8) *
                  (1 - const DearlySpring().transform(_progress.value)),
            ),
            child: child,
          ),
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

/// Slide a short, pre-laid-out strip through the final label's bounds.
/// TalkBack always reads the final value.
class CozyCount extends StatefulWidget {
  const CozyCount({
    super.key,
    required this.value,
    required this.format,
    this.style,
  });
  final int value;
  final String Function(int) format;
  final TextStyle? style;
  @override
  State<CozyCount> createState() => _CozyCountState();
}

class _CozyCountState extends State<CozyCount> {
  int? _token;
  int _from = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final token = CozyReplayScope.maybeOf(context);
    if (context.reduceMotion || token != _token) {
      _from = context.reduceMotion ? widget.value : 0;
      _token = token;
    }
  }

  @override
  void didUpdateWidget(CozyCount oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _from = context.reduceMotion ? widget.value : oldWidget.value;
    }
  }

  @override
  Widget build(BuildContext context) {
    final delta = widget.value - _from;
    final steps = math.min(delta.abs(), 3);
    Widget label(int n) => Text(
      widget.format(n),
      textAlign: TextAlign.center,
      style: widget.style,
    );
    if (context.reduceMotion || steps == 0) return label(widget.value);
    return RepaintBoundary(
      child: ClipRect(
        child: TweenAnimationBuilder<double>(
          key: ValueKey((_token, widget.value)),
          tween: Tween(begin: steps.toDouble(), end: 0),
          duration: Duration(milliseconds: context.ultraMotion ? 440 : 320),
          curve: Curves.easeOutCubic,
          builder: (_, offset, child) => FractionalTranslation(
            translation: Offset(0, offset),
            child: child,
          ),
          child: RepaintBoundary(
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                label(widget.value),
                for (int i = 1; i <= steps; i++)
                  Positioned.fill(
                    child: ExcludeSemantics(
                      child: FractionalTranslation(
                        translation: Offset(0, -i.toDouble()),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: label(
                            widget.value - (delta * i / steps).round(),
                          ),
                        ),
                      ),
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

/// Only the fill's horizontal scale changes.
class CozyProgressBar extends StatelessWidget {
  const CozyProgressBar({
    super.key,
    required this.value,
    required this.color,
    required this.backgroundColor,
    this.minHeight = 8,
  });
  final double value;
  final Color color;
  final Color backgroundColor;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final fraction = value.clamp(0.0, 1.0);
    final reduced =
        context.reduceMotion || !TickerMode.valuesOf(context).enabled;
    final token = CozyReplayScope.maybeOf(context);
    final start = AlignmentDirectional.centerStart.resolve(
      Directionality.of(context),
    );
    return Semantics(
      value: '${(fraction * 100).round()}%',
      child: RepaintBoundary(
        child: SizedBox(
          height: minHeight,
          width: double.infinity,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              shape: const StadiumBorder(),
              color: backgroundColor,
            ),
            child: TweenAnimationBuilder<double>(
              key: ValueKey((token, reduced)),
              tween: Tween(begin: reduced ? fraction : 0.0, end: fraction),
              duration: reduced
                  ? Duration.zero
                  : Duration(milliseconds: context.ultraMotion ? 490 : 340),
              curve: Curves.easeOutCubic,
              builder: (_, scale, child) => Transform.scale(
                scaleX: scale,
                alignment: start,
                child: child,
              ),
              child: RepaintBoundary(
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    shape: const StadiumBorder(),
                    color: color,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Celebrate only a change to success, never a completed item mounting
/// in a scrolling list. No overlay or timer survives the control.
class CozyCelebration extends StatefulWidget {
  const CozyCelebration({
    super.key,
    required this.complete,
    required this.child,
  });
  final bool complete;
  final Widget child;
  @override
  State<CozyCelebration> createState() => _CozyCelebrationState();
}

class _CozyCelebrationState extends State<CozyCelebration>
    with SingleTickerProviderStateMixin {
  AnimationController? _burst;

  @override
  void didUpdateWidget(CozyCelebration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.complete) {
      _burst?.stop();
    } else if (!oldWidget.complete &&
        !context.reduceMotion &&
        TickerMode.valuesOf(context).enabled) {
      final burst = _burst ??= AnimationController(vsync: this)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) setState(() {});
        });
      burst
        ..duration = Duration(milliseconds: context.ultraMotion ? 620 : 460)
        ..forward(from: 0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion || !TickerMode.valuesOf(context).enabled) {
      _burst?.stop();
    }
  }

  @override
  void dispose() {
    _burst?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final burst = _burst;
    final count = context.ultraMotion ? 10 : 6;
    final p = context.dearlyPalette;
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        widget.child,
        if (burst != null && burst.isAnimating)
          Positioned.fill(
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: RepaintBoundary(
                  child: FadeTransition(
                    opacity: burst
                        .drive(CurveTween(curve: const Interval(.35, 1)))
                        .drive(Tween(begin: 1.0, end: 0.0)),
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: [
                        for (int i = 0; i < count; i++)
                          SlideTransition(
                            position: burst
                                .drive(CurveTween(curve: Curves.easeOutCubic))
                                .drive(
                                  Tween(
                                    begin: Offset.zero,
                                    end: Offset.fromDirection(
                                      2 * math.pi * i / count - .4,
                                      i.isEven ? 4.3 : 3.3,
                                    ),
                                  ),
                                ),
                            child: RepaintBoundary(
                              child: Icon(
                                i.isEven
                                    ? Icons.auto_awesome_rounded
                                    : Icons.favorite_rounded,
                                color: i.isEven ? p.primaryDeep : p.primary,
                                size: 14,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
