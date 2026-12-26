import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/preferences/device_preferences.dart';
import '../../../../core/preferences/device_preferences_provider.dart';
import '../../../../core/theme/dearly_theme.dart';

/// Paints a lightweight pastel chat wallpaper behind chat bubbles inside a
/// dedicated [RepaintBoundary] so scrolling bubbles stays smooth at 60fps.
class ChatWallpaperLayer extends StatelessWidget {
  const ChatWallpaperLayer({
    super.key,
    required this.style,
    this.preview = false,
  });

  final ChatWallpaperStyle style;
  final bool preview;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _ChatWallpaperPainter(
            style: style,
            palette: palette,
            preview: preview,
            rich: context.ultraMotion,
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _ChatWallpaperPainter extends CustomPainter {
  const _ChatWallpaperPainter({
    required this.style,
    required this.palette,
    required this.preview,
    required this.rich,
  });

  final ChatWallpaperStyle style;
  final DearlyPalette palette;
  final bool rich;
  final bool preview;

  @override
  void paint(Canvas canvas, Size size) {
    final isDark = palette.brightness == Brightness.dark;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final rect = Offset.zero & size;
    final surface = Paint()..color = palette.background;
    if (rich) {
      surface.shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: palette.gradientColors,
      ).createShader(rect);
    }
    canvas.drawRect(rect, surface);
    final tint = isDark ? palette.primary : palette.primaryDeep;
    final warm = Color.lerp(palette.primary, palette.accentGlow, .42)!;
    final baseAlpha = preview ? (isDark ? 0.28 : 0.22) : (isDark ? 0.12 : 0.09);

    switch (style) {
      case ChatWallpaperStyle.clean:
        break;
      case ChatWallpaperStyle.cozyGrid:
        final step = preview ? 12.0 : 30.0;
        final paint = Paint()
          ..color = tint.withValues(alpha: baseAlpha * 1.15)
          ..strokeWidth = 1.0;
        for (double x = step * .5; x < size.width; x += step) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
        }
        for (double y = step * .5; y < size.height; y += step) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
        }
      case ChatWallpaperStyle.warmDots:
        final step = preview ? 14.0 : 26.0;
        final radius = preview ? 2.1 : 2.8;
        final paint = Paint()
          ..color = tint.withValues(alpha: baseAlpha * 1.55)
          ..style = PaintingStyle.fill;
        var row = 0;
        for (double y = step * 0.5; y < size.height; y += step) {
          final xOffset = row.isOdd ? step * 0.5 : 0.0;
          for (double x = xOffset + step * 0.4; x < size.width; x += step) {
            final accent = (row + (x / step).floor()) % 3 == 0;
            paint.color = (accent ? warm : tint).withValues(
              alpha: baseAlpha * (accent ? 2.6 : 1.55),
            );
            canvas.drawCircle(
              Offset(x, y),
              accent ? radius * 1.4 : radius,
              paint,
            );
          }
          row++;
        }
      case ChatWallpaperStyle.tinyStars:
        final stepX = preview ? 24.0 : 48.0;
        final stepY = preview ? 22.0 : 44.0;
        final starR = preview ? 4.2 : 5.2;
        final starPaint = Paint()
          ..color = tint.withValues(alpha: baseAlpha * 1.65)
          ..style = PaintingStyle.fill;
        final dotPaint = Paint()
          ..color = palette.primary.withValues(alpha: baseAlpha * 1.45)
          ..style = PaintingStyle.fill;
        var row = 0;
        for (double y = stepY * 0.45; y < size.height + stepY; y += stepY) {
          final xOffset = row.isOdd ? stepX * 0.5 : 0.0;
          var col = 0;
          for (
            double x = xOffset + stepX * 0.35;
            x < size.width + stepX;
            x += stepX
          ) {
            if ((row + col).isEven) {
              _drawSparkle(canvas, Offset(x, y), starR, starPaint);
              canvas.drawCircle(
                Offset(x + starR, y - starR),
                starR * .23,
                dotPaint,
              );
            } else {
              canvas.drawCircle(Offset(x, y), starR * 0.35, dotPaint);
            }
            col++;
          }
          row++;
        }
      case ChatWallpaperStyle.softHearts:
        final stepX = preview ? 24.0 : 50.0;
        final stepY = preview ? 22.0 : 46.0;
        final heartSize = preview ? 7.5 : 10.5;
        final paint = Paint()
          ..color = tint.withValues(alpha: baseAlpha * 1.45)
          ..style = PaintingStyle.fill;
        var row = 0;
        for (double y = stepY * 0.5; y < size.height + stepY; y += stepY) {
          final xOffset = row.isOdd ? stepX * 0.5 : 0.0;
          for (
            double x = xOffset + stepX * 0.4;
            x < size.width + stepX;
            x += stepX
          ) {
            canvas.save();
            canvas.translate(x, y);
            canvas.rotate(row.isOdd ? .18 : -.18);
            _drawHeart(canvas, Offset.zero, heartSize, paint);
            canvas.restore();
            canvas.drawCircle(
              Offset(x + stepX * .48, y),
              preview ? 1 : 1.6,
              paint,
            );
          }
          row++;
        }
    }
    canvas.restore();
  }

  void _drawSparkle(Canvas canvas, Offset c, double r, Paint paint) {
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx + r * 0.16, c.dy - r * 0.16, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx + r * 0.16, c.dy + r * 0.16, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx - r * 0.16, c.dy + r * 0.16, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx - r * 0.16, c.dy - r * 0.16, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(path, paint);
  }

  void _drawHeart(Canvas canvas, Offset c, double size, Paint paint) {
    final w = size;
    final h = size * 0.92;
    final path = Path()
      ..moveTo(c.dx, c.dy + h * 0.42)
      ..cubicTo(
        c.dx - w * 0.62,
        c.dy + h * 0.04,
        c.dx - w * 0.54,
        c.dy - h * 0.54,
        c.dx,
        c.dy - h * 0.16,
      )
      ..cubicTo(
        c.dx + w * 0.54,
        c.dy - h * 0.54,
        c.dx + w * 0.62,
        c.dy + h * 0.04,
        c.dx,
        c.dy + h * 0.42,
      )
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_ChatWallpaperPainter oldDelegate) =>
      oldDelegate.style != style ||
      oldDelegate.palette != palette ||
      oldDelegate.preview != preview ||
      oldDelegate.rich != rich;
}

