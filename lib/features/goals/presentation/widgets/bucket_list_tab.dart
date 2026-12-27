import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/storage/dearly_media_service.dart';
import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/cozy_motion.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../../../core/widgets/photo_preview.dart';
import '../../../home/domain/dashboard_models.dart' show formatShortDate;
import '../../domain/goals_models.dart';
import '../goals_providers.dart';

class BucketListTab extends ConsumerStatefulWidget {
  const BucketListTab({super.key});

  @override
  ConsumerState<BucketListTab> createState() => _BucketListTabState();
}

class _BucketListTabState extends ConsumerState<BucketListTab> {
  BucketCategory? _selectedCategory;

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openEditor({BucketItem? existing}) async {
    final result =
        await showModalBottomSheet<
          ({String title, BucketCategory category, String notes})
        >(
          context: context,
          useRootNavigator: true,
          isScrollControlled: true,
          showDragHandle: true,
          sheetAnimationStyle: context.sheetMotion,
          builder: (_) => _BucketItemEditorSheet(existing: existing),
        );
    if (result == null || !mounted) return;
    try {
      if (existing == null) {
        await ref
            .read(bucketItemsProvider.notifier)
            .addItem(
              title: result.title,
              category: result.category,
              notes: result.notes,
            );
        _showSnack('Added dream to your Bucket List ✨');
      } else {
        await ref
            .read(bucketItemsProvider.notifier)
            .editItem(
              item: existing,
              title: result.title,
              category: result.category,
              notes: result.notes,
            );
        _showSnack('Dream updated 💕');
      }
    } catch (_) {
      _showSnack('Couldn’t save that dream right now. Try again.');
    }
  }

