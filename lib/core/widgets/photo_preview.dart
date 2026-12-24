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

  /// Opens a clean fullscreen photo viewer on the **root Navigator** so the
  /// floating bottom nav bar and all other app chrome are completely hidden.
  static Future<void> openFullscreen(
    BuildContext context, {
    required String url,
    required String tag,
  }) {
    final duration = context.reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 260);
    return Navigator.of(context, rootNavigator: true).push<void>(
      PageRouteBuilder<void>(
        opaque: true,
        fullscreenDialog: true,
        transitionDuration: duration,
        reverseTransitionDuration: duration,
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
        pageBuilder: (context, _, _) =>
            _FullscreenPhotoViewer(url: url, tag: tag),
      ),
    );
  }

  Widget _thumbnail(BuildContext context) {
    final palette = context.dearlyPalette;
    final image = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.network(
        url,
        fit: BoxFit.cover,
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
    return context.ultraMotion ? Hero(tag: tag, child: image) : image;
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Open photo',
      child: GestureDetector(
        onTap: () => openFullscreen(context, url: url, tag: tag),
        onDoubleTap: onDoubleTap,
        child: _thumbnail(context),
      ),
    );
  }
}

class _FullscreenPhotoViewer extends StatefulWidget {
  const _FullscreenPhotoViewer({required this.url, required this.tag});

  final String url;
  final String tag;

  @override
  State<_FullscreenPhotoViewer> createState() => _FullscreenPhotoViewerState();
}

class _FullscreenPhotoViewerState extends State<_FullscreenPhotoViewer>
    with SingleTickerProviderStateMixin {
  final TransformationController _transform = TransformationController();
  late final _drag = AnimationController.unbounded(vsync: this, value: 0);
  bool _pulling = false;
  bool _closing = false;

  void _restore() {
    _pulling = false;
    if (_drag.value == 0) return;
    _drag.animateTo(
      0,
      duration: context.switchDuration,
      curve: context.motionCurve,
    );
  }

  void _finish(ScaleEndDetails details) {
    final speed = details.velocity.pixelsPerSecond.dy;
    if (_pulling &&
        !_isZoomed &&
        !_closing &&
        context.ultraMotion &&
        (_drag.value > MediaQuery.sizeOf(context).height * .16 ||
            (_drag.value > 16 && speed > 720))) {
      _closing = true;
      Navigator.of(context).pop();
    } else {
      _restore();
    }
  }

  @override
  void dispose() {
    _drag.dispose();
    _transform.dispose();
    super.dispose();
  }

  bool get _isZoomed => _transform.value.getMaxScaleOnAxis() > 1.001;

  @override
  Widget build(BuildContext context) {
    final ultra = context.ultraMotion;
    final photo = Image.network(
      widget.url,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => const Center(
        child: Icon(
          Icons.broken_image_outlined,
          semanticLabel: 'Photo unavailable',
          color: Colors.white70,
          size: 40,
        ),
      ),
    );

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Use InteractiveViewer's own recognizer. A competing vertical
            // recognizer steals panning and can dismiss mid-pinch.
            InteractiveViewer(
              transformationController: _transform,
              minScale: 1,
              maxScale: 5,
              onInteractionStart: (details) {
                _pulling = ultra && !_isZoomed && details.pointerCount == 1;
                if (_pulling) _drag.stop();
              },
              onInteractionUpdate: (details) {
                if (!_pulling) return;
                if (!ultra || _isZoomed || details.pointerCount != 1) {
                  _restore();
                  return;
                }
                _drag.value = (_drag.value + details.focalPointDelta.dy).clamp(
                  0.0,
                  MediaQuery.sizeOf(context).height,
                );
              },
              onInteractionEnd: _finish,
              child: AnimatedBuilder(
                animation: _drag,
                child: Center(
                  child: ultra ? Hero(tag: widget.tag, child: photo) : photo,
                ),
                builder: (context, child) {
                  final dy = ultra ? _drag.value : 0.0;
                  final progress = (dy / 400).clamp(0.0, 1.0);
                  return Transform.translate(
                    offset: Offset(0, dy),
                    child: Transform.scale(
                      scale: 1 - progress * .24,
                      child: child,
                    ),
                  );
                },
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: IconButton.filled(
                tooltip: 'Close photo',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black.withValues(alpha: 0.62),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(48, 48),
                ),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
