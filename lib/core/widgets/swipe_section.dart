import 'package:material_ui/material_ui.dart';

import '../theme/dearly_theme.dart';
import 'pastel_selector.dart';

/// For sections whose content has a variable height or owns a sliver list.
/// Descendant horizontal recognizers (especially the Decide deck) get first
/// refusal in Flutter's gesture arena. Vertical scrolling remains independent.
class SwipeSection extends StatefulWidget {
  const SwipeSection({
    super.key,
    required this.index,
    required this.length,
    required this.onChanged,
    required this.child,
  });
  final int index;
  final int length;
  final ValueChanged<int> onChanged;
  final Widget child;

  @override
  State<SwipeSection> createState() => _SwipeSectionState();
}

class _SwipeSectionState extends State<SwipeSection>
    with SingleTickerProviderStateMixin {
  late final _shift = AnimationController.unbounded(vsync: this, value: 0);
  double _distance = 0;

  @override
  void dispose() {
    _shift.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion && (_shift.isAnimating || _shift.value != 0)) {
      _shift.value = 0;
    }
  }

  void _settle() {
    if (_shift.value == 0) return;
    if (context.reduceMotion) {
      _shift.value = 0;
    } else {
      _shift.animateTo(
        0,
        duration: context.switchDuration,
        curve: const DearlySpring(),
      );
    }
  }

  @override
  void didUpdateWidget(SwipeSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index != oldWidget.index && !context.reduceMotion) {
      _shift.value = (widget.index - oldWidget.index).sign * .16;
      _settle();
    }
  }

  void _end(DragEndDetails details) {
    final speed = details.primaryVelocity ?? 0;
    final direction = speed.abs() > 320
        ? speed
        : _distance.abs() > 54
        ? _distance
        : 0;
    final next = widget.index - direction.sign.toInt();
    if (next != widget.index && next >= 0 && next < widget.length) {
      context.selectionFeedback();
      widget.onChanged(next);
    }
    _settle();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = context.reduceMotion;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: (_) => _distance = 0,
      onHorizontalDragUpdate: (event) {
        _distance += event.delta.dx;
        if (!reduced) {
          _shift.value = (_distance / context.size!.width * .4).clamp(
            -.17,
            .17,
          );
        }
      },
      onHorizontalDragEnd: _end,
      onHorizontalDragCancel: _settle,
      child: ClipRect(
        child: RepaintBoundary(
          child: SlideTransition(
            position: _shift.drive(
              Tween(
                begin: Offset.zero,
                end: reduced ? Offset.zero : const Offset(1, 0),
              ),
            ),
            child: RepaintBoundary(child: widget.child),
          ),
        ),
      ),
    );
  }
}

/// Give every label a full-size touch target and center the active pill
/// without scrolling the surrounding vertical list or the shell PageView.
class ScrollingSegments extends StatefulWidget {
  const ScrollingSegments({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    this.dots,
  });
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final List<bool>? dots;

  @override
  State<ScrollingSegments> createState() => _ScrollingSegmentsState();
}

class _ScrollingSegmentsState extends State<ScrollingSegments> {
  final _scroll = ScrollController();
  double _extent = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _center({required bool animate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final p = _scroll.position;
      final target =
          (5 + _extent * (widget.index + .5) - p.viewportDimension / 2).clamp(
            0.0,
            p.maxScrollExtent,
          );
      if (animate && !context.reduceMotion) {
        _scroll.animateTo(
          target,
          duration: context.switchDuration,
          curve: Curves.easeOutCubic,
        );
      } else {
        _scroll.jumpTo(target);
      }
    });
  }

  @override
  void didUpdateWidget(ScrollingSegments oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index != oldWidget.index) _center(animate: true);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final count = widget.labels.length;
      final extent = (MediaQuery.textScalerOf(context).scale(14) * 7.4).clamp(
        (constraints.maxWidth - 10) / count,
        double.infinity,
      );
      if (_extent != extent) {
        _extent = extent;
        _center(animate: false);
      }
      return ClipRRect(
        borderRadius: BorderRadius.circular(29),
        child: RepaintBoundary(
          child: SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: extent * count + 10,
              child: PastelSelector(
                labels: widget.labels,
                selectedIndex: widget.index,
                onChanged: widget.onChanged,
                dots: widget.dots,
              ),
            ),
          ),
        ),
      );
    },
  );
}
