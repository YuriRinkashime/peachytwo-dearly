import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/dearly_theme.dart';
import '../../../../core/theme/strawberry_milk_theme.dart';
import '../../../../core/widgets/dearly_duo.dart';
import '../../../onboarding/presentation/couple_state_provider.dart';

/// The router replaces the entire paired navigation stack with /pair.
/// Keep the farewell above that transition and below the device lock.
class FarewellHost extends ConsumerStatefulWidget {
  const FarewellHost({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<FarewellHost> createState() => _FarewellHostState();
}

class _FarewellHostState extends ConsumerState<FarewellHost> {
  bool _show = false;

  @override
  Widget build(BuildContext context) {
    ref.listen(coupleSessionProvider, (previous, next) {
      final before = previous?.asData?.value;
      final after = next.asData?.value;
      if (after == null) return;
      if (after.profile == null ||
          before?.profile?.id != after.profile?.id ||
          after.couple != null) {
        if (_show) setState(() => _show = false);
      } else if (before?.isPaired == true && after.profile?.coupleId == null) {
        setState(() => _show = true);
      }
    });

    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeFocus(
          excluding: _show,
          child: ExcludeSemantics(excluding: _show, child: widget.child),
        ),
        RepaintBoundary(
          child: AnimatedSwitcher(
            duration: context.reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 300),
            layoutBuilder: (current, previous) =>
                Stack(fit: StackFit.expand, children: [...previous, ?current]),
            child: _show
                ? FarewellAnimationDialog(
                    onContinue: () => setState(() => _show = false),
                  )
                : null,
          ),
        ),
      ],
    );
  }
}

class FarewellAnimationDialog extends StatelessWidget {
  const FarewellAnimationDialog({super.key, required this.onContinue});
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final reduced = context.reduceMotion;
    return Material(
      color: StrawberryMilkColors.blushBackground,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: reduced
              ? null
              : const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    StrawberryMilkColors.lavenderMist,
                    StrawberryMilkColors.blushBackground,
                    StrawberryMilkColors.warmDawn,
                  ],
                ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 416),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: reduced
                                    ? null
                                    : RadialGradient(
                                        colors: [
                                          StrawberryMilkColors.warmDawn,
                                          StrawberryMilkColors.peachGlow
                                              .withValues(alpha: 0),
                                        ],
                                      ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 22,
                                ),
                                child: RepaintBoundary(
                                  child: TweenAnimationBuilder<double>(
                                    tween: Tween(
                                      begin: reduced ? 1 : 0,
                                      end: 1,
                                    ),
                                    duration: reduced
                                        ? Duration.zero
                                        : const Duration(milliseconds: 2300),
                                    curve: Curves.easeInOutSine,
                                    builder: (context, progress, _) =>
                                        DearlyDuo(
                                          width: 228,
                                          symbol: Icons.spa_rounded,
                                          animate: false,
                                          farewellProgress: reduced
                                              ? 1
                                              : progress,
                                        ),
                                  ),
                                ),
                              ),
                            ),
                            Semantics(
                              header: true,
                              liveRegion: true,
                              child: Text(
                                'Every chapter matters. Take gentle care of yourself.',
                                textAlign: TextAlign.center,
                                style: text.headlineMedium?.copyWith(
                                  color: StrawberryMilkColors.warmCocoa,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Your shared space has closed. Your account is still yours.',
                              textAlign: TextAlign.center,
                              style: text.bodyLarge?.copyWith(
                                color: StrawberryMilkColors.warmCocoa,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: onContinue,
                      child: const Text('Continue Gently'),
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
