import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../domain/decide_models.dart';

class TiebreakerWheelModal extends StatefulWidget {
  const TiebreakerWheelModal({
    super.key,
    required this.activeMatches,
    this.random,
  });

  final List<DecideMatchEntry> activeMatches;
  final math.Random? random;

  static Future<DecideMatchEntry?> show(
    BuildContext context, {
    required List<DecideMatchEntry> activeMatches,
    math.Random? random,
  }) {
    return showModalBottomSheet<DecideMatchEntry>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) =>
          TiebreakerWheelModal(activeMatches: activeMatches, random: random),
    );
  }

  /// Five harmonized pastel wedge colors tailored for every Dearly theme
  /// (`strawberry_milk`, `matcha_cream`, `midnight_lavender`, `warm_peach`).
  static List<Color> sliceColorsFor(DearlyPalette palette) {
    final isDark = palette.brightness == Brightness.dark;
    if (isDark) {
      return [
        palette.surfaceSoft,
        palette.cardSurface,
        Color.lerp(palette.cardSurface, palette.accentGlow, 0.65)!,
        Color.lerp(palette.surfaceSoft, palette.primary, 0.28)!,
        Color.lerp(palette.cardSurface, palette.primaryDeep, 0.22)!,
      ];
    }
    return [
      palette.surfaceSoft,
      palette.cardSurface,
      Color.lerp(palette.accentGlow, palette.cardSurface, 0.35)!,
      Color.lerp(palette.primary, palette.cardSurface, 0.62)!,
      Color.lerp(palette.surfaceSoft, palette.accentGlow, 0.50)!,
    ];
  }

  /// Picks a wedge color at [index] among [total] slices while avoiding a seam
  /// collision between slice `total - 1` and slice `0`.
  static Color sliceColorAt(int index, int total, List<Color> colors) {
    final base = index % colors.length;
    if (total > 1 && index == total - 1 && base == 0) {
      return colors[colors.length ~/ 2];
    }
    return colors[base];
  }

  @override
  State<TiebreakerWheelModal> createState() => _TiebreakerWheelModalState();
}

