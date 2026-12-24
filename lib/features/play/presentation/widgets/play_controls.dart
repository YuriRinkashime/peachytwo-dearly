import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/cozy_motion.dart';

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
    if (context.reduceMotion) return child;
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
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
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

/// Concise 1-line "How it works" tip banner for each Play mini-game.
class PlayHowItWorksBanner extends StatelessWidget {
  const PlayHowItWorksBanner({
    super.key,
    required this.text,
    this.icon = Icons.tips_and_updates_outlined,
  });

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: p.surfaceSoft.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.cardBorder, width: 1.1),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: p.emphasis),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: 12,
                color: p.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Preserve the native button's focus, keyboard and accessibility actions.
class PlayChoice extends StatelessWidget {
  const PlayChoice({super.key, required this.onPressed, required this.child});

  final VoidCallback? onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final button = TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: EdgeInsets.zero,
        overlayColor: Colors.transparent,
        splashFactory: NoSplash.splashFactory,
        animationDuration: Duration.zero,
        enableFeedback: false,
      ),
      child: child,
    );
    return CozyPressScale(
      enabled: onPressed != null,
      child: RepaintBoundary(child: button),
    );
  }
}
