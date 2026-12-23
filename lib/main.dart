import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/config/app_config.dart';
import 'core/config/supabase_provider.dart';
import 'core/router/app_router.dart';
import 'core/theme/dearly_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final config = await AppConfig.load();
  var supabaseReady = false;
  if (config.isConfigured) {
    try {
      supabaseReady = await initializeSupabaseIfConfigured(config);
    } catch (_) {
      supabaseReady = false;
    }
  }

  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        supabaseInitializedProvider.overrideWithValue(supabaseReady),
      ],
      child: const DearlyApp(),
    ),
  );
}

class DearlyApp extends ConsumerWidget {
  const DearlyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeTheme = ref.watch(themeControllerProvider);
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Peachytwo Dearly',
      debugShowCheckedModeBanner: false,
      theme: activeTheme.toThemeData(),
      routerConfig: router,
    );
  }
}
