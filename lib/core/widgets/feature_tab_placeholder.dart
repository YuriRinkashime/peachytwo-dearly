import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/dearly_theme.dart';
import '../../../core/widgets/pastel_card.dart';

class FeatureTabPlaceholder extends StatelessWidget {
  const FeatureTabPlaceholder({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.badgeLabel,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String badgeLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;

    return DearlyBackground(
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: PastelCard(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [palette.surfaceSoft, palette.accentGlow],
                        ),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: palette.cardBorder,
                          width: 1.5,
                        ),
                      ),
                      child: Icon(icon, size: 34, color: palette.primaryDeep),
                    ),
                    const SizedBox(height: 16),
                    VersionPillBadge(versionLabel: badgeLabel),
                    const SizedBox(height: 14),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: text.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      style: text.bodyMedium,
                    ),
                  ],
                ),
              )
                  .animate()
                  .fadeIn(duration: 340.ms, curve: Curves.easeOutCubic)
                  .slideY(begin: 0.04, end: 0, curve: Curves.easeOutCubic),
            ),
          ),
        ),
      ),
    );
  }
}
