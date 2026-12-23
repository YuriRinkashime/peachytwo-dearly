import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../domain/decide_models.dart';

class AddIdeaSheet extends StatefulWidget {
  const AddIdeaSheet({
    super.key,
    this.initialCategory,
    required this.onSubmit,
  });

  final DecideCategory? initialCategory;
  final Future<void> Function({
    required DecideCategory category,
    required String title,
    String? subtitle,
    required String emoji,
    String? vibeTag,
  })
  onSubmit;

  static Future<bool?> show(
    BuildContext context, {
    DecideCategory? initialCategory,
    required Future<void> Function({
      required DecideCategory category,
      required String title,
      String? subtitle,
      required String emoji,
      String? vibeTag,
    })
    onSubmit,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => AddIdeaSheet(
        initialCategory: initialCategory,
        onSubmit: onSubmit,
      ),
    );
  }

  @override
  State<AddIdeaSheet> createState() => _AddIdeaSheetState();
}

class _AddIdeaSheetState extends State<AddIdeaSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _subtitleController = TextEditingController();

  late DecideCategory _category;
  late String _emoji;
  String? _vibeTag;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory ?? DecideCategory.food;
    _emoji = DecidePresets.emojisFor(_category).first;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _subtitleController.dispose();
    super.dispose();
  }

  void _selectCategory(DecideCategory next) {
    if (_category == next) return;
    HapticFeedback.selectionClick();
    setState(() {
      _category = next;
      _emoji = DecidePresets.emojisFor(next).first;
    });
  }

  Future<void> _handleSubmit() async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _submitting = true);
    try {
      await widget.onSubmit(
        category: _category,
        title: _titleController.text.trim(),
        subtitle: _subtitleController.text.trim(),
        emoji: _emoji,
        vibeTag: _vibeTag,
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Couldn’t save your idea right now. Try again!'),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final emojis = DecidePresets.emojisFor(_category);

    return Padding(
      padding: EdgeInsets.fromLTRB(24, 4, 24, 24 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Add a Cozy Idea', style: text.headlineSmall),
              const SizedBox(height: 4),
              Text(
                'Drop it into your shared deck so you both can swipe on it.',
                style: text.bodySmall,
              ),
              const SizedBox(height: 18),
              Text('Category', style: text.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final cat in DecideCategory.values)
                    ChoiceChip(
                      label: Text('${cat.emoji} ${cat.filterLabel}'),
                      selected: _category == cat,
                      onSelected: (_) => _selectCategory(cat),
                      selectedColor: palette.surfaceSoft,
                      side: BorderSide(
                        color: _category == cat
                            ? palette.primary
                            : palette.cardBorder,
                      ),
                      shape: const StadiumBorder(),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Pick an icon', style: text.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final icon in emojis)
                    Semantics(
                      button: true,
                      selected: _emoji == icon,
                      label: 'Emoji $icon',
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _emoji = icon);
                        },
                        child: Container(
                          width: 48,
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _emoji == icon
                                ? palette.surfaceSoft
                                : palette.cardSurface,
                            border: Border.all(
                              color: _emoji == icon
                                  ? palette.primary
                                  : palette.cardBorder,
                              width: _emoji == icon ? 2 : 1.2,
                            ),
                          ),
                          child: Text(
                            icon,
                            style: const TextStyle(fontSize: 22),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _titleController,
                maxLength: DecideCard.maxTitleLength,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Idea title',
                  hintText: switch (_category) {
                    DecideCategory.food => 'e.g. Korean BBQ & Bingsoo',
                    DecideCategory.movie => 'e.g. Spirited Away rewatch',
                    DecideCategory.date => 'e.g. Botanical garden picnic',
                  },
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Give your idea a short title';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _subtitleController,
                maxLength: DecideCard.maxSubtitleLength,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Note or place (optional)',
                  hintText: 'Neighborhood, craving details, or why it’s fun…',
                ),
              ),
              const SizedBox(height: 10),
              Text('Vibe tag (optional)', style: text.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final tag in DecidePresets.vibeTags)
                    ChoiceChip(
                      label: Text(tag),
                      selected: _vibeTag == tag,
                      onSelected: (selected) {
                        HapticFeedback.selectionClick();
                        setState(() => _vibeTag = selected ? tag : null);
                      },
                      selectedColor: palette.surfaceSoft,
                      side: BorderSide(
                        color: _vibeTag == tag
                            ? palette.primary
                            : palette.cardBorder,
                      ),
                      shape: const StadiumBorder(),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: _submitting ? null : _handleSubmit,
                icon: _submitting
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: palette.onPrimary,
                        ),
                      )
                    : const Icon(Icons.auto_awesome_rounded, size: 20),
                label: Text(_submitting ? 'Adding…' : 'Add to Deck'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
