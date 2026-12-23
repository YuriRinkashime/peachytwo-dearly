import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/dearly_duo.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../domain/decide_models.dart';

enum MatchCelebrationAction { letsDoIt, keepSwiping }

/// Lightweight one-shot celebration overlay when both partners swipe right.
///
/// Strictly GPU-composited (`FadeTransition`, `ScaleTransition`,
/// `RepaintBoundary`) with zero `BackdropFilter` and at most 14 burst shapes.
class MatchCelebrationSheet extends StatefulWidget {
  const MatchCelebrationSheet({
    super.key,
    required this.card,
    required this.partnerName,
  });

  /// Total number of simple shapes painted in the one-shot burst (<= 16).
  static const int burstShapeCount = 14;

  final DecideCard card;
  final String partnerName;

  static Future<MatchCelebrationAction?> show(
    BuildContext context, {
    required DecideCard card,
    required String partnerName,
  }) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return showGeneralDialog<MatchCelebrationAction>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss match celebration',
      barrierColor: Colors.black.withValues(alpha: 0.44),
      transitionDuration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 240),
      pageBuilder: (context, animation, secondaryAnimation) {
        return MatchCelebrationSheet(
          card: card,
          partnerName: partnerName,
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        if (reduceMotion) return child;
        final fade = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        final scale = Tween<double>(begin: 0.90, end: 1.0).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
        );
        return FadeTransition(
          opacity: fade,
          child: ScaleTransition(scale: scale, child: child),
        );
      },
    );
  }

  @override
  State<MatchCelebrationSheet> createState() => _MatchCelebrationSheetState();
}

