import 'package:material_ui/material_ui.dart';

import '../theme/dearly_theme.dart';
import 'cozy_motion.dart';
import 'pastel_card.dart';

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
        bottom: false,
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              24,
              32,
              24,
              context.bottomNavClearance,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: CozyEntrance(
                child: PastelCard(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: palette.surfaceSoft,
                          gradient: context.dearlyGraphicsQuality.enableShadows
                              ? LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    palette.surfaceSoft,
                                    palette.accentGlow,
                                  ],
                                )
                              : null,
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
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
