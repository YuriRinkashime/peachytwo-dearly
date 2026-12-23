import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/preferences/device_preferences_provider.dart';
import '../../core/widgets/pastel_selector.dart';

class HomeShellScreen extends ConsumerWidget {
  const HomeShellScreen({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      extendBody: true,
      body: navigationShell,
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Align(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: PastelSelector(
              quality: ref.watch(graphicsQualityProvider),
              selectedIndex: navigationShell.currentIndex,
              onChanged: (index) => navigationShell.goBranch(
                index,
                initialLocation: index == navigationShell.currentIndex,
              ),
              labels: const ['Home', 'Decide', 'Play', 'Memories', 'Goals'],
              icons: const [
                (Icons.home_outlined, Icons.home_rounded),
                (Icons.explore_outlined, Icons.explore_rounded),
                (Icons.sports_esports_outlined, Icons.sports_esports_rounded),
                (Icons.photo_library_outlined, Icons.photo_library_rounded),
                (Icons.flag_outlined, Icons.flag_rounded),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
