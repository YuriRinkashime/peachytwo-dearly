import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/dearly_icons.dart';
import '../../../../core/widgets/cozy_motion.dart';
import '../../domain/pet_models.dart';
import 'couple_pet_illustration.dart';

/// Default duration of a Catch the Peach round in seconds.
const int kPetMinigameDurationSeconds = 15;

/// Server-validated maximum score accepted by `complete_pet_minigame`.
const int kPetMinigameMaxScore = 100;

enum CatchPeachItemKind {
  peach(emoji: '🍑', points: 1, label: 'Peach'),
  heart(emoji: '💕', points: 1, label: 'Cozy Heart'),
  goldenPeach(emoji: '✨🍑', points: 3, label: 'Golden Peach');

  const CatchPeachItemKind({
    required this.emoji,
    required this.points,
    required this.label,
  });

  final String emoji;
  final int points;
  final String label;
}

class CatchPeachItem {
  CatchPeachItem({
    required this.id,
    required this.kind,
    required this.xFraction,
    required this.yFraction,
    required this.speedPerSecond,
    required this.swayPhase,
    required this.swayAmplitude,
  });

  final int id;
  final CatchPeachItemKind kind;

  /// Horizontal anchor in `[0.12, 0.88]` of arena width.
  final double xFraction;

  /// Vertical position in `[-0.12, 1.08]` of arena height.
  double yFraction;

  /// Downward speed in arena-heights per second.
  final double speedPerSecond;

  /// Horizontal sway phase and amplitude for cozy gentle drifting.
  double swayPhase;
  final double swayAmplitude;

  double currentXFraction() =>
      (xFraction + math.sin(swayPhase) * swayAmplitude).clamp(0.08, 0.92);
}

class CatchPeachScorePop {
  CatchPeachScorePop({
    required this.id,
    required this.xFraction,
    required this.yFraction,
    required this.points,
    required this.ageSeconds,
  });

  final int id;
  final double xFraction;
  final double yFraction;
  final int points;
  double ageSeconds;
}

/// Pure scoring helper for Catch the Peach so unit tests can assert point math.
abstract final class CatchPeachRules {
  static int applyCatch(int currentScore, CatchPeachItemKind kind) {
    return (currentScore + kind.points).clamp(0, kPetMinigameMaxScore);
  }

  /// Picks an item kind from a uniform `[0, 1)` roll:
  /// ~18% golden peach (+3), ~27% cozy heart (+1), ~55% pastel peach (+1).
  static CatchPeachItemKind rollItemKind(double roll) {
    if (roll < 0.18) return CatchPeachItemKind.goldenPeach;
    if (roll < 0.45) return CatchPeachItemKind.heart;
    return CatchPeachItemKind.peach;
  }
}

enum _MinigamePhase { ready, playing, submitting, finished }

class PetMinigameSheet extends StatefulWidget {
  const PetMinigameSheet({
    super.key,
    required this.pet,
    required this.onSubmitScore,
    this.durationSeconds = kPetMinigameDurationSeconds,
    this.nowProvider,
  });

  final CouplePet pet;
  final Future<PetMinigameResult> Function(int score) onSubmitScore;
  final int durationSeconds;
  final DateTime Function()? nowProvider;

  static Future<PetMinigameResult?> show(
    BuildContext context, {
    required CouplePet pet,
    required Future<PetMinigameResult> Function(int score) onSubmitScore,
    int durationSeconds = kPetMinigameDurationSeconds,
    DateTime Function()? nowProvider,
  }) {
    return showModalBottomSheet<PetMinigameResult>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useSafeArea: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => PetMinigameSheet(
        pet: pet,
        onSubmitScore: onSubmitScore,
        durationSeconds: durationSeconds,
        nowProvider: nowProvider,
      ),
    );
  }

  @override
  State<PetMinigameSheet> createState() => _PetMinigameSheetState();
}

