import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../preferences/device_preferences.dart';
import '../theme/dearly_theme.dart';
import 'ambient_petals.dart';

class PastelCard extends StatelessWidget {
  const PastelCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(28),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return PastelSurface(
      quality: context.dearlyGraphicsQuality,
      child: Padding(padding: padding, child: child),
    );
  }
}

/// The app theme carries graphicsQualityProvider to shared, provider-free widgets.
class PastelSurface extends StatelessWidget {
  const PastelSurface({
    super.key,
    required this.quality,
    required this.child,
    this.pill = false,
  });
  final GraphicsQuality quality;
  final Widget child;
  final bool pill;

  @override
  Widget build(BuildContext context) {
    final p = context.dearlyPalette;
    final high =
        quality.enableSparklesAndGlow &&
        !MediaQuery.disableAnimationsOf(context);
    final radius = BorderRadius.circular(pill ? 999 : 28);
    final surface = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        color: high ? p.cardSurface.withValues(alpha: .8) : p.cardSurface,
        border: Border.all(
          color: high
              ? Color.lerp(p.cardBorder, p.primary, .32)!
              : p.cardBorder,
          width: 1.2,
        ),
      ),
      child: child,
    );
    // Keep the glow outside the blur clip, and keep the content mounted
    // when the user switches tiers mid-interaction.
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: quality.enableShadows
            ? [
                BoxShadow(
                  color: p.shadow,
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
                if (high)
                  BoxShadow(
                    color: p.accentGlow.withValues(alpha: .32),
                    blurRadius: 26,
                    offset: const Offset(0, 9),
                  ),
              ]
            : null,
      ),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          if (high)
            Positioned.fill(
              child: ClipRRect(
                borderRadius: radius,
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          surface,
        ],
      ),
    );
  }
}

class VersionPillBadge extends StatelessWidget {
  const VersionPillBadge({super.key, required this.versionLabel});

  final String versionLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: palette.surfaceSoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Text(
        versionLabel,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: palette.emphasis,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class DearlyBackground extends StatelessWidget {
  const DearlyBackground({
    super.key,
    required this.child,
    this.ambient = false,
  });

  final bool ambient;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.dearlyPalette;
    final quality = context.dearlyGraphicsQuality;

    final high =
        quality.enableSparklesAndGlow &&
        !MediaQuery.disableAnimationsOf(context);
    Widget glow(Color color) => SizedBox.square(
      dimension: 240,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
        ),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.background,
        gradient: quality == GraphicsQuality.lite
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: palette.gradientColors,
              ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (high) ...[
            Positioned(
              top: -60,
              right: -40,
              child: glow(palette.accentGlow.withValues(alpha: .42)),
            ),
            Positioned(
              bottom: -70,
              left: -50,
              child: glow(palette.primary.withValues(alpha: .22)),
            ),
            if (ambient)
              const IgnorePointer(
                child: RepaintBoundary(child: AmbientPetals()),
              ),
          ],
          child,
        ],
      ),
    );
  }
}