class _TiebreakerWheelModalState extends State<TiebreakerWheelModal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<DecideMatchEntry> _wheelEntries;
  Animation<double>? _angleAnimation;
  double _currentAngle = 0;
  DecideMatchEntry? _winner;
  bool _spinning = false;
  int _lastTickSliceIndex = -1;
  int _revealGeneration = 0;

  @override
  void initState() {
    super.initState();
    _wheelEntries = TiebreakerPicker.sampleWheelEntries(
      widget.activeMatches,
      maxSlices: TiebreakerPicker.maxWheelSlices,
      random: widget.random,
    );
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    _controller.addListener(_handleSpinTick);
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        if (context.ultraMotion) context.impactFeedback(strong: true);
        setState(() {
          _spinning = false;
          _revealGeneration++;
        });
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleSpinTick() {
    if (!context.ultraMotion) return;
    if (!_spinning || _wheelEntries.isEmpty) return;
    final angle = _angleAnimation?.value ?? _currentAngle;
    final sliceSweep = (2 * math.pi) / _wheelEntries.length;
    final normalized =
        ((-angle) % (2 * math.pi) + (2 * math.pi)) % (2 * math.pi);
    final sliceIndex = (normalized / sliceSweep).floor() % _wheelEntries.length;
    if (sliceIndex != _lastTickSliceIndex) {
      _lastTickSliceIndex = sliceIndex;
      context.selectionFeedback();
    }
  }

  void _spin() {
    if (_spinning || _wheelEntries.isEmpty) return;

    final entries = _wheelEntries;
    final pickedIndex = TiebreakerPicker.pickIndex(
      entries.length,
      random: widget.random,
    );
    final chosen = entries[pickedIndex];

    final sliceSweep = (2 * math.pi) / entries.length;
    // Slice i spans [i * sliceSweep, (i + 1) * sliceSweep] starting from -pi/2
    // (12 o'clock). Rotating clockwise by `desiredMod` centers the chosen slice
    // right beneath the top pointer.
    final sliceCenterOffset = (pickedIndex + 0.5) * sliceSweep;
    final desiredMod = (2 * math.pi - sliceCenterOffset) % (2 * math.pi);
    final currentMod = _currentAngle % (2 * math.pi);
    var delta = desiredMod - currentMod;
    if (delta <= 0) delta += 2 * math.pi;

    final reduceMotion = context.reduceMotion;
    final fullSpins = reduceMotion ? 0 : 5;
    final targetAngle = _currentAngle + (fullSpins * 2 * math.pi) + delta;

    context.impactFeedback();

    if (reduceMotion) {
      setState(() {
        _currentAngle = targetAngle;
        _angleAnimation = AlwaysStoppedAnimation(targetAngle);
        _winner = chosen;
        _spinning = false;
        _revealGeneration++;
      });
      return;
    }

    _lastTickSliceIndex = -1;
    _angleAnimation = Tween<double>(
      begin: _currentAngle,
      end: targetAngle,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

    setState(() {
      _winner = chosen;
      _spinning = true;
      _currentAngle = targetAngle;
    });

    _controller
      ..reset()
      ..forward();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final reduceMotion = context.reduceMotion;
    final entries = _wheelEntries;
    final isSampled = widget.activeMatches.length > entries.length;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Tiebreaker Wheel',
                textAlign: TextAlign.center,
                style: text.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                isSampled
                    ? 'Sampled ${entries.length} of ${widget.activeMatches.length} active matches — let fate pick!'
                    : 'Can’t decide between your ${entries.length} matches? Let fate pick!',
                textAlign: TextAlign.center,
                style: text.bodySmall,
              ),
              const SizedBox(height: 20),
              Center(
                child: SizedBox(
                  width: 256,
                  height: 274,
                  child: Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      // GPU-composited rotating wheel inside RepaintBoundary.
                      SizedBox(
                        width: 248,
                        height: 248,
                        child: RepaintBoundary(
                          child: AnimatedBuilder(
                            animation: _controller,
                            builder: (context, child) {
                              final angle =
                                  _angleAnimation?.value ?? _currentAngle;
                              return Transform.rotate(
                                angle: angle,
                                child: child,
                              );
                            },
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: _PastelWheelPainter(
                                  entries: entries,
                                  palette: palette,
                                ),
                                size: const Size.square(248),
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Center hub badge
                      Positioned(
                        bottom: 95,
                        child: Container(
                          width: 58,
                          height: 58,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: palette.cardSurface,
                            border: Border.all(
                              color: palette.primary,
                              width: 2.6,
                            ),
                          ),
                          child: Text(
                            _winner != null && !_spinning
                                ? _winner!.card.emoji
                                : '✨',
                            style: const TextStyle(fontSize: 24),
                          ),
                        ),
                      ),
                      // Top 12-o'clock pastel pointer pin
                      Positioned(
                        top: 0,
                        child: RepaintBoundary(
                          child: CustomPaint(
                            size: const Size(26, 24),
                            painter: _WheelPointerPainter(
                              fillColor: palette.primaryDeep,
                              strokeColor: palette.cardSurface,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              if (_winner != null && !_spinning) ...[
                _WinnerRevealCard(
                  key: ValueKey('winner-${_winner!.id}-$_revealGeneration'),
                  entry: _winner!,
                  reduceMotion: reduceMotion,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _spin,
                        child: const Text('Spin Again'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: () {
                          context.selectionFeedback();
                          Navigator.of(context).pop(_winner);
                        },
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 14,
                          ),
                        ),
                        child: const Text('Pick This One!'),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                FilledButton.icon(
                  onPressed: _spinning ? null : _spin,
                  icon: const Icon(Icons.casino_rounded, size: 20),
                  label: Text(_spinning ? 'Spinning…' : 'Spin the Wheel'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _WinnerRevealCard extends StatelessWidget {
  const _WinnerRevealCard({
    super.key,
    required this.entry,
    required this.reduceMotion,
  });

  final DecideMatchEntry entry;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final card = entry.card;

    final content = Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.surfaceSoft,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: palette.primary, width: 1.6),
      ),
      child: Column(
        children: [
          Text(
            'TONIGHT’S PICK ✨',
            style: text.labelSmall?.copyWith(
              color: palette.emphasis,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.9,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${card.emoji} ${card.title}',
            textAlign: TextAlign.center,
            style: text.titleLarge,
          ),
          if (card.hasSubtitle) ...[
            const SizedBox(height: 4),
            Text(
              card.subtitle!,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.bodySmall,
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: palette.cardSurface,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${card.category.emoji} ${card.category.filterLabel}',
                  style: text.labelSmall?.copyWith(
                    color: palette.emphasis,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (card.hasVibeTag)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: palette.accentGlow.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    card.vibeTag!,
                    style: text.labelSmall?.copyWith(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );

    if (reduceMotion) return content;

    return RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 340),
        curve: context.motionCurve,
        child: content,
        builder: (context, value, child) {
          final scale = 0.86 + (0.14 * value);
          final opacity = value.clamp(0.0, 1.0);
          return Opacity(
            opacity: opacity,
            child: Transform.scale(scale: scale, child: child),
          );
        },
      ),
    );
  }
}

class _PastelWheelPainter extends CustomPainter {
  _PastelWheelPainter({required this.entries, required this.palette});

  final List<DecideMatchEntry> entries;
  final DearlyPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 5;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final sliceColors = TiebreakerWheelModal.sliceColorsFor(palette);
    final count = math.max(entries.length, 1);
    final sliceSweep = (2 * math.pi) / count;
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..color = palette.cardBorder
      ..strokeWidth = 1.6;
    final pegFillPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = palette.cardSurface;
    final pegBorderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..color = palette.primaryDeep
      ..strokeWidth = 1.2;

    final emojiFontSize = switch (entries.length) {
      <= 6 => 24.0,
      <= 9 => 20.0,
      _ => 17.0,
    };

    for (var i = 0; i < entries.length; i++) {
      final startAngle = -math.pi / 2 + (i * sliceSweep);
      final fillPaint = Paint()
        ..style = PaintingStyle.fill
        ..color = TiebreakerWheelModal.sliceColorAt(
          i,
          entries.length,
          sliceColors,
        );

      canvas.drawArc(rect, startAngle, sliceSweep, true, fillPaint);
      canvas.drawArc(rect, startAngle, sliceSweep, true, borderPaint);

      // Draw emoji cleanly near the outer third of each wedge.
      final midAngle = startAngle + sliceSweep / 2;
      final emojiRadius = radius * 0.66;
      final emojiOffset = Offset(
        center.dx + emojiRadius * math.cos(midAngle),
        center.dy + emojiRadius * math.sin(midAngle),
      );

      final textPainter = TextPainter(
        text: TextSpan(
          text: entries[i].card.emoji,
          style: TextStyle(fontSize: emojiFontSize),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      textPainter.paint(
        canvas,
        emojiOffset - Offset(textPainter.width / 2, textPainter.height / 2),
      );
      textPainter.dispose();
    }

    // Outer pastel rim
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = palette.primary
        ..strokeWidth = 3.2,
    );

    // Subtle decorative rim pegs at each slice boundary (<= 12 pegs).
    for (var i = 0; i < entries.length; i++) {
      final angle = -math.pi / 2 + (i * sliceSweep);
      final pegOffset = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      canvas.drawCircle(pegOffset, 3.2, pegFillPaint);
      canvas.drawCircle(pegOffset, 3.2, pegBorderPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _PastelWheelPainter oldDelegate) {
    return oldDelegate.entries != entries || oldDelegate.palette != palette;
  }
}

class _WheelPointerPainter extends CustomPainter {
  _WheelPointerPainter({required this.fillColor, required this.strokeColor});

  final Color fillColor;
  final Color strokeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w / 2, h)
      ..quadraticBezierTo(w * 0.12, h * 0.55, w * 0.12, h * 0.28)
      ..arcToPoint(
        Offset(w * 0.88, h * 0.28),
        radius: Radius.circular(w * 0.38),
      )
      ..quadraticBezierTo(w * 0.88, h * 0.55, w / 2, h)
      ..close();

    canvas.drawPath(path, Paint()..color = fillColor);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = strokeColor,
    );
  }

  @override
  bool shouldRepaint(covariant _WheelPointerPainter oldDelegate) {
    return oldDelegate.fillColor != fillColor ||
        oldDelegate.strokeColor != strokeColor;
  }
}
