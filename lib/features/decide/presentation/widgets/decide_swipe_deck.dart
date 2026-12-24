import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/cozy_motion.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../domain/decide_models.dart';

class DecideSwipeDeck extends StatefulWidget {
  const DecideSwipeDeck({
    super.key,
    required this.queue,
    required this.selectedCategory,
    required this.passedCount,
    required this.canUndo,
    required this.myUserId,
    required this.partnerName,
    this.partnerSwipedCardIds = const <String>{},
    required this.onSelectCategory,
    required this.onSwipe,
    required this.onUndo,
    required this.onAddIdea,
    required this.onResetPassed,
    required this.onArchiveCard,
    required this.onDeleteCard,
  });

  final List<DecideCard> queue;
  final DecideCategory? selectedCategory;
  final int passedCount;
  final bool canUndo;
  final String? myUserId;
  final String partnerName;
  final Set<String> partnerSwipedCardIds;
  final ValueChanged<DecideCategory?> onSelectCategory;
  final Future<void> Function(DecideCard card, bool liked) onSwipe;
  final Future<void> Function() onUndo;
  final VoidCallback onAddIdea;
  final Future<void> Function() onResetPassed;
  final Future<void> Function(DecideCard card) onArchiveCard;
  final Future<void> Function(DecideCard card) onDeleteCard;

  @override
  State<DecideSwipeDeck> createState() => _DecideSwipeDeckState();
}

