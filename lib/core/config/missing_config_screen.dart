import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/dearly_theme.dart';
import '../widgets/pastel_card.dart';
import 'supabase_provider.dart';

class MissingConfigScreen extends ConsumerWidget {
  const MissingConfigScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: DearlyBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child:
                    PastelCard(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 72,
                                height: 72,
                                decoration: BoxDecoration(
                                  color: palette.surfaceSoft,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: palette.cardBorder,
                                    width: 1.5,
                                  ),
                                ),
                                child: Icon(
                                  Icons.cloud_off_rounded,
                                  size: 34,
                                  color: palette.primaryDeep,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                'Cloud Setup Needed',
                                textAlign: TextAlign.center,
                                style: text.headlineMedium,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Peachytwo Dearly needs your Supabase credentials before you can sign in and pair with your partner.',
                                textAlign: TextAlign.center,
                                style: text.bodyMedium,
                              ),
                              const SizedBox(height: 20),
                              _ConfigRow(
                                label: 'SUPABASE_URL',
                                present: config.hasSupabaseUrl,
                              ),
                              const SizedBox(height: 8),
                              _ConfigRow(
                                label: 'SUPABASE_PUBLISHABLE_KEY',
                                present: config.hasSupabasePublishableKey,
                              ),
                              const SizedBox(height: 20),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: palette.surfaceSoft,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: palette.cardBorder),
                                ),
                                child: Text(
                                  'Run with --dart-define-from-file=.env or pass --dart-define=SUPABASE_URL=... and --dart-define=SUPABASE_PUBLISHABLE_KEY=.... See .env.example for the template.',
                                  style: text.bodySmall?.copyWith(
                                    color: palette.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                        .animate(
                          autoPlay: !context.reduceMotion,
                          value: context.reduceMotion ? 1 : 0,
                        )
                        .fadeIn(duration: 380.ms, curve: Curves.easeOutCubic)
                        .slideY(
                          begin: 0.05,
                          end: 0,
                          curve: Curves.easeOutCubic,
                        ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ConfigRow extends StatelessWidget {
  const _ConfigRow({required this.label, required this.present});

  final String label;
  final bool present;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Row(
        children: [
          Icon(
            present ? Icons.check_circle_rounded : Icons.error_outline_rounded,
            size: 20,
            color: present
                ? palette.primaryDeep
                : Theme.of(context).colorScheme.error,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: text.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
          ),
          Text(
            present ? 'Set' : 'Missing',
            style: text.bodySmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: present
                  ? palette.primaryDeep
                  : Theme.of(context).colorScheme.error,
            ),
          ),
        ],
      ),
    );
  }
}
