import 'package:material_ui/material_ui.dart';

import '../../core/widgets/feature_tab_placeholder.dart';

class PlayPlaceholderScreen extends StatelessWidget {
  const PlayPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const FeatureTabPlaceholder(
      icon: Icons.sports_esports_rounded,
      badgeLabel: 'Coming Soon',
      title: 'Play & Prompts',
      subtitle:
          'Sweet daily questions, mini-games, and playful couples challenges built just for the two of you.',
    );
  }
}
