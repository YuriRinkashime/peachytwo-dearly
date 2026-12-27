import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/preferences/device_preferences.dart';
import '../../../../core/preferences/device_preferences_provider.dart';
import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/widgets/pastel_card.dart';
import '../../../../core/widgets/cozy_motion.dart';
import '../../../home/presentation/widgets/live_notification_banner.dart';
import 'farewell_animation_dialog.dart';

/// Full-screen privacy PIN gate rendered above app content when locked.
class PinLockGate extends ConsumerStatefulWidget {
  const PinLockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PinLockGate> createState() => _PinLockGateState();
}

class _PinLockGateState extends ConsumerState<PinLockGate> {
  String _entered = '';
  String? _error;

  void _onDigit(String digit) {
    if (_entered.length >= 4) return;
    ref.read(devicePreferencesProvider.notifier).hapticSelection();
    final next = '$_entered$digit';
    setState(() {
      _entered = next;
      _error = null;
    });
    if (next.length == 4) {
      final unlocked = ref
          .read(pinLockControllerProvider.notifier)
          .unlock(next);
      if (unlocked) {
        setState(() {
          _entered = '';
          _error = null;
        });
      } else {
        if (ref.read(devicePreferencesProvider).hapticsEnabled) {
          context.impactFeedback(strong: true);
        }
        setState(() {
          _entered = '';
          _error = 'That PIN didn’t match. Try again.';
        });
      }
    }
  }