/// Modal bottom sheet allowing the user to pick a local Chat Wallpaper style.
class ChatWallpaperPickerSheet extends ConsumerWidget {
  const ChatWallpaperPickerSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => const ChatWallpaperPickerSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(chatWallpaperProvider);
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Chat Wallpaper', style: text.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Choose a backdrop for this phone. Your partner keeps theirs.',
              style: text.bodySmall,
            ),
            const SizedBox(height: 14),
            for (final option in ChatWallpaperStyle.values) ...[
              _WallpaperOptionTile(
                style: option,
                selected: active == option,
                onTap: () {
                  ref
                      .read(devicePreferencesProvider.notifier)
                      .hapticSelection();
                  ref
                      .read(devicePreferencesProvider.notifier)
                      .setChatWallpaper(option);
                },
              ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 4),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: palette.primary,
                foregroundColor: palette.onPrimary,
              ),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }
}

class _WallpaperOptionTile extends StatelessWidget {
  const _WallpaperOptionTile({
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final ChatWallpaperStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Material(
      color: selected ? palette.surfaceSoft : palette.background,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: ValueKey('chat-wallpaper-option-${style.storageValue}'),
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? palette.primaryDeep : palette.cardBorder,
              width: selected ? 1.8 : 1.1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 64,
                height: 52,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: palette.background,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: palette.cardBorder),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ChatWallpaperLayer(style: style, preview: true),
                    for (final outgoing in [false, true])
                      Align(
                        alignment: outgoing
                            ? const Alignment(.66, .54)
                            : const Alignment(-.66, -.54),
                        child: Container(
                          width: outgoing ? 26 : 32,
                          height: 12,
                          decoration: BoxDecoration(
                            color: outgoing
                                ? palette.primary
                                : palette.cardSurface,
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(
                              color: outgoing
                                  ? palette.primaryDeep
                                  : palette.cardBorder,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(style.label, style: text.titleMedium),
                    Text(style.subtitle, style: text.bodySmall),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                color: selected ? palette.emphasis : palette.cardBorder,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
