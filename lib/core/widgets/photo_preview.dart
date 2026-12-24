import 'package:material_ui/material_ui.dart';

import '../theme/dearly_theme.dart';

/// The thumbnail and preview share an image cache entry and a stable route tag.
class PhotoPreview extends StatelessWidget {
  const PhotoPreview({
    super.key,
    required this.tag,
    required this.url,
    this.onDoubleTap,
    this.radius = 16,
  });

  final String tag;
  final String url;
  final VoidCallback? onDoubleTap;
  final double radius;

  Widget _photo(BuildContext context, {bool expanded = false}) {
    final palette = context.dearlyPalette;
    final image = ClipRRect(
      borderRadius: BorderRadius.circular(expanded ? 0 : radius),
      child: Image.network(
        url,
        fit: expanded ? BoxFit.contain : BoxFit.cover,
        frameBuilder: (_, child, frame, _) => frame == null
            ? Center(
                child: Icon(Icons.photo_outlined, color: palette.textSecondary),
              )
            : child,
        errorBuilder: (_, _, _) => Center(
          child: Icon(
            Icons.broken_image_outlined,
            semanticLabel: 'Photo unavailable',
            color: palette.textSecondary,
          ),
        ),
      ),
    );
    return context.reduceMotion ? image : Hero(tag: tag, child: image);
  }

  void _open(BuildContext context) {
    final duration = context.reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 280);
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: duration,
        reverseTransitionDuration: duration,
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
        pageBuilder: (context, _, _) => Scaffold(
          backgroundColor: Colors.black,
          body: SafeArea(
            child: Stack(
              fit: StackFit.expand,
              children: [
                InteractiveViewer(
                  maxScale: 5,
                  child: _photo(context, expanded: true),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: IconButton.filled(
                    tooltip: 'Close photo',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Open photo',
      child: GestureDetector(
        onTap: () => _open(context),
        onDoubleTap: onDoubleTap,
        child: _photo(context),
      ),
    );
  }
}
