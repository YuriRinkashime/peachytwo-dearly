import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/theme/strawberry_milk_theme.dart';
import '../../core/widgets/pastel_card.dart';

const String kFallbackVersion = '0.1.0';

final appVersionProvider = FutureProvider<String>((ref) async {
  try {
    final info = await PackageInfo.fromPlatform();
    if (info.version.isNotEmpty) {
      return info.version;
    }
  } catch (_) {
    // Fallback to initial scaffold version when platform channel is unavailable.
  }
  return kFallbackVersion;
});

class HomePlaceholderScreen extends ConsumerWidget {
  const HomePlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final versionAsync = ref.watch(appVersionProvider);
    final versionText = versionAsync.maybeWhen(
      data: (version) => 'v$version',
      orElse: () => 'v$kFallbackVersion',
    );
    final theme = Theme.of(context);

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              StrawberryMilkColors.blushBackground,
              Color(0xFFFFEEF2),
              Color(0xFFFFF4EE),
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: PastelCard(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              StrawberryMilkColors.blushSurface,
                              StrawberryMilkColors.peachGlow,
                            ],
                          ),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: StrawberryMilkColors.cardBorder,
                            width: 1.5,
                          ),
                        ),
                        child: const Icon(
                          Icons.favorite_rounded,
                          size: 36,
                          color: StrawberryMilkColors.strawberryDeep,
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
                          icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                          label: const Text('Ready to Build'),
                        ),
                      ),
                    ],
                  ),
                )
                    .animate()
                    .fadeIn(duration: 420.ms, curve: Curves.easeOutCubic)
                    .slideY(begin: 0.06, end: 0, curve: Curves.easeOutCubic),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
