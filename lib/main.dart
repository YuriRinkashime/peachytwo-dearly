import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/theme/strawberry_milk_theme.dart';
import 'features/home/home_placeholder_screen.dart';

final _router = GoRouter(
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const HomePlaceholderScreen(),
    ),
  ],
);

void main() {
  runApp(const ProviderScope(child: DearlyApp()));
}

class DearlyApp extends StatelessWidget {
  const DearlyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Peachytwo Dearly',
      debugShowCheckedModeBanner: false,
      theme: StrawberryMilkTheme.light,
      routerConfig: _router,
    );
  }
}
