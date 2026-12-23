import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';

/// Keep the contents still while the whole layer moves. An existing result
/// mounted from history is already at its final scale.
class PlayReveal extends StatelessWidget {
  const PlayReveal({super.key, required this.child});

  final Widget child;

  static Widget _transition(Widget child, Animation<double> animation) {
    return FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: animation.drive(Tween(begin: .92, end: 1.0)),
        alignment: Alignment.topCenter,
        child: RepaintBoundary(child: child),
      ),
    );
  }

  static Widget _layout(Widget? current, List<Widget> previous) {
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        for (final old in previous)
          ExcludeSemantics(child: IgnorePointer(child: old)),
        ?current,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 320),
      reverseDuration: const Duration(milliseconds: 140),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: _transition,
      layoutBuilder: _layout,
      child: child,
    );
  }
}

class PlayPill extends StatelessWidget {
  const PlayPill({
    super.key,
    required this.label,
    required this.icon,
    this.fill,
  });

  final String label;
  final IconData icon;
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill ?? p.surfaceSoft,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: p.textPrimary, size: 17),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: p.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Preserve the native button's focus, keyboard and accessibility actions.
/// A short tap still finishes the press before returning to full size.
class PlayChoice extends StatefulWidget {
  const PlayChoice({super.key, required this.onPressed, required this.child});

  final VoidCallback? onPressed;
  final Widget child;

  @override
  State<PlayChoice> createState() => _PlayChoiceState();
}

class _PlayChoiceState extends State<PlayChoice>
    with SingleTickerProviderStateMixin {
  late final _press = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 85),
    reverseDuration: const Duration(milliseconds: 140),
  );

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final button = TextButton(
      onPressed: widget.onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: EdgeInsets.zero,
        overlayColor: Colors.transparent,
        splashFactory: NoSplash.splashFactory,
        animationDuration: Duration.zero,
        enableFeedback: false,
      ),
      child: widget.child,
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      return button;
    }
    return Listener(
      onPointerDown: widget.onPressed == null ? null : (_) => _press.forward(),
      onPointerCancel: (_) => _press.reverse(),
      onPointerUp: widget.onPressed == null
          ? null
          : (_) => _press.forward().then((_) => _press.reverse()),
      child: ScaleTransition(
        scale: _press.drive(Tween(begin: 1.0, end: .955)),
        child: RepaintBoundary(child: button),
      ),
    );
  }
}