class _DecideSwipeDeckState extends State<DecideSwipeDeck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  final ValueNotifier<Offset> _dragOffset = ValueNotifier<Offset>(Offset.zero);
  Animation<Offset>? _offsetAnim;
  bool _animatingOut = false;

  static const double _swipeThreshold = 96;
  static const double _flingVelocityThreshold = 680;
  static const double _maxTiltRadians = 0.22;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _animController.addListener(() {
      final anim = _offsetAnim;
      if (anim != null && mounted) {
        _dragOffset.value = anim.value;
      }
    });
  }

  @override
  void didUpdateWidget(covariant DecideSwipeDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldTopId = oldWidget.queue.isEmpty ? null : oldWidget.queue.first.id;
    final newTopId = widget.queue.isEmpty ? null : widget.queue.first.id;
    if (oldTopId != newTopId && !_animatingOut) {
      _animController.stop();
      _offsetAnim = null;
      _dragOffset.value = Offset.zero;
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    _dragOffset.dispose();
    super.dispose();
  }

  Future<void> _triggerSwipe(bool liked) async {
    if (_animatingOut || widget.queue.isEmpty) return;
    final card = widget.queue.first;
    final reduceMotion = context.reduceMotion;

    context.impactFeedback();

    if (reduceMotion) {
      _dragOffset.value = Offset.zero;
      await widget.onSwipe(card, liked);
      return;
    }

    _animatingOut = true;
    final width = MediaQuery.sizeOf(context).width;
    final current = _dragOffset.value;
    final target = Offset(
      liked ? width * 1.25 : -width * 1.25,
      current.dy + 22,
    );

    _offsetAnim = Tween<Offset>(begin: current, end: target).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );
    _animController
      ..reset()
      ..duration = const Duration(milliseconds: 210);
    await _animController.forward();

    if (!mounted) return;
    _animatingOut = false;
    _offsetAnim = null;
    _dragOffset.value = Offset.zero;
    await widget.onSwipe(card, liked);
  }

  Future<void> _snapBack() async {
    if (_animatingOut) return;
    final reduceMotion = context.reduceMotion;
    if (reduceMotion || _dragOffset.value == Offset.zero) {
      _dragOffset.value = Offset.zero;
      return;
    }
    _offsetAnim = Tween<Offset>(begin: _dragOffset.value, end: Offset.zero)
        .animate(
          CurvedAnimation(parent: _animController, curve: context.motionCurve),
        );
    _animController
      ..reset()
      ..duration = const Duration(milliseconds: 260);
    await _animController.forward();
    if (mounted && !_animatingOut) {
      _offsetAnim = null;
      _dragOffset.value = Offset.zero;
    }
  }

  void _handleDragStart(DragStartDetails details) {
    if (_animatingOut) return;
    if (_animController.isAnimating) {
      _animController.stop();
      _offsetAnim = null;
    }
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (_animatingOut) return;
    final nextDx = _dragOffset.value.dx + details.delta.dx;
    // Gentle thumb-arc droop proportional to horizontal travel.
    final arcDy = (nextDx.abs() * 0.05).clamp(0.0, 18.0);
    _dragOffset.value = Offset(nextDx, arcDy);
  }

  void _handleDragEnd(DragEndDetails details) {
    if (_animatingOut) return;
    final dx = _dragOffset.value.dx;
    final velocityX = details.velocity.pixelsPerSecond.dx;
    if (dx > _swipeThreshold ||
        (velocityX > _flingVelocityThreshold && dx > -24)) {
      _triggerSwipe(true);
    } else if (dx < -_swipeThreshold ||
        (velocityX < -_flingVelocityThreshold && dx < 24)) {
      _triggerSwipe(false);
    } else {
      _snapBack();
    }
  }

  void _handleDragCancel() {
    if (_animatingOut) return;
    _snapBack();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final reduceMotion = context.reduceMotion;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Category filter pills
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _CategoryFilterChip(
                label: '✨ All',
                selected: widget.selectedCategory == null,
                onTap: () {
                  context.selectionFeedback();
                  widget.onSelectCategory(null);
                },
              ),
              const SizedBox(width: 8),
              for (final cat in DecideCategory.values) ...[
                _CategoryFilterChip(
                  label: '${cat.emoji} ${cat.filterLabel}',
                  selected: widget.selectedCategory == cat,
                  onTap: () {
                    context.selectionFeedback();
                    widget.onSelectCategory(cat);
                  },
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (widget.queue.isEmpty)
          _EmptyDeckCard(
            category: widget.selectedCategory,
            passedCount: widget.passedCount,
            onResetPassed: widget.onResetPassed,
            onAddIdea: widget.onAddIdea,
            onShowAll: () => widget.onSelectCategory(null),
          )
        else ...[
          // 3-card tactile deck stack: top card + 2 stacked preview cards behind
          SizedBox(
            height:
                338 +
                (MediaQuery.textScalerOf(context).scale(14) - 14).clamp(0, 28) *
                    10,
            child: Stack(
              alignment: Alignment.topCenter,
              clipBehavior: Clip.none,
              children: [
                // 3rd card (depth 2)
                if (!reduceMotion && widget.queue.length > 2)
                  _StackedPreviewCard(
                    key: ValueKey('stack-2-${widget.queue[2].id}'),
                    dragOffset: _dragOffset,
                    swipeThreshold: _swipeThreshold,
                    restScale: 0.88,
                    targetScale: 0.94,
                    restOffsetY: 26,
                    targetOffsetY: 14,
                    restOpacity: 0.52,
                    targetOpacity: 0.82,
                    child: RepaintBoundary(
                      child: _SwipeIdeaCard(
                        key: ValueKey(widget.queue[2].id),
                        card: widget.queue[2],
                        myUserId: widget.myUserId,
                        partnerName: widget.partnerName,
                        partnerAlreadySwiped: widget.partnerSwipedCardIds
                            .contains(widget.queue[2].id),
                        onArchive: null,
                        onDelete: null,
                      ),
                    ),
                  ),
                // 2nd card (depth 1)
                if (!reduceMotion && widget.queue.length > 1)
                  _StackedPreviewCard(
                    key: ValueKey('stack-1-${widget.queue[1].id}'),
                    dragOffset: _dragOffset,
                    swipeThreshold: _swipeThreshold,
                    restScale: 0.94,
                    targetScale: 1.0,
                    restOffsetY: 14,
                    targetOffsetY: 0,
                    restOpacity: 0.82,
                    targetOpacity: 1.0,
                    child: RepaintBoundary(
                      child: _SwipeIdeaCard(
                        key: ValueKey(widget.queue[1].id),
                        card: widget.queue[1],
                        myUserId: widget.myUserId,
                        partnerName: widget.partnerName,
                        partnerAlreadySwiped: widget.partnerSwipedCardIds
                            .contains(widget.queue[1].id),
                        onArchive: null,
                        onDelete: null,
                      ),
                    ),
                  ),
                // Top interactive card (depth 0)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  bottom: 26,
                  child: GestureDetector(
                    // Own the entire card, including transparent corners.
                    behavior: HitTestBehavior.opaque,
                    onHorizontalDragStart: _handleDragStart,
                    onHorizontalDragUpdate: _handleDragUpdate,
                    onHorizontalDragEnd: _handleDragEnd,
                    onHorizontalDragCancel: _handleDragCancel,
                    child: ValueListenableBuilder<Offset>(
                      valueListenable: _dragOffset,
                      child: RepaintBoundary(
                        child: _SwipeIdeaCard(
                          key: ValueKey(widget.queue.first.id),
                          card: widget.queue.first,
                          myUserId: widget.myUserId,
                          partnerName: widget.partnerName,
                          partnerAlreadySwiped: widget.partnerSwipedCardIds
                              .contains(widget.queue.first.id),
                          onArchive: () =>
                              widget.onArchiveCard(widget.queue.first),
                          onDelete: () =>
                              widget.onDeleteCard(widget.queue.first),
                        ),
                      ),
                      builder: (context, offset, cardChild) {
                        final topCard = widget.queue.first;
                        final angle = reduceMotion
                            ? 0.0
                            : (offset.dx / 1100).clamp(
                                -_maxTiltRadians,
                                _maxTiltRadians,
                              );
                        final positiveProgress = ((offset.dx - 10) / 86).clamp(
                          0.0,
                          1.0,
                        );
                        final negativeProgress = ((-offset.dx - 10) / 86).clamp(
                          0.0,
                          1.0,
                        );
                        final positiveLabel =
                            topCard.category == DecideCategory.food
                            ? 'YUM!'
                            : 'YES!';

                        return Transform.translate(
                          offset: reduceMotion ? Offset.zero : offset,
                          child: Transform.rotate(
                            angle: angle,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                cardChild!,
                                // Crisp pastel YUM / YES tilt stamp (GPU-only)
                                if (positiveProgress > 0.02)
                                  Positioned(
                                    top: 56,
                                    left: 20,
                                    child: IgnorePointer(
                                      child: Opacity(
                                        opacity: positiveProgress,
                                        child: Transform.rotate(
                                          angle: -0.18,
                                          child: Transform.scale(
                                            scale:
                                                0.88 +
                                                (0.12 * positiveProgress),
                                            child: _SwipeStamp(
                                              label: positiveLabel,
                                              icon: Icons.favorite_rounded,
                                              color: palette.primaryDeep,
                                              background: palette.surfaceSoft,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                // Crisp pastel NOPE tilt stamp (GPU-only)
                                if (negativeProgress > 0.02)
                                  Positioned(
                                    top: 56,
                                    right: 20,
                                    child: IgnorePointer(
                                      child: Opacity(
                                        opacity: negativeProgress,
                                        child: Transform.rotate(
                                          angle: 0.18,
                                          child: Transform.scale(
                                            scale:
                                                0.88 +
                                                (0.12 * negativeProgress),
                                            child: _SwipeStamp(
                                              label: 'NOPE',
                                              icon: Icons.close_rounded,
                                              color: palette.textSecondary,
                                              background: palette.cardSurface,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${widget.queue.length} ${widget.queue.length == 1 ? 'idea' : 'ideas'} left to swipe',
            textAlign: TextAlign.center,
            style: text.bodySmall,
          ),
        ],
        const SizedBox(height: 12),
        // Explicit one-handed round buttons: Undo / Pass / Like / Add Idea
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _DeckActionButton(
              icon: Icons.undo_rounded,
              label: 'Undo',
              tooltip: 'Undo last swipe',
              size: 48,
              backgroundColor: palette.cardSurface,
              foregroundColor: widget.canUndo
                  ? palette.emphasis
                  : palette.textSecondary.withValues(alpha: 0.45),
              borderColor: palette.cardBorder,
              onPressed: widget.canUndo
                  ? () {
                      context.selectionFeedback();
                      widget.onUndo();
                    }
                  : null,
            ),
            _DeckActionButton(
              icon: Icons.close_rounded,
              label: 'Pass',
              tooltip: 'Pass',
              size: 62,
              iconSize: 28,
              backgroundColor: palette.cardSurface,
              foregroundColor: palette.textSecondary,
              borderColor: palette.cardBorder,
              onPressed: widget.queue.isEmpty
                  ? null
                  : () => _triggerSwipe(false),
            ),
            _DeckActionButton(
              icon: Icons.favorite_rounded,
              label: 'Like',
              tooltip: 'Like',
              size: 62,
              iconSize: 28,
              backgroundColor: palette.primary,
              foregroundColor: palette.onPrimary,
              borderColor: palette.primary,
              onPressed: widget.queue.isEmpty
                  ? null
                  : () => _triggerSwipe(true),
            ),
            _DeckActionButton(
              icon: Icons.add_rounded,
              label: 'Add Idea',
              tooltip: 'Add Idea',
              size: 48,
              backgroundColor: palette.surfaceSoft,
              foregroundColor: palette.emphasis,
              borderColor: palette.cardBorder,
              onPressed: () {
                context.selectionFeedback();
                widget.onAddIdea();
              },
            ),
          ],
        ),
      ],
    );
  }
}

class _StackedPreviewCard extends StatelessWidget {
  const _StackedPreviewCard({
    super.key,
    required this.dragOffset,
    required this.swipeThreshold,
    required this.restScale,
    required this.targetScale,
    required this.restOffsetY,
    required this.targetOffsetY,
    required this.restOpacity,
    required this.targetOpacity,
    required this.child,
  });

  final ValueNotifier<Offset> dragOffset;
  final double swipeThreshold;
  final double restScale;
  final double targetScale;
  final double restOffsetY;
  final double targetOffsetY;
  final double restOpacity;
  final double targetOpacity;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      bottom: 26,
      child: IgnorePointer(
        child: ValueListenableBuilder<Offset>(
          valueListenable: dragOffset,
          child: child,
          builder: (context, offset, staticChild) {
            final t = (offset.dx.abs() / swipeThreshold).clamp(0.0, 1.0);
            final scale = lerpDouble(restScale, targetScale, t)!;
            final dy = lerpDouble(restOffsetY, targetOffsetY, t)!;
            final opacity = lerpDouble(restOpacity, targetOpacity, t)!;

            return Transform.translate(
              offset: Offset(0, dy),
              child: Transform.scale(
                scale: scale,
                child: Opacity(opacity: opacity, child: staticChild),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CategoryFilterChip extends StatelessWidget {
  const _CategoryFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: palette.surfaceSoft,
      side: BorderSide(color: selected ? palette.primary : palette.cardBorder),
      shape: const StadiumBorder(),
    );
  }
}

class _SwipeIdeaCard extends StatelessWidget {
  const _SwipeIdeaCard({
    super.key,
    required this.card,
    required this.myUserId,
    required this.partnerName,
    this.partnerAlreadySwiped = false,
    required this.onArchive,
    required this.onDelete,
  });

  final DecideCard card;
  final String? myUserId;
  final String partnerName;
  final bool partnerAlreadySwiped;
  final VoidCallback? onArchive;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    final attribution = card.isPreset
        ? 'Starter pack'
        : (card.createdBy != null && card.createdBy == myUserId
              ? 'Added by you'
              : 'Added by $partnerName');
    final hintLabel = card.category == DecideCategory.food
        ? '← Nope · Yum →'
        : '← Nope · Yes →';

    return PastelCard(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: _MiniTagPill(
                        label:
                            '${card.category.emoji} ${card.category.filterLabel}',
                        background: palette.surfaceSoft,
                        foreground: palette.emphasis,
                      ),
                    ),
                    if (card.hasVibeTag) ...[
                      const SizedBox(width: 6),
                      Flexible(
                        child: _MiniTagPill(
                          label: card.vibeTag!,
                          background: palette.accentGlow.withValues(
                            alpha: 0.45,
                          ),
                          foreground: palette.textPrimary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (onArchive != null || onDelete != null)
                PopupMenuButton<String>(
                  tooltip: 'Card options',
                  icon: Icon(
                    Icons.more_horiz_rounded,
                    color: palette.textSecondary,
                  ),
                  onSelected: (value) {
                    if (value == 'archive') onArchive?.call();
                    if (value == 'delete') onDelete?.call();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'archive',
                      child: Text('Hide / archive idea'),
                    ),
                    PopupMenuItem(value: 'delete', child: Text('Delete idea')),
                  ],
                ),
            ],
          ),
          if (partnerAlreadySwiped)
            CozyEntrance(
              child: Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: ShapeDecoration(
                    color: Color.alphaBlend(
                      palette.selectionGlow,
                      palette.cardSurface,
                    ),
                    shape: StadiumBorder(
                      side: BorderSide(color: palette.cardBorder),
                    ),
                  ),
                  child: Text(
                    '$partnerName already swiped 👀',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.labelMedium?.copyWith(
                      color: palette.emphasis,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Container(
                  width: 88,
                  height: 88,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: palette.surfaceSoft,
                    border: Border.all(color: palette.cardBorder, width: 1.4),
                  ),
                  child: Text(card.emoji, style: const TextStyle(fontSize: 42)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            card.title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.headlineSmall,
          ),
          if (card.hasSubtitle) ...[
            const SizedBox(height: 8),
            Text(
              card.subtitle!,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.bodyMedium,
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  attribution,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  hintLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: text.bodySmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SwipeStamp extends StatelessWidget {
  const _SwipeStamp({
    required this.label,
    required this.icon,
    required this.color,
    required this.background,
  });

  final String label;
  final IconData icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color, width: 2.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniTagPill extends StatelessWidget {
  const _MiniTagPill({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: foreground, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _DeckActionButton extends StatelessWidget {
  const _DeckActionButton({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.size,
    this.iconSize = 22,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.borderColor,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final double size;
  final double iconSize;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color borderColor;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Tooltip(
          message: tooltip,
          child: Opacity(
            opacity: disabled ? 0.5 : 1,
            child: Material(
              color: backgroundColor,
              shape: CircleBorder(
                side: BorderSide(color: borderColor, width: 1.4),
              ),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onPressed,
                child: SizedBox(
                  width: size,
                  height: size,
                  child: Icon(icon, size: iconSize, color: foregroundColor),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _EmptyDeckCard extends StatelessWidget {
  const _EmptyDeckCard({
    required this.category,
    required this.passedCount,
    required this.onResetPassed,
    required this.onAddIdea,
    required this.onShowAll,
  });

  final DecideCategory? category;
  final int passedCount;
  final Future<void> Function() onResetPassed;
  final VoidCallback onAddIdea;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final scopeLabel = category == null
        ? 'every idea'
        : 'all ${category!.filterLabel.toLowerCase()} ideas';

    return PastelCard(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: palette.surfaceSoft,
            ),
            child: Text(
              category?.emoji ?? '✨',
              style: const TextStyle(fontSize: 32),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'You’ve swiped $scopeLabel!',
            textAlign: TextAlign.center,
            style: text.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            passedCount > 0
                ? 'Want a second look at the $passedCount you passed, or add something fresh?'
                : 'Add a new craving, movie, or date idea for your partner to swipe on.',
            textAlign: TextAlign.center,
            style: text.bodyMedium,
          ),
          const SizedBox(height: 20),
          if (passedCount > 0) ...[
            FilledButton.icon(
              onPressed: onResetPassed,
              icon: const Icon(Icons.refresh_rounded, size: 20),
              label: Text(
                'Reset $passedCount Passed ${passedCount == 1 ? 'Idea' : 'Ideas'}',
              ),
            ),
            const SizedBox(height: 10),
          ],
          OutlinedButton.icon(
            onPressed: onAddIdea,
            icon: const Icon(Icons.add_rounded, size: 20),
            label: const Text('Add New Idea'),
          ),
          if (category != null) ...[
            const SizedBox(height: 6),
            TextButton(
              onPressed: onShowAll,
              child: const Text('Show All Categories'),
            ),
          ],
        ],
      ),
    );
  }
}
