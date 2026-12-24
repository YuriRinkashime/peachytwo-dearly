import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/preferences/device_preferences_provider.dart';
import '../../../core/theme/dearly_theme.dart';
import '../../../core/updater/update_controller.dart';
import '../../../core/widgets/dearly_duo.dart';
import '../../../core/widgets/pastel_card.dart';
import '../../../core/widgets/cozy_motion.dart';

const String kDearlyDuoHeroTag = 'dearly-duo-emblem';

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _emblemScale;
  late final Animation<double> _emblemOpacity;
  late final Animation<Offset> _emblemSlide;
  late final Animation<double> _contentOpacity;
  late final Animation<Offset> _contentSlide;

  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    // Phase 1 (0.0 -> 0.40): Emblem gently pops & fades in at screen center.
    _emblemScale = Tween<double>(begin: 0.72, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.40, curve: Curves.easeOutCubic),
      ),
    );
    _emblemOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.36, curve: Curves.easeOutCubic),
    );

    // Phase 2 (0.35 -> 0.72): Emblem glides upward into its header slot via GPU transform.
    _emblemSlide = Tween<Offset>(begin: const Offset(0, 1.25), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _controller,
            curve: const Interval(0.35, 0.72, curve: Curves.easeOutCubic),
          ),
        );

    // Phase 3 (0.55 -> 1.0): Prompt copy & tactile pill buttons fade and rise gently.
    _contentOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.55, 1.0, curve: Curves.easeOutCubic),
    );
    _contentSlide =
        Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _controller,
            curve: const Interval(0.55, 1.0, curve: Curves.easeOutCubic),
          ),
        );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations =
        context.reduceMotion || ref.read(graphicsQualityProvider).reduceMotion;
    if (!_started) {
      _started = true;
      if (disableAnimations) {
        _controller.value = 1.0;
      } else {
        _controller.forward();
      }
    } else if (disableAnimations && _controller.isAnimating) {
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _openAuth(String mode) {
    ref.read(devicePreferencesProvider.notifier).hapticLight();
    context.push('/auth?mode=$mode');
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final versionAsync = ref.watch(appVersionProvider);
    final versionText = versionAsync.maybeWhen(
      data: (v) => 'v$v',
      orElse: () => 'v$kFallbackVersion',
    );
    final isCheckingUpdate = ref.watch(
      updateControllerProvider.select((s) => s.isManualChecking),
    );

    return Scaffold(
      body: DearlyBackground(
        ambient: ref.watch(graphicsQualityProvider).enableSparklesAndGlow,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final minHeight = (constraints.maxHeight - 40).clamp(
                0.0,
                double.infinity,
              );
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 20,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: minHeight),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 400),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const SizedBox(height: 16),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Center(
                                child: SlideTransition(
                                  position: _emblemSlide,
                                  child: FadeTransition(
                                    opacity: _emblemOpacity,
                                    child: ScaleTransition(
                                      scale: _emblemScale,
                                      child: const Hero(
                                        tag: kDearlyDuoHeroTag,
                                        child: DearlyDuo(
                                          width: 124,
                                          animate: false,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 28),
                              SlideTransition(
                                position: _contentSlide,
                                child: FadeTransition(
                                  opacity: _contentOpacity,
                                  child: RepaintBoundary(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Text(
                                          'Are you new here?',
                                          textAlign: TextAlign.center,
                                          style: text.headlineLarge,
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          'Set up your private space for two, or welcome back.',
                                          textAlign: TextAlign.center,
                                          style: text.bodyLarge?.copyWith(
                                            color: palette.textSecondary,
                                          ),
                                        ),
                                        const SizedBox(height: 36),
                                        CozyPressScale(
                                          child: FilledButton(
                                            style: FilledButton.styleFrom(
                                              minimumSize:
                                                  const Size.fromHeight(54),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 28,
                                                    vertical: 16,
                                                  ),
                                            ),
                                            onPressed: () =>
                                                _openAuth('signup'),
                                            child: const Text("Yes, I'm new"),
                                          ),
                                        ),
                                        const SizedBox(height: 14),
                                        CozyPressScale(
                                          child: OutlinedButton(
                                            style: OutlinedButton.styleFrom(
                                              minimumSize:
                                                  const Size.fromHeight(54),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 24,
                                                    vertical: 16,
                                                  ),
                                            ),
                                            onPressed: () =>
                                                _openAuth('signin'),
                                            child: const Text(
                                              'No, I have an account',
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 28),
                            child: FadeTransition(
                              opacity: _contentOpacity,
                              child: RepaintBoundary(
                                child: Wrap(
                                  alignment: WrapAlignment.center,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 2,
                                  children: [
                                    Text(
                                      '$versionText ·',
                                      style: text.bodySmall?.copyWith(
                                        color: palette.textSecondary,
                                      ),
                                    ),
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        minimumSize: const Size(48, 48),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        foregroundColor: palette.emphasis,
                                        textStyle: text.bodySmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      onPressed: isCheckingUpdate
                                          ? null
                                          : () => ref
                                                .read(
                                                  updateControllerProvider
                                                      .notifier,
                                                )
                                                .checkManually(context),
                                      child: Text(
                                        isCheckingUpdate
                                            ? 'Checking…'
                                            : 'Check for updates',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