  Future<void> _handleCheckTap(BucketItem item) async {
    if (item.isCompleted) {
      context.selectionFeedback();
      try {
        await ref
            .read(bucketItemsProvider.notifier)
            .setCompletion(item: item, completed: false);
      } catch (_) {
        _showSnack('Couldn’t update dream right now.');
      }
      return;
    }

    final result = await showModalBottomSheet<({bool confirm, XFile? photo})>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      sheetAnimationStyle: context.sheetMotion,
      builder: (_) => _CompleteBucketSheet(
        item: item,
        media: ref.read(dearlyMediaServiceProvider),
      ),
    );
    if (result == null || !result.confirm || !mounted) return;
    context.impactFeedback(strong: true);
    try {
      await ref
          .read(bucketItemsProvider.notifier)
          .setCompletion(
            item: item,
            completed: true,
            proofPhotoFile: result.photo,
          );
      _showSnack('Dream checked off! 🎉');
    } catch (e) {
      _showSnack(
        e is StateError ? e.message : 'Couldn’t complete dream right now.',
      );
    }
  }

  Future<void> _attachProofPhoto(BucketItem item) async {
    final media = ref.read(dearlyMediaServiceProvider);
    if (media == null) {
      _showSnack('Photo uploads need a live cloud connection.');
      return;
    }
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      sheetAnimationStyle: context.sheetMotion,
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Add Proof Photo 📸',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => Navigator.of(ctx).pop(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_rounded),
                label: const Text('Choose from Gallery'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(ctx).pop(ImageSource.camera),
                icon: const Icon(Icons.photo_camera_rounded),
                label: const Text('Take a Photo'),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;
    try {
      final file = await media.pickCompressedImage(source: source);
      if (file == null || !mounted) return;
      await ref
          .read(bucketItemsProvider.notifier)
          .attachProofPhoto(item: item, proofPhotoFile: file);
      _showSnack('Completion photo saved 📸');
    } catch (e) {
      _showSnack(
        e is StateError ? e.message : 'Couldn’t upload proof photo right now.',
      );
    }
  }

  Future<void> _confirmDelete(BucketItem item) async {
    final confirm = await showDearlyDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove this dream?'),
        content: Text('“${item.title}” will be removed from your Bucket List.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      await ref.read(bucketItemsProvider.notifier).deleteItem(item);
      _showSnack('Dream removed.');
    } catch (_) {
      _showSnack('Couldn’t remove that dream right now.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final itemsAsync = ref.watch(bucketItemsProvider);
    final items = itemsAsync.asData?.value ?? const <BucketItem>[];
    final summary = BucketListLogic.summarize(items);
    final visible = BucketListLogic.filterAndSort(
      items,
      category: _selectedCategory,
    );
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CozyEntrance(
          child: PastelCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: palette.surfaceSoft,
                        shape: BoxShape.circle,
                        border: Border.all(color: palette.cardBorder),
                      ),
                      alignment: Alignment.center,
                      child: const Text('🌟', style: TextStyle(fontSize: 22)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            summary.label,
                            style: text.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            summary.total == 0
                                ? 'Start dreaming together 💕'
                                : '${summary.percent}% completed together',
                            style: text.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: () {
                        context.impactFeedback();
                        _openEditor();
                      },
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                CozyProgressBar(
                  value: summary.fraction,
                  minHeight: 10,
                  backgroundColor: palette.surfaceSoft,
                  color: palette.primary,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _CategoryFilterPill(
                label: 'All',
                selected: _selectedCategory == null,
                onTap: () {
                  context.selectionFeedback();
                  setState(() => _selectedCategory = null);
                },
              ),
              for (final cat in BucketCategory.values) ...[
                const SizedBox(width: 8),
                _CategoryFilterPill(
                  label: '${cat.emoji} ${cat.label}',
                  selected: _selectedCategory == cat,
                  onTap: () {
                    context.selectionFeedback();
                    setState(() => _selectedCategory = cat);
                  },
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (itemsAsync.isLoading && items.isEmpty)
          PastelCard(
            child: Column(
              children: [
                CircularProgressIndicator(color: palette.primary),
                const SizedBox(height: 12),
                Text('Gathering your shared dreams…', style: text.titleMedium),
              ],
            ),
          )
        else if (itemsAsync.hasError && items.isEmpty)
          PastelCard(
            child: Column(
              children: [
                Text('Couldn’t load Bucket List', style: text.titleMedium),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => ref.invalidate(bucketItemsProvider),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Try again'),
                ),
              ],
            ),
          )
        else if (visible.isEmpty)
          PastelCard(
            child: Column(
              children: [
                Text(
                  _selectedCategory?.emoji ?? '✨',
                  style: const TextStyle(fontSize: 36),
                ),
                const SizedBox(height: 10),
                Text(
                  _selectedCategory == null
                      ? 'Your Bucket List is open'
                      : 'No ${_selectedCategory!.label.toLowerCase()} dreams yet',
                  style: text.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  'Jot down places to travel, cozy dates, movies, and milestones you want to check off together.',
                  style: text.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => _openEditor(),
                  icon: const Icon(Icons.add_rounded, size: 19),
                  label: const Text('Add First Dream'),
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < visible.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            CozyEntrance(
              key: ValueKey(visible[i].id),
              delayMs: 38 + i * 28,
              child: _BucketItemCard(
                item: visible[i],
                onToggleCheck: () => _handleCheckTap(visible[i]),
                onEdit: () => _openEditor(existing: visible[i]),
                onAttachPhoto: () => _attachProofPhoto(visible[i]),
                onDelete: () => _confirmDelete(visible[i]),
              ),
            ),
          ],
      ],
    );
  }
}

class _CategoryFilterPill extends StatelessWidget {
  const _CategoryFilterPill({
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
    return Material(
      color: selected ? palette.primary : palette.cardSurface,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? palette.primaryDeep : palette.cardBorder,
          width: 1.2,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 42),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          alignment: Alignment.center,
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: selected ? palette.onPrimary : palette.textPrimary,
              fontSize: 13.5,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _BucketItemCard extends ConsumerWidget {
  const _BucketItemCard({
    required this.item,
    required this.onToggleCheck,
    required this.onEdit,
    required this.onAttachPhoto,
    required this.onDelete,
  });

  final BucketItem item;
  final VoidCallback onToggleCheck;
  final VoidCallback onEdit;
  final VoidCallback onAttachPhoto;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final signedPhotoAsync = item.hasProofPhoto
        ? ref.watch(signedMediaUrlProvider(item.proofPhotoPath))
        : const AsyncData<String?>(null);
    final signedPhotoUrl = signedPhotoAsync.asData?.value;

    return PastelCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CozyCelebration(
                complete: item.isCompleted,
                child: CozyPressScale(
                  child: Semantics(
                    button: true,
                    checked: item.isCompleted,
                    label: item.isCompleted
                        ? 'Mark ${item.title} not done'
                        : 'Complete ${item.title}',
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onToggleCheck,
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: Center(
                          child: RepaintBoundary(
                            child: AnimatedSwitcher(
                              key: ValueKey(context.reduceMotion),
                              duration: context.switchDuration,
                              child: Container(
                                key: ValueKey(item.isCompleted),
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: item.isCompleted
                                      ? palette.primary
                                      : palette.surfaceSoft,
                                  border: Border.all(
                                    color: item.isCompleted
                                        ? palette.primaryDeep
                                        : palette.cardBorder,
                                    width: 1.5,
                                  ),
                                ),
                                child: item.isCompleted
                                    ? Icon(
                                        Icons.check_rounded,
                                        size: 17,
                                        color: palette.onPrimary,
                                      )
                                    : null,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: palette.surfaceSoft,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: palette.cardBorder),
                            ),
                            child: Text(
                              '${item.category.emoji} ${item.category.label}',
                              style: text.labelSmall?.copyWith(
                                color: palette.emphasis,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (item.isCompleted && item.completedAt != null)
                            Text(
                              'Done ${formatShortDate(item.completedAt!.toLocal())}',
                              style: text.bodySmall?.copyWith(fontSize: 11.5),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.title,
                        style: text.titleMedium?.copyWith(
                          decoration: item.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                          color: item.isCompleted
                              ? palette.textSecondary
                              : palette.textPrimary,
                        ),
                      ),
                      if (item.hasNotes) ...[
                        const SizedBox(height: 4),
                        Text(item.notes, style: text.bodySmall),
                      ],
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Dream options',
                onPressed: () => _showItemMenu(context),
                icon: Icon(
                  Icons.more_horiz_rounded,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
          if (item.hasProofPhoto && signedPhotoUrl != null) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                height: 160,
                width: double.infinity,
                child: PhotoPreview(
                  tag: 'bucket-proof-${item.id}',
                  url: signedPhotoUrl,
                  storagePath: item.proofPhotoPath,
                  radius: 18,
                ),
              ),
            ),
          ] else if (item.isCompleted) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 44),
                child: TextButton.icon(
                  onPressed: onAttachPhoto,
                  icon: const Icon(Icons.add_a_photo_outlined, size: 17),
                  label: const Text('Add proof photo'),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showItemMenu(BuildContext context) async {
    final palette = context.dearlyPalette;
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      sheetAnimationStyle: context.sheetMotion,
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                leading: Icon(Icons.edit_rounded, color: palette.emphasis),
                title: const Text('Edit dream'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  onEdit();
                },
              ),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                leading: Icon(
                  Icons.add_a_photo_rounded,
                  color: palette.emphasis,
                ),
                title: Text(
                  item.hasProofPhoto
                      ? 'Replace proof photo'
                      : 'Complete with proof photo',
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  onAttachPhoto();
                },
              ),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: Theme.of(ctx).colorScheme.error,
                ),
                title: const Text('Delete dream'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  onDelete();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BucketItemEditorSheet extends StatefulWidget {
  const _BucketItemEditorSheet({this.existing});

  final BucketItem? existing;

  @override
  State<_BucketItemEditorSheet> createState() => _BucketItemEditorSheetState();
}

class _BucketItemEditorSheetState extends State<_BucketItemEditorSheet> {
  late final TextEditingController _titleController = TextEditingController(
    text: widget.existing?.title ?? '',
  );
  late final TextEditingController _notesController = TextEditingController(
    text: widget.existing?.notes ?? '',
  );
  late BucketCategory _category =
      widget.existing?.category ?? BucketCategory.dates;

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _titleController.text.trim();
    if (!BucketListLogic.isValidTitle(title)) return;
    Navigator.of(context).pop((
      title: title,
      category: _category,
      notes: _notesController.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.existing == null ? 'Add a Shared Dream ✨' : 'Edit Dream',
                style: text.titleLarge,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _titleController,
                maxLength: BucketItem.maxTitleLength,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'What do you want to do together?',
                  hintText: 'Watch sunrise at the beach…',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              Text('Category', style: text.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final cat in BucketCategory.values)
                    ChoiceChip(
                      label: Text('${cat.emoji} ${cat.label}'),
                      selected: _category == cat,
                      selectedColor: palette.selectionGlow,
                      onSelected: (_) => setState(() => _category = cat),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _notesController,
                maxLength: BucketItem.maxNotesLength,
                maxLines: 3,
                minLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Cozy notes (optional)',
                  hintText: 'Best season, wishlist spots, little details…',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: BucketListLogic.isValidTitle(_titleController.text)
                    ? _submit
                    : null,
                child: Text(
                  widget.existing == null ? 'Save Dream ✨' : 'Save Changes',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompleteBucketSheet extends StatefulWidget {
  const _CompleteBucketSheet({required this.item, required this.media});

  final BucketItem item;
  final DearlyMediaService? media;

  @override
  State<_CompleteBucketSheet> createState() => _CompleteBucketSheetState();
}

class _CompleteBucketSheetState extends State<_CompleteBucketSheet> {
  XFile? _photo;
  Uint8List? _photoBytes;

  Future<void> _pickPhoto(ImageSource source) async {
    final media = widget.media;
    if (media == null) return;
    final file = await media.pickCompressedImage(source: source);
    if (file == null || !mounted) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _photo = file;
      _photoBytes = bytes;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Check off this dream? 🎉', style: text.titleLarge),
            const SizedBox(height: 6),
            Text(
              '“${widget.item.title}”',
              style: text.bodyMedium?.copyWith(color: palette.textPrimary),
            ),
            const SizedBox(height: 16),
            if (_photoBytes != null) ...[
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Image.memory(
                      _photoBytes!,
                      height: 150,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: IconButton.filled(
                      onPressed: () => setState(() {
                        _photo = null;
                        _photoBytes = null;
                      }),
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
            ] else if (widget.media != null) ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickPhoto(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: const Text('Add Proof Photo'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    tooltip: 'Take photo',
                    onPressed: () => _pickPhoto(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined),
                  ),
                ],
              ),
              const SizedBox(height: 14),
            ],
            CozyPressScale(
              child: FilledButton.icon(
                onPressed: () =>
                    Navigator.of(context).pop((confirm: true, photo: _photo)),
                icon: const Icon(Icons.check_circle_rounded),
                label: const Text('Mark Dream Done ✨'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
