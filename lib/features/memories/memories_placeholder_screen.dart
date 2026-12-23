import 'package:material_ui/material_ui.dart';

import '../../core/widgets/feature_tab_placeholder.dart';

class MemoriesPlaceholderScreen extends StatelessWidget {
  const MemoriesPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeatureTabPlaceholder(
      icon: Icons.photo_library_rounded,
      badgeLabel: 'Coming Soon',
      title: 'Shared Memories',
      subtitle:
          'Your private timeline of photos, love notes, and milestone moments synced safely to your couple space.',
    );
  }
}
