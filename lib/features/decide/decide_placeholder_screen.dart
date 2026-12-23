import 'package:material_ui/material_ui.dart';

import '../../core/widgets/feature_tab_placeholder.dart';

class DecidePlaceholderScreen extends StatelessWidget {
  const DecidePlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeatureTabPlaceholder(
      icon: Icons.casino_rounded,
      badgeLabel: 'Coming Soon',
      title: 'Decide Together',
      subtitle:
          'Spin cozy wheels and pick date nights, snacks, and weekend plans without the endless back-and-forth.',
    );
  }
}
