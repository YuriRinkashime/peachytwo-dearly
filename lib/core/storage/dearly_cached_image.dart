import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/dearly_theme.dart';

/// Reusable persistent disk-cached image backed by `cached_network_image`.
///
/// Always keys disk cache entries by the stable Supabase [storagePath] when
/// provided so cached photos survive signed-URL token rotations without
/// re-downloading.
class DearlyCachedImage extends StatelessWidget {
  const DearlyCachedImage({
    super.key,
    required this.imageUrl,
    this.storagePath,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.memCacheWidth,
    this.memCacheHeight,
    this.borderRadius,
    this.placeholder,
    this.errorWidget,
    this.darkFallback = false,
  });

  static const int avatarMemCacheWidth = 300;
  static const int thumbnailMemCacheWidth = 640;

  final String imageUrl;
  final String? storagePath;
  final BoxFit fit;
  final double? width;
  final double? height;
  final int? memCacheWidth;
  final int? memCacheHeight;
  final BorderRadius? borderRadius;
  final Widget? placeholder;
  final Widget? errorWidget;
  final bool darkFallback;

  /// Resolves the stable cache key: prefers trimmed [storagePath] over the
  /// rotating signed [imageUrl].
  static String resolveCacheKey({
    required String imageUrl,
    String? storagePath,
  }) {
    final trimmedPath = storagePath?.trim();
    if (trimmedPath != null && trimmedPath.isNotEmpty) {
      return trimmedPath;
    }
    return imageUrl;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final cacheKey = resolveCacheKey(
      imageUrl: imageUrl,
      storagePath: storagePath,
    );

    Widget image = CachedNetworkImage(
      imageUrl: imageUrl,
      cacheKey: cacheKey,
      fit: fit,
      width: width,
      height: height,
      memCacheWidth: memCacheWidth,
      memCacheHeight: memCacheHeight,
      fadeInDuration: context.reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 180),
      fadeOutDuration: Duration.zero,
      placeholder: (context, _) =>
          placeholder ??
          _DearlyShimmerBox(
            width: width,
            height: height,
            darkSurface: darkFallback,
          ),
      errorWidget: (context, _, _) =>
          errorWidget ??
          Container(
            width: width,
            height: height,
            color: darkFallback
                ? Colors.white.withValues(alpha: 0.06)
                : palette.surfaceSoft,
            alignment: Alignment.center,
            child: Icon(
              Icons.broken_image_outlined,
              semanticLabel: 'Photo unavailable',
              color: darkFallback ? Colors.white70 : palette.textSecondary,
              size: darkFallback ? 40 : 28,
            ),
          ),
    );

    if (borderRadius != null) {
      image = ClipRRect(borderRadius: borderRadius!, child: image);
    }

    return image;
  }
}

class _DearlyShimmerBox extends StatefulWidget {
  const _DearlyShimmerBox({
    this.width,
    this.height,
    this.darkSurface = false,
  });

  final double? width;
  final double? height;
  final bool darkSurface;

  @override
  State<_DearlyShimmerBox> createState() => _DearlyShimmerBoxState();
}

class _DearlyShimmerBoxState extends State<_DearlyShimmerBox>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  int _passes = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion) {
      _controller?.stop();
    } else if (_controller == null) {
      final ctrl = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 900),
      );
      ctrl.addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          _passes++;
          if (_passes < 2) {
            ctrl.forward(from: 0);
          }
        }
      });
      _controller = ctrl..forward();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final base = widget.darkSurface
        ? const Color(0xFF1F1D24)
        : palette.surfaceSoft;
    final highlight = widget.darkSurface
        ? const Color(0xFF312D38)
        : Color.lerp(palette.surfaceSoft, palette.cardSurface, 0.72)!;

    if (context.reduceMotion || _controller == null) {
      return Container(
        width: widget.width,
        height: widget.height,
        color: base,
      );
    }

    return AnimatedBuilder(
      animation: _controller!,
      builder: (context, _) {
        final t = _controller!.value * 2.0 - 1.0;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(t - 1.0, -0.2),
              end: Alignment(t + 1.0, 0.2),
              colors: [base, highlight, base],
              stops: const [0.1, 0.5, 0.9],
            ),
          ),
        );
      },
    );
  }
}
