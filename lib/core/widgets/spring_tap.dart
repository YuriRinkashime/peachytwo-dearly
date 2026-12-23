import 'package:material_ui/material_ui.dart';

import '../theme/dearly_theme.dart';

/// Keeps the ink response and semantics of the underlying Material button.
class SpringTap extends StatefulWidget {
  const SpringTap({super.key, required this.child, this.enabled = true});
  final Widget child;
  final bool enabled;

  @override
  State<SpringTap> createState() => _SpringTapState();
}

class _SpringTapState extends State<SpringTap>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 350),
  );
  late final _scale = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1.0, end: .93), weight: 22),
    TweenSequenceItem(
      tween: Tween(
        begin: .93,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeOutBack)),
      weight: 78,
    ),
  ]).animate(_controller);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) return widget.child;
    return Listener(
      onPointerDown: widget.enabled
          ? (_) => _controller.forward(from: 0)
          : null,
      child: ScaleTransition(scale: _scale, child: widget.child),
    );
  }
}
