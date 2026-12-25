import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/pastel_selector.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../../../core/widgets/cozy_motion.dart';
import '../../domain/doodle_models.dart';
import '../doodle_providers.dart';

typedef DoodlePublishCallback = Future<void> Function({
  required Uint8List pngBytes,
  required String caption,
  required DoodleDestination destination,
});

/// Pure-Flutter "Draw for Me" Shared Doodle Pad modal sheet.
///
/// Opens on the root navigator with `enableDrag: false` so downward finger
/// strokes on the drawing canvas never accidentally dismiss the sheet.
class DoodlePadSheet extends ConsumerStatefulWidget {
  const DoodlePadSheet({
    super.key,
    this.initialDestination = DoodleDestination.both,
    this.title = 'Draw for Me 🎨',
    this.onPublishOverride,
  });

  final DoodleDestination initialDestination;
  final String title;
  final DoodlePublishCallback? onPublishOverride;

  static Future<bool?> show(
    BuildContext context, {
    DoodleDestination initialDestination = DoodleDestination.both,
    String title = 'Draw for Me 🎨',
    DoodlePublishCallback? onPublishOverride,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      enableDrag: false,
      showDragHandle: false,
      sheetAnimationStyle: context.sheetMotion,
      builder: (_) => DoodlePadSheet(
        initialDestination: initialDestination,
        title: title,
        onPublishOverride: onPublishOverride,
      ),
    );
  }

  @override
  ConsumerState<DoodlePadSheet> createState() => _DoodlePadSheetState();
}

class _DoodlePadSheetState extends ConsumerState<DoodlePadSheet> {
  final GlobalKey _repaintKey = GlobalKey();
  final TextEditingController _captionController = TextEditingController();

