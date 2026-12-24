import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/dearly_theme.dart';
import '../widgets/pastel_card.dart';
import 'changelog_markdown_view.dart';
import 'update_service.dart';

class UpdateSheet extends ConsumerStatefulWidget {
  const UpdateSheet({super.key, required this.update});

  final AppUpdate update;

  static Future<void> show(BuildContext context, AppUpdate update) {
    final palette = context.dearlyPalette;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      sheetAnimationStyle: context.reduceMotion
          ? AnimationStyle.noAnimation
          : null,
      backgroundColor: palette.cardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (_) => UpdateSheet(update: update),
    );
  }

  @override
  ConsumerState<UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends ConsumerState<UpdateSheet> {
  final _scroll = ScrollController();

  // Download progress can change every frame. Reuse the parsed view until
  // the release notes themselves change.
  late ChangelogMarkdownView _notes = ChangelogMarkdownView(
    markdown: widget.update.notes,
  );

  @override
  void didUpdateWidget(UpdateSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.update.notes != widget.update.notes) {
      _notes = ChangelogMarkdownView(markdown: widget.update.notes);
    }
  }

  CancelToken? _download;
  double? _progress;
  String? _error;

  @override
  void dispose() {
    _scroll.dispose();
    _download?.cancel();
    super.dispose();
  }

  Future<void> _install() async {
    final token = CancelToken();
    setState(() {
      _download = token;
      _progress = null;
      _error = null;
    });
    try {
      await ref
          .read(updateServiceProvider)
          .downloadAndInstall(
            widget.update,
            cancelToken: token,
            onProgress: (received, total) {
              if (!mounted || token.isCancelled || total <= 0) return;
              final progress = (received / total).clamp(0.0, 1.0);
              if (progress < 1 && progress - (_progress ?? -1) < 0.01) return;
              setState(() => _progress = progress);
            },
          );
      if (mounted && !token.isCancelled) Navigator.pop(context);
    } catch (error) {
      if (!mounted || token.isCancelled) return;
      setState(() {
        _download = null;
        _error = error is FormatException
            ? 'The download didn’t pass verification. Please try again.'
            : 'Couldn’t start the update. Check your connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final update = widget.update;
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final busy = _download != null;
    final progress = _progress;
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _download?.cancel();
      },
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: Scrollbar(
                  controller: _scroll,
                  child: SingleChildScrollView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'A little update for two',
                          style: text.titleLarge,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: VersionPillBadge(
                            versionLabel:
                                'v${update.installed} → v${update.latest}',
                          ),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Icon(
                              Icons.auto_awesome_rounded,
                              size: 18,
                              color: palette.emphasis,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'What’s new',
                                style: text.titleMedium,
                              ),
                            ),
                          ],
                        ),
                        Divider(height: 22, color: palette.cardBorder),
                        _notes,
                      ],
                    ),
                  ),
                ),
              ),
              Divider(height: 1, color: palette.cardBorder),
              const SizedBox(height: 12),
              if (busy) ...[
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: progress ?? 0),
                  duration: context.reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  builder: (_, value, _) => LinearProgressIndicator(
                    value: progress == null && !context.reduceMotion
                        ? null
                        : value,
                    minHeight: 9,
                    borderRadius: BorderRadius.circular(12),
                    backgroundColor: palette.surfaceSoft,
                    semanticsLabel: 'Downloading update',
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  progress == null
                      ? 'Downloading…'
                      : progress == 1
                      ? 'Checking download…'
                      : 'Downloading ${(progress * 100).floor()}%',
                  textAlign: TextAlign.center,
                ),
              ] else ...[
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Text(
                      _error!,
                      style: text.bodyMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                FilledButton.icon(
                  onPressed: _install,
                  icon: const Icon(Icons.download_rounded),
                  label: const Text('Update Now'),
                ),
              ],
              const SizedBox(height: 10),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: palette.surfaceSoft,
                  foregroundColor: palette.textPrimary,
                ),
                onPressed: () => Navigator.pop(context),
                child: Text(busy ? 'Cancel' : 'Later'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
