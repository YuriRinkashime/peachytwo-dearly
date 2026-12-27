import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../domain/dashboard_models.dart';

class SharedListSection extends StatefulWidget {
  const SharedListSection({
    super.key,
    required this.items,
    required this.onAddItem,
    required this.onToggleItem,
    required this.onDeleteItem,
    required this.onClearCompleted,
  });

  final List<SharedListItem> items;
  final Future<void> Function(String title, SharedListCategory category)
  onAddItem;
  final Future<void> Function(SharedListItem item) onToggleItem;
  final Future<void> Function(String id) onDeleteItem;
  final Future<void> Function() onClearCompleted;

  @override
  State<SharedListSection> createState() => _SharedListSectionState();
}

class _SharedListSectionState extends State<SharedListSection> {
  final _inputController = TextEditingController();
  SharedListCategory? _selectedFilter;
  bool _submitting = false;

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  SharedListCategory get _activeAddCategory =>
      _selectedFilter ?? SharedListCategory.errands;

  Future<void> _submitNewItem() async {
    final title = _inputController.text.trim();
    if (title.isEmpty || _submitting) return;
    setState(() => _submitting = true);
    try {
      await widget.onAddItem(title, _activeAddCategory);
      if (mounted) {
        _inputController.clear();
        setState(() => _submitting = false);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Couldn’t add item right now. Try again!'),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    final filteredItems = _selectedFilter == null
        ? widget.items
        : widget.items.where((i) => i.category == _selectedFilter).toList();
    final doneCount = widget.items.where((i) => i.isDone).length;
    final openCount = widget.items.length - doneCount;

    return PastelCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Shared Quick-List', style: text.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      openCount == 0
                          ? 'All caught up together ✨'
                          : '$openCount open · $doneCount done',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              if (doneCount > 0)
                TextButton(
                  onPressed: widget.onClearCompleted,
                  child: const Text('Clear done'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: _selectedFilter == null,
                  onSelected: (_) {
                    context.selectionFeedback();
                    setState(() => _selectedFilter = null);
                  },
                  selectedColor: palette.surfaceSoft,
                  side: BorderSide(
                    color: _selectedFilter == null
                        ? palette.primary
                        : palette.cardBorder,
                  ),
                  shape: const StadiumBorder(),
                ),
                const SizedBox(width: 8),
                for (final category in SharedListCategory.values) ...[
                  ChoiceChip(
                    label: Text('${category.emoji} ${category.label}'),
                    selected: _selectedFilter == category,
                    onSelected: (_) {
                      context.selectionFeedback();
                      setState(() => _selectedFilter = category);
                    },
                    selectedColor: palette.surfaceSoft,
                    side: BorderSide(
                      color: _selectedFilter == category
                          ? palette.primary
                          : palette.cardBorder,
                    ),
                    shape: const StadiumBorder(),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _inputController,
                  maxLength: SharedListItem.maxTitleLength,
                  textInputAction: TextInputAction.done,
                  textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => _submitNewItem(),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText:
                        'Add to ${_activeAddCategory.label.toLowerCase()}…',
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 48,
                height: 48,
                child: FilledButton(
                  onPressed: _submitting ? null : _submitNewItem,
                  style: FilledButton.styleFrom(
                    padding: EdgeInsets.zero,
                    shape: const CircleBorder(),
                  ),
                  child: _submitting
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: palette.onPrimary,
                          ),
                        )
                      : const Icon(Icons.add_rounded, size: 22),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (filteredItems.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                _selectedFilter == null
                    ? 'No items yet — add errands, groceries, or date ideas!'
                    : 'No ${_selectedFilter!.label.toLowerCase()} yet.',
                textAlign: TextAlign.center,
                style: text.bodySmall,
              ),
            )
          else
            Column(
              children: [
                for (final item in filteredItems)
                  Padding(
                    key: ValueKey(item.id),
                    padding: const EdgeInsets.only(bottom: 6),
                    child: _QuickListRow(
                      item: item,
                      onToggle: () {
                        context.selectionFeedback();
                        widget.onToggleItem(item);
                      },
                      onDelete: () {
                        context.impactFeedback();
                        return widget.onDeleteItem(item.id);
                      },
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _QuickListRow extends StatelessWidget {
  const _QuickListRow({
    required this.item,
    required this.onToggle,
    required this.onDelete,
  });

  final SharedListItem item;
  final VoidCallback onToggle;
  final Future<void> Function() onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    final reduceMotion = context.reduceMotion;
    final duration = reduceMotion ? Duration.zero : 280.ms;
    final check = Icon(Icons.check_rounded, size: 18, color: palette.onPrimary);
    final radius = BorderRadius.circular(16);
    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      movementDuration: duration,
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: palette.surfaceSoft,
          borderRadius: radius,
        ),
        child: Icon(Icons.delete_outline_rounded, color: palette.emphasis),
      ),
      confirmDismiss: (_) async {
        // The provider removes optimistically and can restore the row on failure.
        await onDelete();
        return false;
      },
      child: Material(
        color: item.isDone
            ? palette.surfaceSoft.withValues(alpha: 0.3)
            : palette.surfaceSoft.withValues(alpha: 0.6),
        borderRadius: radius,
        child: InkWell(
          onTap: onToggle,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(
              start: 12,
              top: 4,
              bottom: 4,
            ),
            child: Row(
              children: [
                Semantics(
                  checked: item.isDone,
                  child: RepaintBoundary(
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: item.isDone
                            ? palette.primary
                            : palette.cardSurface,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: item.isDone
                              ? palette.primary
                              : palette.primaryDeep,
                          width: 1.5,
                        ),
                      ),
                      child: reduceMotion
                          ? (item.isDone ? check : null)
                          : check
                                .animate(target: item.isDone ? 1 : 0)
                                .fadeIn(duration: 180.ms)
                                .scaleXY(
                                  begin: .4,
                                  end: 1,
                                  duration: duration,
                                  curve: context.motionCurve,
                                ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(item.category.emoji, style: const TextStyle(fontSize: 15)),
                const SizedBox(width: 8),
                Expanded(
                  child: RepaintBoundary(
                    child: Stack(
                      children: [
                        Text(
                          item.title,
                          style: text.bodyMedium?.copyWith(
                            color: item.isDone
                                ? palette.textSecondary
                                : palette.textPrimary,
                            decoration: TextDecoration.none,
                          ),
                        ),
                        // Paint the strike once, then fade its layer without rebuilding the text.
                        Positioned.fill(
                          child: IgnorePointer(
                            child: ExcludeSemantics(
                              child: AnimatedOpacity(
                                key: ValueKey((item.id, reduceMotion)),
                                opacity: item.isDone ? 1 : 0,
                                duration: duration,
                                curve: Curves.easeOutCubic,
                                child: RepaintBoundary(
                                  child: RichText(
                                    textScaler: MediaQuery.textScalerOf(
                                      context,
                                    ),
                                    text: TextSpan(
                                      text: item.title,
                                      style: text.bodyMedium?.copyWith(
                                        color: Colors.transparent,
                                        decoration: TextDecoration.lineThrough,
                                        decorationColor: palette.emphasis,
                                        decorationThickness: 1.6,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  onPressed: onDelete,
                  tooltip: 'Delete item',
                  icon: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: palette.textSecondary,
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
