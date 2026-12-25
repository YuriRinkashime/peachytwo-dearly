import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/cozy_motion.dart';
import '../../domain/decide_models.dart';
import 'tiebreaker_wheel_modal.dart';

abstract final class QuickSpinHelper {
  static const int minOptions = 2;
  static const int maxOptions = 6;
  static const int maxOptionLength = 40;

  /// Trims, drops empty entries, deduplicates case-insensitively, and caps at
  /// [maxOptions].
  static List<String> normalizeOptions(Iterable<String> rawOptions) {
    final seen = <String>{};
    final result = <String>[];
    for (final raw in rawOptions) {
      final clean = raw.trim();
      if (clean.isEmpty) continue;
      final clipped = clean.characters.take(maxOptionLength).toString();
      final key = clipped.toLowerCase();
      if (seen.add(key)) {
        result.add(clipped);
        if (result.length >= maxOptions) break;
      }
    }
    return result;
  }

  static bool canSpin(Iterable<String> rawOptions) =>
      normalizeOptions(rawOptions).length >= minOptions;

  static int pickWinnerIndex(int count, {math.Random? random}) =>
      TiebreakerPicker.pickIndex(count, random: random);
}

/// Quick Spin bottom sheet: enter 2–6 spontaneous options (e.g. Ramen, Burger,
/// Samgyup) and spin the wheel right away without swiping a deck.
class QuickSpinWheelModal extends StatefulWidget {
  const QuickSpinWheelModal({
    super.key,
    this.initialOptions = const [],
    this.random,
  });

  final List<String> initialOptions;
  final math.Random? random;

  static Future<String?> show(
    BuildContext context, {
    List<String> initialOptions = const [],
    math.Random? random,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) =>
          QuickSpinWheelModal(initialOptions: initialOptions, random: random),
    );
  }

  @override
  State<QuickSpinWheelModal> createState() => _QuickSpinWheelModalState();
}

