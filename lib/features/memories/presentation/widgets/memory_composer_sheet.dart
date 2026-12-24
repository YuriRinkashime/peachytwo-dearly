import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/storage/dearly_media_service.dart';
import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/pastel_selector.dart';
import '../../../home/domain/dashboard_models.dart';
import '../../domain/memory_models.dart';

typedef MemoryPostSubmitCallback = Future<void> Function({
  required String caption,
  XFile? photoFile,
  required MemoryVisibility visibility,
  required DateTime memoryDate,
});

class MemoryComposerSheet extends ConsumerStatefulWidget {
  const MemoryComposerSheet({
    super.key,
    required this.onSubmit,
    this.initialVisibility = MemoryVisibility.private,
  });

  final MemoryPostSubmitCallback onSubmit;
  final MemoryVisibility initialVisibility;

  static Future<void> show(
    BuildContext context, {
    required MemoryPostSubmitCallback onSubmit,
    MemoryVisibility initialVisibility = MemoryVisibility.private,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      sheetAnimationStyle: context.reduceMotion
          ? AnimationStyle.noAnimation
          : null,
      builder: (_) => MemoryComposerSheet(
        onSubmit: onSubmit,
        initialVisibility: initialVisibility,
      ),
    );
  }

  @override
  ConsumerState<MemoryComposerSheet> createState() =>
      _MemoryComposerSheetState();
}

class _MemoryComposerSheetState extends ConsumerState<MemoryComposerSheet> {
  final _captionController = TextEditingController();
  late MemoryVisibility _visibility = widget.initialVisibility;
  DateTime _memoryDate = DateTime.now();
  XFile? _pickedFile;
  Uint8List? _previewBytes;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final media = ref.read(dearlyMediaServiceProvider);
    if (media == null) {
      setState(() => _error = 'Photo uploads need a live cloud connection.');
      return;
    }
    try {
      final file = await media.pickCompressedImage(source: source);
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _pickedFile = file;
        _previewBytes = bytes;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Couldn’t read that photo. Please try another.');
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _memoryDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1, now.month, now.day),
    );
    if (picked != null && mounted) {
      setState(() => _memoryDate = picked);
    }
  }

  Future<void> _submit() async {
    final caption = _captionController.text.trim();
    if (caption.isEmpty && _pickedFile == null) {
      setState(
        () => _error = 'Add a caption or attach a photo to save this memory.',
      );
      return;
    }
    if (_submitting) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.onSubmit(
        caption: caption,
        photoFile: _pickedFile,
        visibility: _visibility,
        memoryDate: _memoryDate,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e is StateError
            ? e.message
            : 'Couldn’t share this memory right now. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 4, 24, 24 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Share a Memory', style: text.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Save a little snapshot for just the two of you, or share warmly with couples.',
              style: text.bodySmall,
            ),
            const SizedBox(height: 16),
            PastelSelector(
              labels: const ['Private · Just Us', 'Public · Community'],
              selectedIndex: _visibility == MemoryVisibility.private ? 0 : 1,
              onChanged: _submitting
                  ? null
                  : (idx) {
                      setState(() {
                        _visibility = idx == 0
                            ? MemoryVisibility.private
                            : MemoryVisibility.public;
                      });
                    },
            ),
            const SizedBox(height: 8),
            Text(
              _visibility == MemoryVisibility.private
                  ? '🔒 Only you and your partner can see this memory.'
                  : '🌸 Visible to couples browsing the Community feed.',
              style: text.bodySmall?.copyWith(color: palette.emphasis),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            if (_previewBytes != null) ...[
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: Image.memory(
                      _previewBytes!,
                      height: 210,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Material(
                      color: palette.cardSurface.withValues(alpha: 0.9),
                      shape: const CircleBorder(),
                      child: IconButton(
                        tooltip: 'Remove photo',
                        icon: Icon(
                          Icons.close_rounded,
                          color: palette.textPrimary,
                        ),
                        onPressed: _submitting
                            ? null
                            : () => setState(() {
                                _pickedFile = null;
                                _previewBytes = null;
                              }),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
            ] else ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _submitting
                          ? null
                          : () => _pickPhoto(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_rounded, size: 19),
                      label: const Text('Gallery'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _submitting
                          ? null
                          : () => _pickPhoto(ImageSource.camera),
                      icon: const Icon(Icons.photo_camera_rounded, size: 19),
                      label: const Text('Camera'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
            ],
            TextField(
              controller: _captionController,
              enabled: !_submitting,
              maxLength: MemoryPost.maxCaptionLength,
              maxLines: 4,
              minLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Write a little story about this moment… 📸',
                errorText: _error,
              ),
            ),
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: _submitting ? null : _pickDate,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: palette.surfaceSoft.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: palette.cardBorder),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_today_rounded,
                      size: 18,
                      color: palette.emphasis,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Memory Date: ${formatShortDate(_memoryDate)}',
                        style: text.titleSmall,
                      ),
                    ),
                    Text(
                      'Change',
                      style: text.labelLarge?.copyWith(color: palette.emphasis),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _submitting
                  ? null
                  : () {
                      HapticFeedback.lightImpact();
                      _submit();
                    },
              icon: Icon(
                _submitting
                    ? Icons.hourglass_top_rounded
                    : Icons.auto_awesome_rounded,
                size: 19,
              ),
              label: Text(
                _submitting
                    ? 'Saving memory…'
                    : _visibility == MemoryVisibility.private
                    ? 'Save to Our Memories'
                    : 'Share with Community',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
