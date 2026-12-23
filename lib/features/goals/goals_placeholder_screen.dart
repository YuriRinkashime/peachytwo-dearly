import 'package:material_ui/material_ui.dart';

import '../../core/widgets/feature_tab_placeholder.dart';

class GoalsPlaceholderScreen extends StatelessWidget {
  const GoalsPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeatureTabPlaceholder(
      icon: Icons.flag_rounded,
      badgeLabel: 'Coming Soon',
      title: 'Couple Goals',
      subtitle:
          'Track bucket-list adventures, shared habits, and dreams you’re cheering each other on to reach.',
    );
  }
}