  DoodleCanvasState _canvasState = const DoodleCanvasState();
  late DoodleDestination _destination = widget.initialDestination;
  bool _publishing = false;

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  Future<Uint8List?> _exportPngBytes() async {
    final renderObject = _repaintKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) return null;
    final image = await renderObject.toImage(pixelRatio: 2.0);
    try {
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  Future<void> _publish() async {
    if (_publishing || !_canvasState.hasInk) return;
    setState(() => _publishing = true);
    try {
      final bytes = await _exportPngBytes();
      if (bytes == null || bytes.isEmpty) {
        throw StateError('Couldn’t export your drawing.');
      }
      final caption = _captionController.text.trim();
      if (widget.onPublishOverride != null) {
        await widget.onPublishOverride!(
          pngBytes: bytes,
          caption: caption,
          destination: _destination,
        );
      } else {
        await ref
            .read(coupleDoodlesProvider.notifier)
            .publishDoodle(
              pngBytes: bytes,
              caption: caption,
              destination: _destination,
            );
      }
      if (!mounted) return;
      context.impactFeedback(strong: true);
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              e is StateError
                  ? e.message
                  : 'Couldn’t send your doodle right now. Try again.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final screenHeight = MediaQuery.sizeOf(context).height;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: screenHeight * 0.92),
        child: Padding(
          padding: EdgeInsets.fromLTRB(18, 14, 18, 20 + bottomInset),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.title, style: text.titleLarge),
                          Text(
                            'Hand-drawn love, straight from your finger',
                            style: text.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close doodle pad',
                      onPressed: _publishing
                          ? null
                          : () => Navigator.of(context).pop(false),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Responsive pastel drawing canvas
                AspectRatio(
                  aspectRatio: 4 / 3,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: palette.cardBorder, width: 1.5),
                      boxShadow: context.dearlyGraphicsQuality.enableShadows
                          ? [
                              BoxShadow(
                                color: palette.shadow,
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : null,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22.5),
                      child: RepaintBoundary(
                        key: _repaintKey,
                        child: GestureDetector(
                          key: const ValueKey('doodle-canvas'),
                          behavior: HitTestBehavior.opaque,
                          onPanStart: (details) {
                            setState(() {
                              _canvasState = _canvasState.startStroke(
                                details.localPosition,
                              );
                            });
                          },
                          onPanUpdate: (details) {
                            setState(() {
                              _canvasState = _canvasState.appendPoint(
                                details.localPosition,
                              );
                            });
                          },
                          onPanEnd: (_) {
                            setState(() {
                              _canvasState = _canvasState.endStroke();
                            });
                          },
                          onPanCancel: () {
                            setState(() {
                              _canvasState = _canvasState.endStroke();
                            });
                          },
                          child: CustomPaint(
                            painter: DoodleCanvasPainter(
                              strokes: _canvasState.allStrokes,
                            ),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                PastelCard(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    children: [
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (
                              var i = 0;
                              i < kDoodlePaletteColors.length;
                              i++
                            ) ...[
                              _ColorSwatchButton(
                                label: const [
                                  'Cocoa',
                                  'Rose',
                                  'Berry',
                                  'Peach',
                                  'Honey',
                                  'Matcha',
                                  'Sky',
                                  'Lilac',
                                ][i],
                                color: kDoodlePaletteColors[i],
                                selected:
                                    !_canvasState.isEraser &&
                                    _canvasState.selectedColor ==
                                        kDoodlePaletteColors[i],
                                onTap: () {
                                  context.selectionFeedback();
                                  setState(() {
                                    _canvasState = _canvasState.selectColor(
                                      kDoodlePaletteColors[i],
                                    );
                                  });
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                      Divider(height: 9, color: palette.cardBorder),
                      Wrap(
                        alignment: WrapAlignment.spaceEvenly,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          for (final size in DoodleBrushSize.values) ...[
                            _BrushSizeChip(
                              size: size,
                              selected: _canvasState.brushSize == size,
                              onTap: () {
                                context.selectionFeedback();
                                setState(() {
                                  _canvasState = _canvasState.selectBrushSize(
                                    size,
                                  );
                                });
                              },
                            ),
                          ],
                          CozyPressScale(
                            child: IconButton.filledTonal(
                              tooltip: 'Eraser',
                              isSelected: _canvasState.isEraser,
                              style: IconButton.styleFrom(
                                backgroundColor: _canvasState.isEraser
                                    ? palette.primary
                                    : palette.surfaceSoft,
                                foregroundColor: _canvasState.isEraser
                                    ? palette.onPrimary
                                    : palette.emphasis,
                              ),
                              onPressed: () {
                                context.selectionFeedback();
                                setState(
                                  () => _canvasState = _canvasState.setEraser(
                                    !_canvasState.isEraser,
                                  ),
                                );
                              },
                              icon: const Icon(
                                Icons.auto_fix_normal_rounded,
                                size: 20,
                              ),
                            ),
                          ),
                          IconButton.outlined(
                            key: const ValueKey('doodle-undo-button'),
                            tooltip: 'Undo stroke',
                            onPressed: _canvasState.canUndo
                                ? () {
                                    context.selectionFeedback();
                                    setState(() {
                                      _canvasState = _canvasState.undo();
                                    });
                                  }
                                : null,
                            icon: const Icon(Icons.undo_rounded, size: 20),
                          ),
                          IconButton.outlined(
                            key: const ValueKey('doodle-clear-button'),
                            tooltip: 'Clear canvas',
                            onPressed: !_canvasState.isEmpty
                                ? () {
                                    context.impactFeedback();
                                    setState(() {
                                      _canvasState = _canvasState.clear();
                                    });
                                  }
                                : null,
                            icon: const Icon(
                              Icons.delete_sweep_outlined,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _captionController,
                  readOnly: _publishing,
                  maxLength: CoupleDoodle.maxCaptionLength,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    counterText: '',
                    hintText: 'Add a sweet caption (optional)…',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                PastelSelector(
                  flat: true,
                  labels: const ['Chat', 'Pin Home', 'Both'],
                  selectedIndex: _destination.index,
                  onChanged: _publishing
                      ? null
                      : (idx) {
                          setState(() {
                            _destination = DoodleDestination.values[idx];
                          });
                        },
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: (_publishing || !_canvasState.hasInk)
                      ? null
                      : _publish,
                  icon: _publishing
                      ? const Icon(Icons.hourglass_top_rounded, size: 19)
                      : const Icon(Icons.brush_rounded, size: 19),
                  label: Text(
                    _publishing
                        ? 'Sending doodle…'
                        : switch (_destination) {
                            DoodleDestination.sendToChat =>
                              'Send Doodle to Chat 🎨',
                            DoodleDestination.pinToHome =>
                              'Pin Doodle to Home 📌',
                            DoodleDestination.both =>
                              'Send to Chat & Pin to Home ✨',
                          },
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

class _ColorSwatchButton extends StatelessWidget {
  final String label;
  const _ColorSwatchButton({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    return Semantics(
      button: true,
      selected: selected,
      label: '$label brush',
      child: CozyPressScale(
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            width: 40,
            height: 40,
            margin: const EdgeInsets.all(4),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? palette.primaryDeep : palette.cardBorder,
                width: selected ? 2.4 : 1.2,
              ),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          ),
        ),
      ),
    );
  }
}

class _BrushSizeChip extends StatelessWidget {
  const _BrushSizeChip({
    required this.size,
    required this.selected,
    required this.onTap,
  });

  final DoodleBrushSize size;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    return Semantics(
      selected: selected,
      child: CozyPressScale(
        child: IconButton(
          tooltip: '${size.name} brush',
          onPressed: onTap,
          icon: Container(
            alignment: Alignment.center,
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: selected ? palette.surfaceSoft : palette.cardSurface,
              border: Border.all(
                color: selected ? palette.primaryDeep : palette.cardBorder,
                width: selected ? 2 : 1,
              ),
              shape: BoxShape.circle,
            ),
            child: Container(
              width: size.width,
              height: size.width,
              decoration: BoxDecoration(
                color: palette.textPrimary,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
