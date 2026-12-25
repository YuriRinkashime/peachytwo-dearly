import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../domain/dashboard_models.dart';

class LoveNotesSection extends StatelessWidget {
  const LoveNotesSection({
    super.key,
    required this.myUserId,
    required this.myName,
    required this.partnerName,
    required this.notes,
    required this.onCreateNote,
    required this.onToggleHeart,
    required this.onDeleteNote,
  });

  final String? myUserId;
  final String myName;
  final String partnerName;
  final List<LoveNote> notes;
  final Future<void> Function(String content, LoveNoteTint tint) onCreateNote;
  final Future<void> Function(LoveNote note) onToggleHeart;
  final Future<void> Function(String id) onDeleteNote;

  Future<void> _openComposer(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => _LoveNoteComposerSheet(
        partnerName: partnerName,
        onPost: onCreateNote,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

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
                    Text('Sticky Love Notes', style: text.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      'Little reminders tucked on your fridge',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: () => _openComposer(context),
                icon: const Icon(Icons.edit_note_rounded, size: 20),
                label: const Text('Write'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (notes.isEmpty)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: palette.surfaceSoft.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: palette.cardBorder),
              ),
              child: Column(
                children: [
                  const Text('💌', style: TextStyle(fontSize: 28)),
                  const SizedBox(height: 8),
                  Text(
                    'Leave a tiny note for $partnerName',
                    textAlign: TextAlign.center,
                    style: text.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Pick a pastel paper color and stick something sweet.',
                    textAlign: TextAlign.center,
                    style: text.bodySmall,
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () => _openComposer(context),
                    icon: const Icon(Icons.favorite_border_rounded, size: 18),
                    label: const Text('Write a Love Note'),
                  ),
                ],
              ),
            )
          else
            SizedBox(
              height: 182 + MediaQuery.textScalerOf(context).scale(32),
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(6, 16, 6, 10),
                scrollDirection: Axis.horizontal,
                itemCount: notes.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final note = notes[index];
                  final isMine = note.isAuthoredBy(myUserId);
                  return Transform.rotate(
                    key: ValueKey(note.id),
                    angle: index.isEven ? -.026 : .026,
                    child: _StickyNoteCard(
                      note: note,
                      authorLabel: isMine ? myName : partnerName,
                      onToggleHeart: isMine
                          ? null
                          : () {
                              context.impactFeedback();
                              onToggleHeart(note);
                            },
                      onDelete: isMine ? () => onDeleteNote(note.id) : null,
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _StickyNoteCard extends StatelessWidget {
  const _StickyNoteCard({
    required this.note,
    required this.authorLabel,
    this.onToggleHeart,
    this.onDelete,
  });

  final LoveNote note;
  final String authorLabel;
  final VoidCallback? onToggleHeart;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final fill = note.paperTint.fillFor(palette.brightness);
    final border = note.paperTint.borderFor(palette.brightness);

    final heart = Icon(
      note.isHearted ? Icons.favorite_rounded : Icons.favorite_border_rounded,
      size: 20,
      color: note.isHearted ? palette.emphasis : palette.textSecondary,
    );

    return Stack(
      alignment: Alignment.topCenter,
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 224,
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 12),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(12),
              topRight: Radius.circular(12),
              bottomLeft: Radius.circular(12),
              bottomRight: Radius.circular(28),
            ),
            boxShadow: !context.dearlyGraphicsQuality.enableShadows
                ? null
                : [
                    BoxShadow(
                      color: palette.shadow,
                      blurRadius: 6,
                      offset: const Offset(0, 3),
                    ),
                  ],
            border: Border.all(color: border, width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'From $authorLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.labelMedium?.copyWith(
                        color: palette.emphasis,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    formatRelativeTime(note.createdAt),
                    style: text.bodySmall?.copyWith(fontSize: 11),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: SingleChildScrollView(
                  child: Text(
                    note.content,
                    style: text.bodyMedium?.copyWith(
                      color: palette.textPrimary,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (onToggleHeart != null)
                    TextButton.icon(
                      onPressed: onToggleHeart,
                      style: TextButton.styleFrom(
                        backgroundColor: note.isHearted
                            ? Color.alphaBlend(
                                palette.selectionGlow,
                                palette.cardSurface,
                              )
                            : palette.cardSurface,
                        foregroundColor: palette.emphasis,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                      ),
                      icon: note.isHearted && context.ultraMotion
                          ? RepaintBoundary(
                              child: heart.animate().scaleXY(
                                begin: .35,
                                end: 1,
                                duration: 420.ms,
                                curve: const DearlySpring(),
                              ),
                            )
                          : heart,
                      label: Text(note.isHearted ? 'Loved' : 'Love'),
                    )
                  else if (note.isHearted)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.favorite_rounded,
                          size: 15,
                          color: palette.primaryDeep,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Loved',
                          style: text.labelSmall?.copyWith(
                            color: palette.emphasis,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  const Spacer(),
                  if (onDelete != null)
                    IconButton(
                      onPressed: onDelete,
                      tooltip: 'Delete note',
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: palette.textSecondary,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        Positioned(
          top: -8,
          child: Transform.rotate(
            angle: -.055,
            child: Container(
              width: 72,
              height: 18,
              decoration: BoxDecoration(
                color: Color.lerp(
                  border,
                  palette.cardSurface,
                  .38,
                )!.withValues(alpha: .88),
                border: Border.all(color: border),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LoveNoteComposerSheet extends StatefulWidget {
  const _LoveNoteComposerSheet({
    required this.partnerName,
    required this.onPost,
  });

  final String partnerName;
  final Future<void> Function(String content, LoveNoteTint tint) onPost;

  @override
  State<_LoveNoteComposerSheet> createState() => _LoveNoteComposerSheetState();
}

class _LoveNoteComposerSheetState extends State<_LoveNoteComposerSheet> {
  final _controller = TextEditingController();
  LoveNoteTint _selectedTint = LoveNoteTint.blush;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final content = _controller.text.trim();
    if (content.isEmpty) {
      setState(() => _error = 'Write a sweet message before sticking it!');
      return;
    }
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onPost(content, _selectedTint);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Couldn’t post note right now. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final paperFill = _selectedTint.fillFor(palette.brightness);
    final paperBorder = _selectedTint.borderFor(palette.brightness);

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 4, 24, 24 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Sticky Note for ${widget.partnerName}',
              style: text.titleLarge,
            ),
            const SizedBox(height: 12),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 8,
              children: [
                Text('Paper:', style: text.labelLarge),
                const SizedBox(width: 12),
                for (final tint in LoveNoteTint.values) ...[
                  GestureDetector(
                    onTap: () {
                      context.selectionFeedback();
                      setState(() => _selectedTint = tint);
                    },
                    child: Container(
                      width: 34,
                      height: 34,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        color: tint.fillFor(palette.brightness),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _selectedTint == tint
                              ? palette.primaryDeep
                              : tint.borderFor(palette.brightness),
                          width: _selectedTint == tint ? 2.4 : 1.2,
                        ),
                      ),
                      child: _selectedTint == tint
                          ? Icon(
                              Icons.check_rounded,
                              size: 16,
                              color: palette.emphasis,
                            )
                          : null,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              maxLength: LoveNote.maxContentLength,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Thinking of you today… 🍓',
                errorText: _error,
                fillColor: paperFill,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide(color: paperBorder, width: 1.4),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide(color: palette.primary, width: 1.8),
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _saving ? null : _submit,
              icon: const Icon(Icons.push_pin_rounded, size: 18),
              label: Text(_saving ? 'Sticking…' : 'Stick Love Note'),
            ),
          ],
        ),
      ),
    );
  }
}