class _QuickSpinWheelModalState extends State<QuickSpinWheelModal>
    with SingleTickerProviderStateMixin {
  late final List<TextEditingController> _controllers;
  TextEditingController? _newChoice;
  late final AnimationController _animController;
  Animation<double>? _angleAnim;
  double _currentAngle = 0;
  bool _spinning = false;
  List<String> _wheelOptions = const [];
  String? _winner;
  int _lastTickSlice = -1;

  static const _hints = [
    'e.g. Ramen',
    'e.g. Burger',
    'e.g. Samgyup',
    'e.g. Sushi',
    'e.g. Pizza',
    'e.g. Boba & Dessert',
  ];

  @override
  void initState() {
    super.initState();
    final initial = widget.initialOptions;
    final count = initial.length.clamp(
      QuickSpinHelper.minOptions,
      QuickSpinHelper.maxOptions,
    );
    _controllers = List.generate(
      count,
      (i) => TextEditingController(text: i < initial.length ? initial[i] : ''),
    );
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1350),
    );
    _animController.addListener(_onSpinTick);
    _animController.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        if (context.ultraMotion) context.impactFeedback(strong: true);
        setState(() => _spinning = false);
      }
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> get _currentNormalized =>
      QuickSpinHelper.normalizeOptions(_controllers.map((c) => c.text));

  void _addOptionField() {
    if (_controllers.length >= QuickSpinHelper.maxOptions) return;
    context.selectionFeedback();
    setState(() {
      _newChoice = TextEditingController();
      _controllers.add(_newChoice!);
    });
  }

  void _removeOptionField(int index) {
    if (_controllers.length <= QuickSpinHelper.minOptions) return;
    context.selectionFeedback();
    late final TextEditingController removed;
    setState(() => removed = _controllers.removeAt(index));
    // Let the outgoing TextField detach its listeners first.
    WidgetsBinding.instance.addPostFrameCallback((_) => removed.dispose());
  }

  void _onSpinTick() {
    if (!context.ultraMotion) return;
    if (!_spinning || _wheelOptions.isEmpty) return;
    final angle = _angleAnim?.value ?? _currentAngle;
    final sweep = (2 * math.pi) / _wheelOptions.length;
    final norm = ((-angle) % (2 * math.pi) + (2 * math.pi)) % (2 * math.pi);
    final idx = (norm / sweep).floor() % _wheelOptions.length;
    if (idx != _lastTickSlice) {
      _lastTickSlice = idx;
      context.selectionFeedback();
    }
  }

  void _spin() {
    if (_spinning) return;
    FocusScope.of(context).unfocus();
    _newChoice = null;
    final options = _currentNormalized;
    if (options.length < QuickSpinHelper.minOptions) return;

    final pickedIdx = QuickSpinHelper.pickWinnerIndex(
      options.length,
      random: widget.random,
    );
    final chosen = options[pickedIdx];
    final sweep = (2 * math.pi) / options.length;
    final sliceCenter = (pickedIdx + 0.5) * sweep;
    final desiredMod = (2 * math.pi - sliceCenter) % (2 * math.pi);
    final currentMod = _currentAngle % (2 * math.pi);
    var delta = desiredMod - currentMod;
    if (delta <= 0) delta += 2 * math.pi;

    final reduceMotion = context.reduceMotion;
    final fullSpins = reduceMotion ? 0 : 3;
    final targetAngle = _currentAngle + (fullSpins * 2 * math.pi) + delta;

    context.impactFeedback();

    if (reduceMotion) {
      setState(() {
        _wheelOptions = options;
        _currentAngle = targetAngle;
        _angleAnim = AlwaysStoppedAnimation(targetAngle);
        _winner = chosen;
        _spinning = false;
      });
      return;
    }

    _lastTickSlice = -1;
    _angleAnim = Tween<double>(
      begin: _currentAngle,
      end: targetAngle,
    ).animate(_animController.drive(CurveTween(curve: Curves.easeOutCubic)));
    setState(() {
      _wheelOptions = options;
      _winner = chosen;
      _spinning = true;
      _currentAngle = targetAngle;
    });
    _animController
      ..reset()
      ..forward();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final validOptions = _currentNormalized;
    final canSpin = validOptions.length >= QuickSpinHelper.minOptions;
    final editing = _winner == null;
    final displaySlices = editing ? validOptions : _wheelOptions;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, bottomInset + 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                key: ValueKey(editing),
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Quick Spin',
                      textAlign: TextAlign.center,
                      style: text.headlineSmall,
                    ),
                    const SizedBox(height: 4),
                    if (editing) ...[
                      Text(
                        'Add 2–6 choices. Each gets one slice.',
                        textAlign: TextAlign.center,
                        style: text.bodySmall,
                      ),
                      const SizedBox(height: 16),
                      for (var i = 0; i < _controllers.length; i++) ...[
                        if (i > 0) const SizedBox(height: 8),
                        Row(
                          key: ObjectKey(_controllers[i]),
                          children: [
                            Expanded(
                              child: TextField(
                                autofocus: _controllers[i] == _newChoice,
                                controller: _controllers[i],
                                maxLength: QuickSpinHelper.maxOptionLength,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                textInputAction: i == _controllers.length - 1
                                    ? TextInputAction.done
                                    : TextInputAction.next,
                                onChanged: (_) => setState(() {}),
                                onSubmitted: i == _controllers.length - 1
                                    ? (_) => _spin()
                                    : null,
                                decoration: InputDecoration(
                                  labelText: 'Option ${i + 1}',
                                  hintText: _hints[i % _hints.length],
                                  prefixIcon: Icon(
                                    Icons.favorite_rounded,
                                    size: 17,
                                    color: palette.primaryDeep,
                                  ),
                                  counterText: '',
                                ),
                              ),
                            ),
                            if (_controllers.length >
                                QuickSpinHelper.minOptions) ...[
                              const SizedBox(width: 6),
                              IconButton(
                                tooltip: 'Remove option',
                                onPressed: () => _removeOptionField(i),
                                icon: Icon(
                                  Icons.remove_circle_outline_rounded,
                                  color: palette.textSecondary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                      if (_controllers.length < QuickSpinHelper.maxOptions) ...[
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: _addOptionField,
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: Text(
                              'Add option (${_controllers.length}/${QuickSpinHelper.maxOptions})',
                            ),
                          ),
                        ),
                      ],
                    ],
                    if (displaySlices.length >= QuickSpinHelper.minOptions &&
                        (!editing || bottomInset == 0)) ...[
                      const SizedBox(height: 12),
                      Center(
                        child: SizedBox(
                          width: 210,
                          height: 226,
                          child: Stack(
                            alignment: Alignment.bottomCenter,
                            children: [
                              SizedBox(
                                width: 204,
                                height: 204,
                                child: RepaintBoundary(
                                  child: AnimatedBuilder(
                                    animation: _animController,
                                    builder: (_, child) => Transform.rotate(
                                      angle: _angleAnim?.value ?? _currentAngle,
                                      child: child,
                                    ),
                                    child: RepaintBoundary(
                                      child: CustomPaint(
                                        size: const Size.square(204),
                                        painter: _QuickWheelPainter(
                                          options: displaySlices,
                                          palette: palette,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: 77,
                                child: Container(
                                  width: 50,
                                  height: 50,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: palette.cardSurface,
                                    border: Border.all(
                                      color: palette.primary,
                                      width: 2.4,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.favorite_rounded,
                                    color: palette.primaryDeep,
                                    size: 24,
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 0,
                                child: Icon(
                                  Icons.arrow_drop_down_rounded,
                                  size: 32,
                                  color: palette.primaryDeep,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    if (!editing && !_spinning) ...[
                      const SizedBox(height: 14),
                      CozyEntrance(
                        child: Semantics(
                          liveRegion: true,
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: palette.surfaceSoft,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: palette.primary,
                                width: 1.5,
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  'QUICK SPIN WINNER ✨',
                                  style: text.labelSmall?.copyWith(
                                    color: palette.emphasis,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.9,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _winner!,
                                  textAlign: TextAlign.center,
                                  style: text.titleLarge,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => setState(() {
                          _winner = null;
                          _angleAnim = null;
                          _currentAngle = 0;
                        }),
                        icon: const Icon(Icons.edit_rounded, size: 17),
                        label: const Text('Edit choices'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (!editing && !_spinning)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _spin,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 14,
                        ),
                      ),
                      child: const Text('Spin Again'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop(_winner),
                      child: const Text('Let’s Go!'),
                    ),
                  ),
                ],
              )
            else
              CozyPressScale(
                enabled: canSpin && !_spinning,
                child: FilledButton.icon(
                  onPressed: (canSpin && !_spinning) ? _spin : null,
                  icon: const Icon(Icons.bolt_rounded, size: 20),
                  label: Text(
                    _spinning
                        ? 'Spinning…'
                        : canSpin
                        ? 'Spin (${validOptions.length} options)'
                        : 'Enter at least 2 options',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _QuickWheelPainter extends CustomPainter {
  const _QuickWheelPainter({required this.options, required this.palette});

  final List<String> options;
  final DearlyPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 4;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final colors = TiebreakerWheelModal.sliceColorsFor(palette);
    final count = math.max(options.length, 1);
    final sweep = (2 * math.pi) / count;
    final border = Paint()
      ..style = PaintingStyle.stroke
      ..color = palette.cardBorder
      ..strokeWidth = 1.5;

    for (var i = 0; i < options.length; i++) {
      final start = -math.pi / 2 + (i * sweep);
      canvas.drawArc(
        rect,
        start,
        sweep,
        true,
        Paint()
          ..style = PaintingStyle.fill
          ..color = TiebreakerWheelModal.sliceColorAt(
            i,
            options.length,
            colors,
          ),
      );
      canvas.drawArc(rect, start, sweep, true, border);

      final mid = start + sweep / 2;
      final labelPos = Offset(
        center.dx + radius * 0.62 * math.cos(mid),
        center.dy + radius * 0.62 * math.sin(mid),
      );
      final tp = TextPainter(
        text: TextSpan(
          text: options[i],
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: palette.textPrimary,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: count > 4 ? 44 : 58);
      tp.paint(canvas, labelPos - Offset(tp.width / 2, tp.height / 2));
      tp.dispose();
    }

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = palette.primary
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(covariant _QuickWheelPainter oldDelegate) =>
      oldDelegate.options != options || oldDelegate.palette != palette;
}
