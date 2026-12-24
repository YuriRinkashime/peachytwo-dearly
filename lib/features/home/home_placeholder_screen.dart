import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/dearly_theme.dart';
import '../../core/widgets/cozy_motion.dart';
import '../../core/updater/update_controller.dart';
import '../../core/updater/update_service.dart';
import '../../core/updater/update_sheet.dart';
import '../../core/widgets/pastel_card.dart';

export '../../core/updater/update_controller.dart'
    show appVersionProvider, kFallbackVersion;

class HomePlaceholderScreen extends ConsumerStatefulWidget {
  const HomePlaceholderScreen({super.key});

  @override
  ConsumerState<HomePlaceholderScreen> createState() =>
      _HomePlaceholderScreenState();
}

class _HomePlaceholderScreenState extends ConsumerState<HomePlaceholderScreen> {
  bool _checking = false;
  bool _manual = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _checkForUpdates();
    });
  }

  Future<void> _checkForUpdates({bool manual = false}) async {
    // A tap during the launch check requests feedback from the same request.
    if (manual) setState(() => _manual = true);
    if (_checking) return;
    _checking = true;
    AppUpdate? update;
    var message = 'You’re all caught up! No new release is available yet.';
    try {
      update = await ref.read(updateServiceProvider).checkForUpdate();
    } catch (_) {
      message = 'Couldn’t check for updates. Please try again in a bit.';
    }
    if (!mounted) return;
    _checking = false;
    final showFeedback = _manual;
    if (_manual) setState(() => _manual = false);
    if (update != null) {
      await UpdateSheet.show(context, update);
    } else if (showFeedback) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final versionAsync = ref.watch(appVersionProvider);
    final versionText = versionAsync.maybeWhen(
      data: (version) => 'v$version',
      orElse: () => 'v$kFallbackVersion',
    );
    final theme = Theme.of(context);

    return Scaffold(
      body: DearlyBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: CozyEntrance(
                  child: PastelCard(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            color: context.dearlyPalette.surfaceSoft,
                            gradient:
                                context.dearlyGraphicsQuality.enableShadows
                                ? LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      context.dearlyPalette.surfaceSoft,
                                      context.dearlyPalette.accentGlow,
                                    ],
                                  )
                                : null,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: context.dearlyPalette.cardBorder,
                              width: 1.5,
                            ),
                          ),
                          child: Icon(
                            Icons.favorite_rounded,
                            size: 36,
                            color: context.dearlyPalette.primaryDeep,
                          ),
                        ),
                        const SizedBox(height: 20),
                        VersionPillBadge(versionLabel: versionText),
                        const SizedBox(height: 16),
                        Text(
                          'Peachytwo Dearly',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'A cozy little corner made just for two.\nStrawberry Milk theme is ready.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 28),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Peachytwo Dearly scaffold is ready!',
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(
                              Icons.auto_awesome_rounded,
                              size: 18,
                            ),
                            label: const Text('Ready to Build'),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor:
                                  context.dearlyPalette.surfaceSoft,
                              foregroundColor:
                                  context.dearlyPalette.textPrimary,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 15,
                              ),
                            ),
                            onPressed: _manual
                                ? null
                                : () => _checkForUpdates(manual: true),
                            icon: const Icon(
                              Icons.system_update_rounded,
                              size: 18,
                            ),
                            label: Text(
                              _manual ? 'Checking…' : 'Check for Updates',
                            ),
                          ),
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
    );
  }
}