class _PetMinigameSheetState extends State<PetMinigameSheet>
    with SingleTickerProviderStateMixin {
  final math.Random _rng = math.Random();
  late final Ticker _ticker;
  final _frame = ValueNotifier<double>(0);
  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = context.reduceMotion;
    if (_reduced) _pops.clear();
  }

  Timer? _cooldownTimer;

  _MinigamePhase _phase = _MinigamePhase.ready;
  int _score = 0;
  int _caughtCount = 0;
  int _goldenCaught = 0;
  double _elapsedSeconds = 0;
  Duration? _lastTick;
  double _spawnAccumulator = 0;
  int _nextId = 1;
  (int, PetCareAction)? _petReaction;

  final List<CatchPeachItem> _items = [];
  final List<CatchPeachScorePop> _pops = [];

  PetMinigameResult? _result;
  String? _errorMessage;

  DateTime _now() => (widget.nowProvider ?? DateTime.now)();

  int get _cooldownRemaining =>
      CouplePetMath.remainingMinigameCooldownSeconds(widget.pet, now: _now());

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    if (_cooldownRemaining > 0) {
      _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        if (_cooldownRemaining <= 0) {
          _cooldownTimer?.cancel();
          _cooldownTimer = null;
        }
        setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    _cooldownTimer?.cancel();
    super.dispose();
  }

  void _startGame() {
    if (_cooldownRemaining > 0) return;
    context.impactFeedback();
    setState(() {
      _phase = _MinigamePhase.playing;
      _score = 0;
      _caughtCount = 0;
      _goldenCaught = 0;
      _elapsedSeconds = 0;
      _spawnAccumulator = 0;
      _lastTick = null;
      _result = null;
      _errorMessage = null;
      _items.clear();
      _pops.clear();
      // Spawn two friendly peaches right away so the screen feels immediately alive.
      _spawnItem(initialY: 0.04);
      _spawnItem(initialY: 0.22);
    });
    if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  void _spawnItem({double initialY = -0.06}) {
    if (_items.length >= 9) return;
    final kind = CatchPeachRules.rollItemKind(_rng.nextDouble());
    final speed = kind == CatchPeachItemKind.goldenPeach
        ? 0.34 + _rng.nextDouble() * 0.12
        : 0.23 + _rng.nextDouble() * 0.11;
    _items.add(
      CatchPeachItem(
        id: _nextId++,
        kind: kind,
        xFraction: 0.14 + _rng.nextDouble() * 0.72,
        yFraction: initialY,
        speedPerSecond: speed,
        swayPhase: _rng.nextDouble() * math.pi * 2,
        swayAmplitude: 0.03 + _rng.nextDouble() * 0.04,
      ),
    );
  }

  void _onTick(Duration elapsed) {
    if (_phase != _MinigamePhase.playing) return;
    final prev = _lastTick;
    _lastTick = elapsed;
    if (prev == null) return;

    final dt = ((elapsed - prev).inMicroseconds / 1000000.0).clamp(0.0, 0.05);
    final second = _elapsedSeconds.floor();
    final count = _items.length;
    final pops = _pops.length;
    final nextId = _nextId;
    _elapsedSeconds += dt;
    _spawnAccumulator += dt;

    // Gentle steady cadence (~0.52s between spawns) for cozy tapping flow.
    while (_spawnAccumulator >= 0.52) {
      _spawnAccumulator -= 0.52;
      _spawnItem();
    }

    for (final item in _items) {
      item.yFraction += item.speedPerSecond * dt;
      item.swayPhase += dt * 2.2;
    }
    _items.removeWhere((item) => item.yFraction > 0.92);

    for (final pop in _pops) {
      pop.ageSeconds += dt;
    }
    _pops.removeWhere((pop) => pop.ageSeconds >= 0.65);

    if (_elapsedSeconds >= widget.durationSeconds) {
      _ticker.stop();
      _elapsedSeconds = widget.durationSeconds.toDouble();
      _items.clear();
      unawaited(_finishAndSubmit());
    }

    if (!_reduced) _frame.value = _elapsedSeconds;
    if (mounted &&
        (second != _elapsedSeconds.floor() ||
            count != _items.length ||
            pops != _pops.length ||
            nextId != _nextId)) {
      setState(() {});
    }
  }

  void _catchItem(CatchPeachItem item) {
    if (_phase != _MinigamePhase.playing) return;
    if (!_items.contains(item)) return;
    final isGolden = item.kind == CatchPeachItemKind.goldenPeach;
    if (isGolden) {
      context.impactFeedback(strong: true);
    } else {
      context.selectionFeedback();
    }

    setState(() {
      _items.removeWhere((e) => e.id == item.id);
      _score = CatchPeachRules.applyCatch(_score, item.kind);
      _caughtCount++;
      if (isGolden) _goldenCaught++;
      _petReaction = ((_petReaction?.$1 ?? 0) + 1, PetCareAction.play);
      if (!_reduced) {
        _pops.add(
          CatchPeachScorePop(
            id: item.id,
            xFraction: item.currentXFraction(),
            yFraction: item.yFraction.clamp(0.08, 0.82),
            points: item.kind.points,
            ageSeconds: 0,
          ),
        );
      }
    });
  }

  Future<void> _finishAndSubmit() async {
    if (!mounted) return;
    setState(() {
      _phase = _MinigamePhase.submitting;
      _errorMessage = null;
    });
    try {
      final result = await widget.onSubmitScore(_score);
      if (!mounted) return;
      context.impactFeedback(strong: true);
      setState(() {
        _result = result;
        _phase = _MinigamePhase.finished;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            'Scored $_score, but couldn’t save rewards right now. Try again in a moment!';
        _phase = _MinigamePhase.finished;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final cooldown = _cooldownRemaining;
    final timeLeft = (widget.durationSeconds - _elapsedSeconds).clamp(
      0.0,
      widget.durationSeconds.toDouble(),
    );

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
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
                      Text('Catch the Peach 🍑', style: text.titleLarge),
                      const SizedBox(height: 2),
                      Text(
                        'Play with ${widget.pet.name} to earn XP & Peach Treats!',
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surfaceSoft,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: palette.cardBorder),
                  ),
                  child: Text(
                    'Best: ${math.max(widget.pet.minigameHighScore, _score)}',
                    style: text.labelMedium?.copyWith(
                      color: palette.emphasis,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (_phase == _MinigamePhase.playing) ...[
              Row(
                children: [
                  Container(
                    key: const ValueKey('pet-minigame-score'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surfaceSoft,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: palette.primary),
                    ),
                    child: Text(
                      'Score: $_score',
                      style: text.titleSmall?.copyWith(
                        color: palette.emphasis,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Icon(Icons.timer_outlined, size: 18, color: palette.emphasis),
                  const SizedBox(width: 4),
                  Text(
                    '${timeLeft.ceil()}s',
                    style: text.titleSmall?.copyWith(
                      color: palette.emphasis,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              RepaintBoundary(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: ColoredBox(
                    color: palette.surfaceSoft,
                    child: ValueListenableBuilder<double>(
                      valueListenable: _frame,
                      child: ColoredBox(
                        color: palette.primaryDeep,
                        child: const SizedBox(
                          width: double.infinity,
                          height: 7,
                        ),
                      ),
                      builder: (_, elapsed, bar) => Transform.scale(
                        alignment: Alignment.centerLeft,
                        scaleX:
                            1 -
                            (_reduced ? _elapsedSeconds.floor() : elapsed) /
                                widget.durationSeconds,
                        scaleY: 1,
                        child: bar,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            // Cozy Game Arena
            RepaintBoundary(
              child: Container(
                height: 310,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: palette.surfaceSoft,
                  gradient: _reduced
                      ? null
                      : LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            palette.surfaceSoft,
                            Color.lerp(
                              palette.cardSurface,
                              palette.accentGlow,
                              0.35,
                            )!,
                          ],
                        ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: palette.cardBorder, width: 1.4),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final w = constraints.maxWidth;
                    final h = constraints.maxHeight;
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        // Pet cheering from the bottom of the arena
                        Align(
                          alignment: const Alignment(0, 0.95),
                          child: IgnorePointer(
                            child: CouplePetIllustration(
                              species: widget.pet.species,
                              stage: widget.pet.stage,
                              accessory: widget.pet.accessory,
                              size: 102,
                              reaction: _petReaction,
                            ),
                          ),
                        ),
                        if (_phase == _MinigamePhase.playing) ...[
                          for (final item in _items)
                            RepaintBoundary(
                              key: ValueKey(item.id),
                              child: ValueListenableBuilder<double>(
                                valueListenable: _frame,
                                child: Align(
                                  alignment: Alignment.topLeft,
                                  child: RepaintBoundary(
                                    key: ValueKey('minigame-item-${item.id}'),
                                    child: _FallingCatchToken(
                                      item: item,
                                      onTap: () => _catchItem(item),
                                    ),
                                  ),
                                ),
                                builder: (_, _, token) {
                                  // Reduced motion uses stationary targets on a 3x3 board.
                                  final slot = (item.id - 1) % 9;
                                  final x = _reduced
                                      ? (slot % 3 + .5) / 3
                                      : item.currentXFraction();
                                  final y = _reduced
                                      ? (slot ~/ 3 + .5) / 3
                                      : item.yFraction;
                                  return Transform.translate(
                                    offset: Offset(
                                      (w * x - 30).clamp(0, w - 60),
                                      h * y - 30,
                                    ),
                                    child: token,
                                  );
                                },
                              ),
                            ),
                          if (!_reduced)
                            for (final pop in _pops)
                              IgnorePointer(
                                key: ValueKey('pop-${pop.id}'),
                                child: RepaintBoundary(
                                  child: ValueListenableBuilder<double>(
                                    valueListenable: _frame,
                                    child: Align(
                                      alignment: Alignment.topLeft,
                                      child: RepaintBoundary(
                                        child: Text(
                                          '+${pop.points}',
                                          style: text.titleLarge?.copyWith(
                                            color: palette.emphasis,
                                          ),
                                        ),
                                      ),
                                    ),
                                    builder: (_, _, label) =>
                                        Transform.translate(
                                          offset: Offset(
                                            pop.xFraction * w - 12,
                                            pop.yFraction * h -
                                                24 -
                                                pop.ageSeconds * 46,
                                          ),
                                          child: Opacity(
                                            opacity: (1 - pop.ageSeconds / .65)
                                                .clamp(0, 1),
                                            child: label,
                                          ),
                                        ),
                                  ),
                                ),
                              ),
                        ],
                        // Ready overlay
                        if (_phase == _MinigamePhase.ready)
                          Positioned(
                            top: 16,
                            left: 16,
                            right: 16,
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: palette.cardSurface.withValues(
                                  alpha: 0.92,
                                ),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: palette.cardBorder),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    cooldown > 0
                                        ? '${widget.pet.name} is catching their breath!'
                                        : 'Tap peaches and hearts for ${widget.durationSeconds}s!',
                                    style: text.titleMedium,
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    cooldown > 0
                                        ? 'Play again for rewards in ${CouplePetMath.formatCooldown(cooldown)} ⏳'
                                        : 'Peach or heart +1 · Gold ring +3\nScore 15+ for +2 Peach Treats!',
                                    style: text.bodySmall,
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        // Submitting overlay
                        if (_phase == _MinigamePhase.submitting)
                          Positioned.fill(
                            child: ColoredBox(
                              color: palette.cardSurface.withValues(
                                alpha: 0.72,
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const DearlyIcon(DearlyGlyph.jar, size: 34),
                                    const SizedBox(height: 10),
                                    Text(
                                      'Counting your peaches…',
                                      style: text.titleSmall,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        // Finished overlay
                        if (_phase == _MinigamePhase.finished)
                          Positioned(
                            top: 14,
                            left: 14,
                            right: 14,
                            child: CozyEntrance(
                              child: Container(
                                key: const ValueKey('pet-minigame-summary'),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: palette.cardSurface.withValues(
                                    alpha: 0.95,
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: palette.primary,
                                    width: 1.4,
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _result?.isNewHighScore == true
                                          ? 'New High Score: $_score! 🎉'
                                          : 'Sweet Catch! Score: $_score 🍑',
                                      style: text.titleLarge,
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _errorMessage ??
                                          (_result?.ok == true
                                              ? 'Caught $_caughtCount treats${_goldenCaught > 0 ? ' ($_goldenCaught golden!)' : ''}'
                                              : _result?.reason == 'cooldown'
                                              ? 'Cooldown active — ready again in ${CouplePetMath.formatCooldown(_result?.retryAfterSeconds ?? 0)}'
                                              : 'Thanks for playing with ${widget.pet.name}!'),
                                      style: text.bodySmall,
                                      textAlign: TextAlign.center,
                                    ),
                                    if (_result?.ok == true) ...[
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        alignment: WrapAlignment.center,
                                        children: [
                                          _RewardPill(
                                            label:
                                                '+${_result!.treatsAwarded} 🍑 Treats',
                                            highlighted: true,
                                          ),
                                          _RewardPill(
                                            label: '+${_result!.xpGained} XP',
                                          ),
                                          for (final badge
                                              in _result!.newlyUnlockedBadges)
                                            _RewardPill(
                                              label: badge.label,
                                              highlighted: true,
                                            ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_phase == _MinigamePhase.ready)
              FilledButton.icon(
                key: const ValueKey('pet-minigame-start-btn'),
                onPressed: cooldown > 0 ? null : _startGame,
                icon: Icon(
                  cooldown > 0
                      ? Icons.schedule_rounded
                      : Icons.play_arrow_rounded,
                ),
                label: Text(
                  cooldown > 0
                      ? 'Ready in ${CouplePetMath.formatCooldown(cooldown)}'
                      : 'Start 15s Game',
                ),
              )
            else if (_phase == _MinigamePhase.playing)
              OutlinedButton(
                onPressed: () {
                  _ticker.stop();
                  Navigator.of(context).pop();
                },
                child: const Text('End Early'),
              )
            else if (_phase == _MinigamePhase.finished)
              FilledButton(
                key: const ValueKey('pet-minigame-done-btn'),
                onPressed: () => Navigator.of(context).pop(_result),
                child: const Text('Collect & Return'),
              ),
          ],
        ),
      ),
    );
  }
}

class _FallingCatchToken extends StatelessWidget {
  const _FallingCatchToken({required this.item, required this.onTap});

  final CatchPeachItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final isGolden = item.kind == CatchPeachItemKind.goldenPeach;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => onTap(),
      child: SizedBox(
        width: 60,
        height: 60,
        child: Center(
          child: Container(
            width: isGolden ? 52 : 46,
            height: isGolden ? 52 : 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isGolden
                  ? DearlyPalette.butterHoney.surfaceSoft
                  : palette.cardSurface.withValues(alpha: 0.92),
              border: Border.all(
                color: isGolden
                    ? DearlyPalette.butterHoney.primaryDeep
                    : palette.cardBorder,
                width: isGolden ? 2.0 : 1.2,
              ),
              boxShadow: context.ultraMotion
                  ? [
                      BoxShadow(
                        color:
                            (isGolden
                                    ? DearlyPalette.butterHoney.primary
                                    : palette.primary)
                                .withValues(alpha: isGolden ? 0.35 : 0.16),
                        blurRadius: isGolden ? 12 : 6,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            alignment: Alignment.center,
            child: Semantics(
              label: item.kind.label,
              button: true,
              child: DearlyIcon(
                item.kind == CatchPeachItemKind.heart
                    ? DearlyGlyph.heart
                    : DearlyGlyph.peach,
                size: isGolden ? 32 : 27,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RewardPill extends StatelessWidget {
  const _RewardPill({required this.label, this.highlighted = false});

  final String label;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: highlighted
            ? Color.lerp(palette.surfaceSoft, palette.accentGlow, 0.5)
            : palette.surfaceSoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: palette.emphasis, fontWeight: FontWeight.w800),
      ),
    );
  }
}
