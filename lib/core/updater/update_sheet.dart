import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/strawberry_milk_theme.dart';
import '../widgets/pastel_card.dart';
import 'update_service.dart';

class UpdateSheet extends ConsumerStatefulWidget {
  const UpdateSheet({super.key, required this.update});

  final AppUpdate update;

  static Future<void> show(BuildContext context, AppUpdate update) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        backgroundColor: StrawberryMilkColors.creamyWhite,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
        builder: (_) => UpdateSheet(update: update),
      );

  @override
  ConsumerState<UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends ConsumerState<UpdateSheet> {
  CancelToken? _download;
  double? _progress;
  String? _error;

  @override
  void dispose() {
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
    final text = Theme.of(context).textTheme;
    final busy = _download != null;
    final progress = _progress;
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _download?.cancel();
      },
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(
                child: CircleAvatar(
                  radius: 26,
                  backgroundColor: StrawberryMilkColors.blushSurface,
                  foregroundColor: StrawberryMilkColors.strawberryDeep,
                  child: Icon(Icons.favorite_rounded),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'A little update for two',
                style: text.headlineMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Center(
                child: VersionPillBadge(
                  versionLabel: 'v${update.installed} → v${update.latest}',
                ),
              ),
              const SizedBox(height: 22),
              Text('What’s new', style: text.titleMedium),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.28,
                ),
                child: SingleChildScrollView(
                  primary: false,
                  child: Text(
                    update.notes.isEmpty
                        ? 'A fresh version of Peachytwo Dearly is ready.'
                        : update.notes,
                    style: text.bodyMedium,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              if (busy) ...[
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: progress ?? 0),
                  duration: const Duration(milliseconds: 180),
                  builder: (_, value, _) => LinearProgressIndicator(
                    value: progress == null ? null : value,
                    minHeight: 9,
                    borderRadius: BorderRadius.circular(12),
                    backgroundColor: StrawberryMilkColors.blushSurface,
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
                    child: Text(_error!, style: text.bodyMedium),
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
                  backgroundColor: StrawberryMilkColors.blushSurface,
                  foregroundColor: StrawberryMilkColors.warmCocoa,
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
