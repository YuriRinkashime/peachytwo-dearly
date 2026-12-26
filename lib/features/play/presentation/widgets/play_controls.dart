import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/preferences/device_preferences_provider.dart';
import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/dearly_icons.dart';
import '../../../../core/widgets/cozy_motion.dart';
import '../../domain/play_models.dart';

/// Keep the contents still while the whole layer moves. An existing result
/// mounted from history is already at its final scale.
class PlayReveal extends StatelessWidget {
  const PlayReveal({super.key, required this.child});

  final Widget child;

  static Widget _transition(Widget child, Animation<double> animation) {
    return RepaintBoundary(
      child: FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: animation.drive(Tween(begin: .92, end: 1.0)),
          alignment: Alignment.topCenter,
          child: RepaintBoundary(child: child),
        ),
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
        border: Border.all(color: p.cardBorder),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            switch (icon) {
              Icons.nightlight_round => const DearlyIcon(
                DearlyGlyph.moon,
                size: 18,
              ),
              Icons.rocket_launch_rounded => const DearlyIcon(
                DearlyGlyph.goals,
                size: 18,
              ),
              Icons.bolt_rounded => const DearlyIcon(
                DearlyGlyph.decide,
                size: 18,
              ),
              Icons.favorite_rounded => const DearlyIcon(
                DearlyGlyph.heart,
                size: 18,
              ),
              Icons.edit_note_rounded ||
              Icons.edit_rounded => const DearlyIcon(DearlyGlyph.pen, size: 18),
              Icons.auto_awesome_rounded || Icons.celebration_rounded =>
                const DearlyIcon(DearlyGlyph.star, size: 18),
              _ => DearlyIconBadge(size: 23, child: Icon(icon, size: 16)),
            },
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

/// Concise dismissible "How it works" tip banner for each Play mini-game.
class PlayHowItWorksBanner extends StatefulWidget {
  const PlayHowItWorksBanner({
    super.key,
    required this.text,
    this.tipId,
    this.glyph = DearlyGlyph.play,
  });

  final String text;
  final String? tipId;
  final DearlyGlyph glyph;

  @override
  State<PlayHowItWorksBanner> createState() => _PlayHowItWorksBannerState();
}

class _PlayHowItWorksBannerState extends State<PlayHowItWorksBanner> {
  bool _localDismissed = false;

  @override
  Widget build(BuildContext context) {
    final effectiveId = widget.tipId ?? 'play_tip_${widget.text.hashCode}';
    // Check if inside a ProviderScope so standalone widget tests also render cleanly.
    final hasScope =
        context.findAncestorWidgetOfExactType<UncontrolledProviderScope>() !=
        null;
    if (hasScope) {
      return Consumer(
        builder: (context, ref, _) {
          final dismissed = ref.watch(
            devicePreferencesProvider.select(
              (p) => p.isTipDismissed(effectiveId),
            ),
          );
          if (dismissed) return const SizedBox.shrink();
          return _buildBanner(
            context,
            onDismiss: () {
              ref.read(devicePreferencesProvider.notifier)
                ..hapticSelection()
                ..dismissTip(effectiveId);
            },
          );
        },
      );
    }

    if (_localDismissed) return const SizedBox.shrink();
    return _buildBanner(
      context,
      onDismiss: () => setState(() => _localDismissed = true),
    );
  }

  Widget _buildBanner(BuildContext context, {required VoidCallback onDismiss}) {
    final p = context.dearlyPalette;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(
        color: p.surfaceSoft.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.cardBorder, width: 1.1),
      ),
      child: Row(
        children: [
          DearlyIconBadge(size: 32, child: DearlyIcon(widget.glyph, size: 21)),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              widget.text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: 13,
                color: p.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Dismiss tip',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: Icon(Icons.close_rounded, size: 18, color: p.textSecondary),
            onPressed: onDismiss,
          ),
        ],
      ),
    );
  }
}

/// Live 2-hour drop countdown chip (e.g. `"Next fresh pack in 1h 24m"`).
/// Triggers [onWindowRolledOver] automatically when a new 2-hour slot begins.
class PlayDropCountdownPill extends StatefulWidget {
  const PlayDropCountdownPill({
    super.key,
    this.prefix = 'Next fresh pack in',
    this.nowProvider,
    this.onWindowRolledOver,
  });

  final String prefix;
  final DateTime Function()? nowProvider;
  final VoidCallback? onWindowRolledOver;

  @override
  State<PlayDropCountdownPill> createState() => _PlayDropCountdownPillState();
}

class _PlayDropCountdownPillState extends State<PlayDropCountdownPill> {
  Timer? _timer;
  late DateTime _now;
  late String _slotKey;

  DateTime _currentTime() => (widget.nowProvider ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _now = _currentTime();
    _slotKey = PlayDropWindow.slotKeyFor(_now);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      final nextNow = _currentTime();
      final nextSlot = PlayDropWindow.slotKeyFor(nextNow);
      setState(() {
        _now = nextNow;
      });
      if (nextSlot != _slotKey) {
        _slotKey = nextSlot;
        widget.onWindowRolledOver?.call();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remaining = PlayDropWindow.timeUntilNextDrop(_now);
    final label =
        '${widget.prefix} ${PlayDropWindow.formatCountdown(remaining)}';
    return PlayPill(label: label, icon: Icons.schedule_rounded);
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