class _MatchCelebrationSheetState extends State<MatchCelebrationSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _burstController;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _burstController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      HapticFeedback.mediumImpact();
      if (!MediaQuery.disableAnimationsOf(context)) {
        _burstController.forward();
      }
    }
  }

  @override
  void dispose() {
    _burstController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final card = widget.card;

    return SafeArea(
      child: Material(
        type: MaterialType.transparency,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: PastelCard(
                padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Bunny & Bear pop-in + one-shot pastel heart/confetti burst
                    SizedBox(
                      height: 122,
                      child: Stack(
                        alignment: Alignment.center,
                        clipBehavior: Clip.none,
                        children: [
                          if (!reduceMotion)
                            Positioned.fill(
                              child: IgnorePointer(
                                child: RepaintBoundary(
                                  child: AnimatedBuilder(
                                    animation: _burstController,
                                    builder: (context, _) {
                                      return CustomPaint(
                                        painter: _MatchBurstPainter(
                                          progress: _burstController.value,
                                          palette: palette,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                          DearlyDuo(
                            symbol: Icons.favorite_rounded,
                            width: 120,
                            animate: !reduceMotion,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'It’s a Match! 💕',
                      textAlign: TextAlign.center,
                      style: text.headlineSmall?.copyWith(
                        color: palette.emphasis,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'You & ${widget.partnerName} both swiped right!',
                      textAlign: TextAlign.center,
                      style: text.bodyMedium,
                    ),
                    const SizedBox(height: 18),
                    // Matched card preview
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: palette.surfaceSoft,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: palette.cardBorder,
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: palette.cardSurface,
                              border: Border.all(
                                color: palette.cardBorder,
                                width: 1.2,
                              ),
                            ),
                            child: Text(
                              card.emoji,
                              style: const TextStyle(fontSize: 28),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    _PreviewPill(
                                      label:
                                          '${card.category.emoji} ${card.category.filterLabel}',
                                      background: palette.cardSurface,
                                      foreground: palette.emphasis,
                                    ),
                                    if (card.hasVibeTag)
                                      _PreviewPill(
                                        label: card.vibeTag!,
                                        background: palette.accentGlow
                                            .withValues(alpha: 0.55),
                                        foreground: palette.textPrimary,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  card.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: text.titleMedium,
                                ),
                                if (card.hasSubtitle) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    card.subtitle!,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: text.bodySmall,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        Navigator.of(
                          context,
                        ).pop(MatchCelebrationAction.letsDoIt);
                      },
                      icon: const Icon(Icons.favorite_rounded, size: 18),
                      label: const Text("Let's do it!"),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        Navigator.of(
                          context,
                        ).pop(MatchCelebrationAction.keepSwiping);
                      },
                      child: const Text('Keep swiping'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewPill extends StatelessWidget {
  const _PreviewPill({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

enum _BurstShape { heart, dot, pill }

class _BurstParticle {
  const _BurstParticle({
    required this.angle,
    required this.distance,
    required this.size,
    required this.shape,
    required this.colorIndex,
    required this.spin,
  });

  final double angle;
  final double distance;
  final double size;
  final _BurstShape shape;
  final int colorIndex;
  final double spin;
}

class _MatchBurstPainter extends CustomPainter {
  const _MatchBurstPainter({
    required this.progress,
    required this.palette,
  });

  final double progress;
  final DearlyPalette palette;

  // 14 deterministic pastel shapes (strictly <= 16) for 60fps budget rendering.
  static const List<_BurstParticle> _particles = [
    _BurstParticle(
      angle: -2.65,
      distance: 108,
      size: 11,
      shape: _BurstShape.heart,
      colorIndex: 0,
      spin: -0.6,
    ),
    _BurstParticle(
      angle: -2.10,
      distance: 84,
      size: 7,
      shape: _BurstShape.dot,
      colorIndex: 2,
      spin: 0.4,
    ),
    _BurstParticle(
      angle: -1.55,
      distance: 76,
      size: 10,
      shape: _BurstShape.pill,
      colorIndex: 1,
      spin: 1.1,
    ),
    _BurstParticle(
      angle: -1.00,
      distance: 96,
      size: 11,
      shape: _BurstShape.heart,
      colorIndex: 1,
      spin: 0.7,
    ),
    _BurstParticle(
      angle: -0.45,
      distance: 112,
      size: 10,
      shape: _BurstShape.pill,
      colorIndex: 3,
      spin: -1.2,
    ),
    _BurstParticle(
      angle: 0.05,
      distance: 118,
      size: 11,
      shape: _BurstShape.heart,
      colorIndex: 0,
      spin: 0.5,
    ),
    _BurstParticle(
      angle: 0.55,
      distance: 92,
      size: 7,
      shape: _BurstShape.dot,
      colorIndex: 2,
      spin: -0.4,
    ),
    _BurstParticle(
      angle: 1.10,
      distance: 74,
      size: 9,
      shape: _BurstShape.pill,
      colorIndex: 0,
      spin: 1.0,
    ),
    _BurstParticle(
      angle: 1.75,
      distance: 78,
      size: 10,
      shape: _BurstShape.heart,
      colorIndex: 3,
      spin: -0.8,
    ),
    _BurstParticle(
      angle: 2.35,
      distance: 98,
      size: 7,
      shape: _BurstShape.dot,
      colorIndex: 1,
      spin: 0.6,
    ),
    _BurstParticle(
      angle: 2.85,
      distance: 116,
      size: 11,
      shape: _BurstShape.heart,
      colorIndex: 2,
      spin: -0.5,
    ),
    _BurstParticle(
      angle: -3.05,
      distance: 102,
      size: 10,
      shape: _BurstShape.pill,
      colorIndex: 1,
      spin: 1.3,
    ),
    _BurstParticle(
      angle: -0.18,
      distance: 78,
      size: 6.5,
      shape: _BurstShape.dot,
      colorIndex: 3,
      spin: 0.3,
    ),
    _BurstParticle(
      angle: -2.40,
      distance: 72,
      size: 9.5,
      shape: _BurstShape.heart,
      colorIndex: 0,
      spin: 0.9,
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;

    final ease = Curves.easeOutCubic.transform(progress);
    final fadeIn = (progress / 0.14).clamp(0.0, 1.0);
    final fadeOut = (1 - ((progress - 0.58) / 0.42)).clamp(0.0, 1.0);
    final alpha = fadeIn * fadeOut;
    if (alpha <= 0.01) return;

    final colors = <Color>[
      palette.primary,
      palette.primaryDeep,
      palette.accentGlow,
      Color.lerp(palette.primary, palette.accentGlow, 0.5)!,
    ];

    final origin = Offset(size.width / 2, size.height * 0.52);
    final paint = Paint()..style = PaintingStyle.fill;

    for (final p in _particles) {
      final radius = 14 + (p.distance * ease);
      final dx = origin.dx + math.cos(p.angle) * radius;
      final dy =
          origin.dy + math.sin(p.angle) * radius + (14 * progress * progress);
      final baseColor = colors[p.colorIndex % colors.length];
      paint.color = baseColor.withValues(alpha: alpha * 0.92);

      canvas.save();
      canvas.translate(dx, dy);
      canvas.rotate(p.spin * progress * math.pi);

      switch (p.shape) {
        case _BurstShape.dot:
          canvas.drawCircle(Offset.zero, p.size * 0.5, paint);
        case _BurstShape.pill:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset.zero,
                width: p.size,
                height: p.size * 0.48,
              ),
              Radius.circular(p.size * 0.25),
            ),
            paint,
          );
        case _BurstShape.heart:
          _drawMiniHeart(canvas, p.size, paint);
      }

      canvas.restore();
    }
  }

  void _drawMiniHeart(Canvas canvas, double size, Paint paint) {
    final s = size * 0.5;
    final path = Path()
      ..moveTo(0, s * 0.72)
      ..cubicTo(-s * 1.15, s * 0.05, -s * 0.95, -s * 0.92, 0, -s * 0.34)
      ..cubicTo(s * 0.95, -s * 0.92, s * 1.15, s * 0.05, 0, s * 0.72)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _MatchBurstPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.palette != palette;
  }
}
