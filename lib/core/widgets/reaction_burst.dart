import 'package:material_ui/material_ui.dart';

import '../theme/dearly_theme.dart';
import 'dearly_icons.dart';

/// Non-interactive overlay. Only the tapped item allocates a ticker, and
/// restarting the same burst never rebuilds the underlying photo or player.
class ReactionBurst extends StatefulWidget {
  const ReactionBurst({super.key, required this.emoji, this.size = 52});
  final String emoji;
  final double size;
  @override
  State<ReactionBurst> createState() => ReactionBurstState();
}

class ReactionBurstState extends State<ReactionBurst>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  bool _visible = false;

  void play() {
    if (context.reduceMotion) return;
    final controller = _controller ??= AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          setState(() => _visible = false);
        }
      });
    setState(() => _visible = true);
    controller
      ..duration = Duration(milliseconds: context.ultraMotion ? 720 : 550)
      ..forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion) {
      _controller?.stop();
      _visible = false;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    final progress = _controller!;
    final high = context.ultraMotion;
    final p = context.dearlyPalette;
    final size = widget.size;
    final opacity = progress.drive(
      TweenSequence<double>([
        TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 10),
        TweenSequenceItem(tween: ConstantTween(1.0), weight: 53),
        TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 37),
      ]),
    );
    final scale = progress.drive(
      CurveTween(
        curve: Interval(
          0,
          .64,
          curve: high ? const DearlySpring() : Curves.easeOutBack,
        ),
      ),
    );
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: Center(
            child: OverflowBox(
              maxWidth: size * 1.8,
              maxHeight: size * 1.8,
              child: FadeTransition(
                opacity: opacity,
                child: SlideTransition(
                  position: progress.drive(
                    Tween(
                      begin: const Offset(0, .12),
                      end: const Offset(0, -.26),
                    ).chain(CurveTween(curve: Curves.easeOutCubic)),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      ScaleTransition(
                        scale: scale,
                        child: RepaintBoundary(
                          child: Container(
                            width: size,
                            height: size,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: p.cardSurface,
                              border: Border.all(
                                color: p.cardBorder,
                                width: 1.4,
                              ),
                              boxShadow: high ? p.shadows : null,
                            ),
                            child: Text(
                              widget.emoji,
                              textScaler: TextScaler.noScaling,
                              style: TextStyle(
                                fontSize: size * .64,
                                height: 1.1,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (high)
                        for (final side in [-1.0, 1.0])
                          SlideTransition(
                            position: progress.drive(
                              Tween(
                                begin: Offset.zero,
                                end: Offset(2.5 * side, -1.2 * side),
                              ).chain(CurveTween(curve: Curves.easeOutCubic)),
                            ),
                            child: ScaleTransition(
                              scale: scale,
                              child: RepaintBoundary(
                                child: DearlyIcon(
                                  DearlyGlyph.star,
                                  size: size * .30,
                                ),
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
      ),
    );
  }
}