  void _onBackspace() {
    if (_entered.isEmpty) return;
    ref.read(devicePreferencesProvider.notifier).hapticSelection();
    setState(() {
      _entered = _entered.substring(0, _entered.length - 1);
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pinState = ref.watch(pinLockControllerProvider);

    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Stack(
      fit: StackFit.expand,
      children: [
        TickerMode(
          enabled: !pinState.isLocked,
          child: ExcludeFocus(
            excluding: pinState.isLocked,
            child: ExcludeSemantics(
              excluding: pinState.isLocked,
              child: FarewellHost(child: widget.child),
            ),
          ),
        ),
        if (!pinState.isLocked) const LiveNotificationBanner(),
        if (pinState.isLocked)
          Material(
            color: palette.background,
            child: DearlyBackground(
              child: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: PastelCard(
                        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: palette.surfaceSoft,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.lock_rounded,
                                color: palette.primaryDeep,
                                size: 26,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Unlock Peachytwo Dearly',
                              style: text.titleLarge,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Enter your 4-digit privacy PIN for this device.',
                              style: text.bodySmall,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 22),
                            _PinFeedback(count: _entered.length, error: _error),
                            _PinKeypad(
                              onDigit: _onDigit,
                              onBackspace: _onBackspace,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

enum PinPadMode { create, verify }

/// Modal bottom sheet for setting up or verifying a 4-digit local Privacy PIN.
class PinPadSheet extends ConsumerStatefulWidget {
  const PinPadSheet({
    super.key,
    required this.mode,
    required this.title,
    required this.subtitle,
  });

  final PinPadMode mode;
  final String title;
  final String subtitle;

  static Future<String?> show(
    BuildContext context, {
    required PinPadMode mode,
    required String title,
    required String subtitle,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      sheetAnimationStyle: context.sheetMotion,
      isScrollControlled: true,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (_) => PinPadSheet(mode: mode, title: title, subtitle: subtitle),
    );
  }

  @override
  ConsumerState<PinPadSheet> createState() => _PinPadSheetState();
}

class _PinPadSheetState extends ConsumerState<PinPadSheet> {
  String _entered = '';
  String? _firstPin;
  String? _error;

  void _onDigit(String digit) {
    if (_entered.length >= 4) return;
    ref.read(devicePreferencesProvider.notifier).hapticSelection();
    final next = '$_entered$digit';
    setState(() {
      _entered = next;
      _error = null;
    });

    if (next.length < 4) return;

    if (widget.mode == PinPadMode.verify) {
      if (!PinHasher.verifyPin(
        next,
        ref.read(devicePreferencesProvider).pinHash,
      )) {
        if (ref.read(devicePreferencesProvider).hapticsEnabled) {
          context.impactFeedback(strong: true);
        }
        setState(() {
          _entered = '';
          _error = 'That PIN didn’t match. Try again.';
        });
        return;
      }
      Navigator.of(context).pop(next);
      return;
    }

    if (_firstPin == null) {
      setState(() {
        _firstPin = next;
        _entered = '';
      });
    } else if (_firstPin == next) {
      Navigator.of(context).pop(next);
    } else {
      setState(() {
        _firstPin = null;
        _entered = '';
        _error = 'Those two PINs didn’t match. Let’s try again.';
      });
    }
  }

  void _onBackspace() {
    if (_entered.isEmpty) return;
    ref.read(devicePreferencesProvider.notifier).hapticSelection();
    setState(() {
      _entered = _entered.substring(0, _entered.length - 1);
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final isConfirming = widget.mode == PinPadMode.create && _firstPin != null;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isConfirming ? 'Confirm your PIN' : widget.title,
              style: text.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              isConfirming
                  ? 'Enter the same 4 digits one more time.'
                  : widget.subtitle,
              style: text.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            _PinFeedback(count: _entered.length, error: _error),
            _PinKeypad(onDigit: _onDigit, onBackspace: _onBackspace),
          ],
        ),
      ),
    );
  }
}

class _PinFeedback extends StatelessWidget {
  const _PinFeedback({required this.count, this.error});

  final int count;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final shake = error != null && !context.reduceMotion;
    return Column(
      children: [
        Semantics(
          label: '$count of 4 digits entered',
          child: TweenAnimationBuilder<double>(
            key: ValueKey(shake),
            tween: Tween(begin: shake ? 0 : 1, end: 1),
            duration: const Duration(milliseconds: 340),
            builder: (_, t, child) => Transform.translate(
              offset: Offset(math.sin(t * math.pi * 5) * 8 * (1 - t), 0),
              child: child,
            ),
            child: _PinDots(filledCount: count),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Center(
            child: Semantics(
              liveRegion: true,
              child: Text(
                error ?? '',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: context.dearlyPalette.emphasis,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PinDots extends StatelessWidget {
  const _PinDots({required this.filledCount});

  final int filledCount;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < 4; i++) ...[
          if (i > 0) const SizedBox(width: 14),
          RepaintBoundary(
            child: AnimatedScale(
              key: ValueKey(context.reduceMotion),
              scale: !context.reduceMotion && i < filledCount ? 1.16 : 1,
              curve: context.motionCurve,
              duration: context.reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 240),
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < filledCount
                      ? palette.primaryDeep
                      : palette.surfaceSoft,
                  border: Border.all(
                    color: i < filledCount
                        ? palette.primaryDeep
                        : palette.cardBorder,
                    width: 1.4,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _PinKeypad extends StatelessWidget {
  const _PinKeypad({required this.onDigit, required this.onBackspace});

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;

  @override
  Widget build(BuildContext context) {
    final rows = const [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['', '0', 'back'],
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in rows) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final key in row)
                if (key.isEmpty)
                  const SizedBox(width: 60, height: 60)
                else if (key == 'back')
                  _PinKeyButton(
                    semanticLabel: 'Backspace',
                    onTap: onBackspace,
                    child: const Icon(Icons.backspace_outlined, size: 22),
                  )
                else
                  _PinKeyButton(
                    onTap: () => onDigit(key),
                    child: Text(
                      key,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
            ],
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _PinKeyButton extends StatelessWidget {
  const _PinKeyButton({
    required this.onTap,
    required this.child,
    this.semanticLabel,
  });

  final VoidCallback onTap;
  final Widget child;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final button = CozyPressScale(
      child: Material(
        color: semanticLabel == null ? palette.surfaceSoft : palette.background,
        shape: CircleBorder(
          side: BorderSide(color: palette.cardBorder, width: 1.2),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: 60, height: 60, child: Center(child: child)),
        ),
      ),
    );
    if (semanticLabel == null) return button;
    return Semantics(label: semanticLabel, button: true, child: button);
  }
}
