import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../preferences/device_preferences.dart';
import '../preferences/device_preferences_provider.dart';
import 'strawberry_milk_theme.dart';

enum DearlyThemeId {
  strawberryMilk(
    id: 'strawberry_milk',
    label: 'Strawberry Milk',
    tagline: 'Soft blush & cozy cream',
  ),
  matchaCream(
    id: 'matcha_cream',
    label: 'Matcha Cream',
    tagline: 'Calm sage & oat milk',
  ),
  midnightLavender(
    id: 'midnight_lavender',
    label: 'Midnight Lavender',
    tagline: 'Dreamy twilight lilac',
  ),
  warmPeach(
    id: 'warm_peach',
    label: 'Warm Peach',
    tagline: 'Golden apricot & honey',
  ),
  skyBlueberry(
    id: 'sky_blueberry',
    label: 'Sky Blueberry',
    tagline: 'Airy powder-blue pastel',
  ),
  butterHoney(
    id: 'butter_honey',
    label: 'Butter Honey',
    tagline: 'Warm sunlit cream & honey',
  );

  const DearlyThemeId({
    required this.id,
    required this.label,
    required this.tagline,
  });

  final String id;
  final String label;
  final String tagline;

  /// Whether this palette was introduced in the expanded local theme set.
  bool get isExtendedPalette =>
      this == DearlyThemeId.skyBlueberry || this == DearlyThemeId.butterHoney;

  static DearlyThemeId fromId(String? value) {
    if (value == null) return DearlyThemeId.strawberryMilk;
    for (final theme in DearlyThemeId.values) {
      if (theme.id == value) return theme;
    }
    return DearlyThemeId.strawberryMilk;
  }

  DearlyPalette get palette => switch (this) {
    DearlyThemeId.strawberryMilk => DearlyPalette.strawberryMilk,
    DearlyThemeId.matchaCream => DearlyPalette.matchaCream,
    DearlyThemeId.midnightLavender => DearlyPalette.midnightLavender,
    DearlyThemeId.warmPeach => DearlyPalette.warmPeach,
    DearlyThemeId.skyBlueberry => DearlyPalette.skyBlueberry,
    DearlyThemeId.butterHoney => DearlyPalette.butterHoney,
  };

  ThemeData toThemeData({
    GraphicsQuality graphicsQuality = GraphicsQuality.balanced,
    bool hapticsEnabled = true,
    CardCornerStyle cardCornerStyle = CardCornerStyle.cozy,
  }) => DearlyTheme.build(
    this,
    graphicsQuality: graphicsQuality,
    hapticsEnabled: hapticsEnabled,
    cardCornerStyle: cardCornerStyle,
  );
}

@immutable
class DearlyGraphicsTheme extends ThemeExtension<DearlyGraphicsTheme> {
  const DearlyGraphicsTheme({
    required this.quality,
    this.hapticsEnabled = true,
    this.cardCornerStyle = CardCornerStyle.cozy,
  });
  final bool hapticsEnabled;
  final GraphicsQuality quality;
  final CardCornerStyle cardCornerStyle;

  @override
  DearlyGraphicsTheme copyWith({
    GraphicsQuality? quality,
    bool? hapticsEnabled,
    CardCornerStyle? cardCornerStyle,
  }) {
    return DearlyGraphicsTheme(
      quality: quality ?? this.quality,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      cardCornerStyle: cardCornerStyle ?? this.cardCornerStyle,
    );
  }

  @override
  DearlyGraphicsTheme lerp(
    ThemeExtension<DearlyGraphicsTheme>? other,
    double t,
  ) {
    if (other is! DearlyGraphicsTheme) return this;
    return other; // Apply the new rendering budget on the first frame.
  }
}

@immutable
class DearlyPalette extends ThemeExtension<DearlyPalette> {
  const DearlyPalette({
    required this.brightness,
    required this.background,
    required this.surfaceSoft,
    required this.cardSurface,
    required this.cardBorder,
    required this.primary,
    required this.primaryDeep,
    required this.accentGlow,
    required this.textPrimary,
    required this.textSecondary,
    required this.onPrimary,
    required this.gradientColors,
  });

  final Brightness brightness;
  final Color background;
  final Color surfaceSoft;
  final Color cardSurface;
  final Color cardBorder;
  final Color primary;
  final Color primaryDeep;
  final Color accentGlow;
  final Color textPrimary;
  final Color textSecondary;
  final Color onPrimary;
  final List<Color> gradientColors;

  // Tonal shadows keep dark surfaces grounded without a bright halo.
  Color get shadow => brightness == Brightness.dark
      ? background.withValues(alpha: 0.62)
      : primaryDeep.withValues(alpha: 0.11);
  Color get selectionGlow =>
      primary.withValues(alpha: brightness == Brightness.dark ? 0.16 : 0.25);
  Color get emphasis => Color.lerp(
    primaryDeep,
    textPrimary,
    brightness == Brightness.dark ? 0.12 : 0.52,
  )!;

  List<BoxShadow> get shadows => [
    BoxShadow(color: shadow, blurRadius: 24, offset: const Offset(0, 9)),
    BoxShadow(color: shadow, blurRadius: 6, offset: const Offset(0, 2)),
  ];

  static const strawberryMilk = DearlyPalette(
    brightness: Brightness.light,
    background: StrawberryMilkColors.blushBackground,
    surfaceSoft: StrawberryMilkColors.blushSurface,
    cardSurface: StrawberryMilkColors.creamyWhite,
    cardBorder: StrawberryMilkColors.cardBorder,
    primary: StrawberryMilkColors.strawberryPrimary,
    primaryDeep: StrawberryMilkColors.strawberryDeep,
    accentGlow: StrawberryMilkColors.peachGlow,
    textPrimary: StrawberryMilkColors.warmCocoa,
    textSecondary: StrawberryMilkColors.mutedRose,
    onPrimary: Color(0xFF41232E),
    gradientColors: [
      StrawberryMilkColors.blushBackground,
      Color(0xFFFFEEF2),
      Color(0xFFFFF4EE),
    ],
  );

  static const matchaCream = DearlyPalette(
    brightness: Brightness.light,
    background: Color(0xFFF5F9EF),
    surfaceSoft: Color(0xFFE5EFDB),
    cardSurface: Color(0xFFFFFEF6),
    cardBorder: Color(0xFFCEE5CA),
    primary: Color(0xFF91C39B),
    primaryDeep: Color(0xFF558E6A),
    accentGlow: Color(0xFFF4DFC8),
    textPrimary: Color(0xFF2A3D31),
    textSecondary: Color(0xFF536E5B),
    onPrimary: Color(0xFF183524),
    gradientColors: [Color(0xFFF5F9EF), Color(0xFFEDF7EB), Color(0xFFFBF7EE)],
  );

  static const midnightLavender = DearlyPalette(
    brightness: Brightness.dark,
    background: Color(0xFF201B2C),
    surfaceSoft: Color(0xFF3D334F),
    cardSurface: Color(0xFF2D263D),
    cardBorder: Color(0xFF554967),
    primary: Color(0xFFC3A9F5),
    primaryDeep: Color(0xFFD4C2FF),
    accentGlow: Color(0xFF634561),
    textPrimary: Color(0xFFF4EEFF),
    textSecondary: Color(0xFFCEC1E1),
    onPrimary: Color(0xFF1D1530),
    gradientColors: [Color(0xFF201B2C), Color(0xFF29223B), Color(0xFF312438)],
  );

  static const warmPeach = DearlyPalette(
    brightness: Brightness.light,
    background: Color(0xFFFFF7F2),
    surfaceSoft: Color(0xFFFFE9DC),
    cardSurface: Color(0xFFFFFCF5),
    cardBorder: Color(0xFFFBD7C2),
    primary: Color(0xFFFFAA80),
    primaryDeep: Color(0xFFD6714B),
    accentGlow: Color(0xFFFFE2B8),
    textPrimary: Color(0xFF4B3025),
    textSecondary: Color(0xFF805C50),
    onPrimary: Color(0xFF47271C),
    gradientColors: [Color(0xFFFFF7F2), Color(0xFFFFEDE0), Color(0xFFFFF6E8)],
  );

  static const skyBlueberry = DearlyPalette(
    brightness: Brightness.light,
    background: Color(0xFFF3F8FE),
    surfaceSoft: Color(0xFFE1EFFC),
    cardSurface: Color(0xFFFBFDFF),
    cardBorder: Color(0xFFC7DFF8),
    primary: Color(0xFF7EB4F0),
    primaryDeep: Color(0xFF4B7FC2),
    accentGlow: Color(0xFFD8D4FA),
    textPrimary: Color(0xFF23324A),
    textSecondary: Color(0xFF536988),
    onPrimary: Color(0xFF172B47),
    gradientColors: [Color(0xFFF3F8FE), Color(0xFFE8F3FD), Color(0xFFF2F0FE)],
  );

  static const butterHoney = DearlyPalette(
    brightness: Brightness.light,
    background: Color(0xFFFFFBF0),
    surfaceSoft: Color(0xFFFFF1CE),
    cardSurface: Color(0xFFFFFEF8),
    cardBorder: Color(0xFFF6DFAB),
    primary: Color(0xFFF2BC57),
    primaryDeep: Color(0xFFB87B1B),
    accentGlow: Color(0xFFFFDFC2),
    textPrimary: Color(0xFF47341B),
    textSecondary: Color(0xFF7D623C),
    onPrimary: Color(0xFF3E2A10),
    gradientColors: [Color(0xFFFFFBF0), Color(0xFFFFF4D9), Color(0xFFFFF7E6)],
  );

  @override
  DearlyPalette copyWith({
    Brightness? brightness,
    Color? background,
    Color? surfaceSoft,
    Color? cardSurface,
    Color? cardBorder,
    Color? primary,
    Color? primaryDeep,
    Color? accentGlow,
    Color? textPrimary,
    Color? textSecondary,
    Color? onPrimary,
    List<Color>? gradientColors,
  }) {
    return DearlyPalette(
      brightness: brightness ?? this.brightness,
      background: background ?? this.background,
      surfaceSoft: surfaceSoft ?? this.surfaceSoft,
      cardSurface: cardSurface ?? this.cardSurface,
      cardBorder: cardBorder ?? this.cardBorder,
      primary: primary ?? this.primary,
      primaryDeep: primaryDeep ?? this.primaryDeep,
      accentGlow: accentGlow ?? this.accentGlow,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      onPrimary: onPrimary ?? this.onPrimary,
      gradientColors: gradientColors ?? this.gradientColors,
    );
  }

  @override
  DearlyPalette lerp(ThemeExtension<DearlyPalette>? other, double t) {
    if (other is! DearlyPalette) return this;
    return DearlyPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      background: Color.lerp(background, other.background, t) ?? background,
      surfaceSoft: Color.lerp(surfaceSoft, other.surfaceSoft, t) ?? surfaceSoft,
      cardSurface: Color.lerp(cardSurface, other.cardSurface, t) ?? cardSurface,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t) ?? cardBorder,
      primary: Color.lerp(primary, other.primary, t) ?? primary,
      primaryDeep: Color.lerp(primaryDeep, other.primaryDeep, t) ?? primaryDeep,
      accentGlow: Color.lerp(accentGlow, other.accentGlow, t) ?? accentGlow,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary:
          Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t) ?? onPrimary,
      gradientColors: [
        for (var i = 0; i < gradientColors.length; i++)
          Color.lerp(
                gradientColors[i],
                other.gradientColors[i % other.gradientColors.length],
                t,
              ) ??
              gradientColors[i],
      ],
    );
  }
}

/// Base clearance above the floating 5-tab bottom navigation pill.
const double kBottomNavClearance = 112.0;

extension DearlyThemeContextX on BuildContext {
  /// Bottom padding needed by scrollable content inside the 5-tab shell so
  /// bottom CTAs are never hidden behind the floating nav pill or system bar.
  double get bottomNavClearance =>
      // Scaffold.extendBody already includes the floating pill in padding.
      kBottomNavClearance + MediaQuery.viewPaddingOf(this).bottom;

  DearlyPalette get dearlyPalette =>
      Theme.of(this).extension<DearlyPalette>() ?? DearlyPalette.strawberryMilk;

  void selectionFeedback() {
    if (!dearlyGraphicsQuality.reduceMotion && _hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
  }

  void impactFeedback({bool strong = false}) {
    if (dearlyGraphicsQuality.reduceMotion || !_hapticsEnabled) return;
    if (strong && ultraMotion) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.lightImpact();
    }
  }

  bool get _hapticsEnabled =>
      Theme.of(this).extension<DearlyGraphicsTheme>()?.hapticsEnabled ?? true;

  bool get ultraMotion =>
      dearlyGraphicsQuality == GraphicsQuality.high && !reduceMotion;

  Curve get motionCurve =>
      ultraMotion ? const DearlySpring() : Curves.easeOutCubic;

  Duration get switchDuration => reduceMotion
      ? Duration.zero
      : Duration(milliseconds: ultraMotion ? 440 : 230);

  AnimationStyle? get sheetMotion => reduceMotion
      ? AnimationStyle.noAnimation
      : ultraMotion
      ? const AnimationStyle(
          duration: Duration(milliseconds: 460),
          reverseDuration: Duration(milliseconds: 230),
          curve: DearlySpring(),
          reverseCurve: Curves.easeOutCubic,
        )
      : null;

  bool get reduceMotion =>
      dearlyGraphicsQuality.reduceMotion ||
      MediaQuery.disableAnimationsOf(this);

  GraphicsQuality get dearlyGraphicsQuality =>
      Theme.of(this).extension<DearlyGraphicsTheme>()?.quality ??
      GraphicsQuality.balanced;

  CardCornerStyle get dearlyCardCornerStyle =>
      Theme.of(this).extension<DearlyGraphicsTheme>()?.cardCornerStyle ??
      CardCornerStyle.cozy;

  double get dearlyCardRadius => dearlyCardCornerStyle.radius;
}

/// Sample the same damped spring for implicit animations and modal routes.
class DearlySpring extends Curve {
  const DearlySpring();
  static final _simulation = SpringSimulation(
    SpringDescription.withDurationAndBounce(
      duration: const Duration(milliseconds: 420),
      bounce: .24,
    ),
    0,
    1,
    0,
  );

  @override
  double transformInternal(double t) => _simulation.x(t * .48);
}

class _DearlyTransitions extends PageTransitionsBuilder {
  const _DearlyTransitions(this.quality);

  // Reuse Material's built-in CupertinoPageTransitionsBuilder on Android.
  static final _cupertino =
      const PageTransitionsTheme().builders[TargetPlatform.iOS]!;
  final GraphicsQuality quality;

  @override
  Duration get transitionDuration => switch (quality) {
    GraphicsQuality.lite => Duration.zero,
    GraphicsQuality.balanced => const Duration(milliseconds: 210),
    GraphicsQuality.high => _cupertino.transitionDuration,
  };

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (context.reduceMotion) return child;
    if (context.ultraMotion) {
      // Use the actual MaterialPageRoute controller so a cancelled edge drag
      // restores the current go_router page, including its form state.
      return RepaintBoundary(
        child: _cupertino.buildTransitions(
          route,
          context,
          animation,
          secondaryAnimation,
          child,
        ),
      );
    }
    return RepaintBoundary(
      child: FadeTransition(opacity: animation, child: child),
    );
  }
}

Future<T?> showDearlyDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) => showDialog<T>(
  context: context,
  useRootNavigator: true,
  animationStyle: context.reduceMotion
      ? AnimationStyle.noAnimation
      : AnimationStyle(duration: context.switchDuration),
  builder: (context) {
    final child = builder(context);
    if (!context.ultraMotion) return child;
    return RepaintBoundary(
      child: ScaleTransition(
        scale: ModalRoute.of(context)!.animation!.drive(
          Tween(
            begin: .91,
            end: 1.0,
          ).chain(CurveTween(curve: const DearlySpring())),
        ),
        child: child,
      ),
    );
  },
);

abstract final class DearlyTheme {
  static ThemeData build(
    DearlyThemeId themeId, {
    GraphicsQuality graphicsQuality = GraphicsQuality.balanced,
    bool hapticsEnabled = true,
    CardCornerStyle cardCornerStyle = CardCornerStyle.cozy,
  }) {
    final p = themeId.palette;
    final isDark = p.brightness == Brightness.dark;

    final colorScheme = ColorScheme(
      brightness: p.brightness,
      primary: p.primary,
      onPrimary: p.onPrimary,
      primaryContainer: p.surfaceSoft,
      onPrimaryContainer: p.textPrimary,
      secondary: p.accentGlow,
      onSecondary: p.textPrimary,
      secondaryContainer: p.surfaceSoft,
      onSecondaryContainer: p.textPrimary,
      error: isDark ? const Color(0xFFFF8A9B) : const Color(0xFFD64565),
      onError: isDark ? const Color(0xFF2D0A12) : Colors.white,
      surface: p.cardSurface,
      onSurface: p.textPrimary,
      surfaceContainerHighest: p.surfaceSoft,
      surfaceContainerLow: p.cardSurface,
      surfaceContainer: p.cardSurface,
      surfaceContainerHigh: p.surfaceSoft,
      onSurfaceVariant: p.textSecondary,
      outlineVariant: p.cardBorder,
      outline: p.cardBorder,
      shadow: graphicsQuality.enableShadows ? p.shadow : Colors.transparent,
    );

    final baseTheme = isDark ? ThemeData.dark() : ThemeData.light();
    final baseTextTheme = GoogleFonts.nunitoTextTheme(baseTheme.textTheme)
        .apply(bodyColor: p.textPrimary, displayColor: p.textPrimary);

    TextStyle heading(double size) => GoogleFonts.quicksand(
      color: p.textPrimary,
      fontSize: size,
      fontWeight: FontWeight.w700,
      height: 1.24,
      letterSpacing: -0.2,
    );

    final textTheme = baseTextTheme.copyWith(
      headlineLarge: heading(32),
      headlineMedium: heading(28),
      headlineSmall: heading(23),
      titleLarge: heading(20),
      titleMedium: heading(16),
      titleSmall: heading(14),
      bodyLarge: baseTextTheme.bodyLarge?.copyWith(
        fontSize: 16,
        height: 1.5,
        color: p.textPrimary,
      ),
      bodyMedium: baseTextTheme.bodyMedium?.copyWith(
        fontSize: 15,
        height: 1.5,
        color: p.textSecondary,
      ),
      bodySmall: baseTextTheme.bodySmall?.copyWith(
        fontSize: 13,
        height: 1.4,
        color: p.textSecondary,
      ),
      labelLarge: GoogleFonts.nunito(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.2,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {TargetPlatform.android: _DearlyTransitions(graphicsQuality)},
      ),
      splashFactory: graphicsQuality.reduceMotion
          ? NoSplash.splashFactory
          : null,
      dialogTheme: DialogThemeData(
        elevation: graphicsQuality.enableShadows ? 4 : 0,
        shadowColor: p.shadow,
        backgroundColor: p.cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(color: p.cardBorder, width: 1.2),
        ),
      ),
      dividerTheme: DividerThemeData(color: p.cardBorder, thickness: 1),
      brightness: p.brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: p.background,
      textTheme: textTheme,
      bottomSheetTheme: BottomSheetThemeData(
        elevation: graphicsQuality.enableShadows ? null : 0,
        modalElevation: graphicsQuality.enableShadows ? null : 0,
        backgroundColor: p.cardSurface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      extensions: [
        p,
        DearlyGraphicsTheme(
          quality: graphicsQuality,
          hapticsEnabled: hapticsEnabled,
          cardCornerStyle: cardCornerStyle,
        ),
      ],
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: p.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: p.cardSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardCornerStyle.radius),
          side: BorderSide(color: p.cardBorder, width: 1.2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          elevation: 0,
          minimumSize: const Size(0, 50),
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 15),
          shape: const StadiumBorder(),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: p.surfaceSoft,
          foregroundColor: p.textPrimary,
          side: BorderSide(color: p.cardBorder, width: 1.4),
          minimumSize: const Size(0, 50),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: const StadiumBorder(),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.emphasis,
          minimumSize: const Size(48, 48),
          textStyle: textTheme.labelLarge,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        prefixIconColor: p.emphasis,
        suffixIconColor: p.emphasis,
        floatingLabelStyle: textTheme.bodyMedium?.copyWith(color: p.emphasis),
        fillColor: p.surfaceSoft.withValues(alpha: isDark ? 0.65 : 0.55),
        hintStyle: textTheme.bodyMedium?.copyWith(color: p.textSecondary),
        labelStyle: textTheme.bodyMedium?.copyWith(color: p.textSecondary),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide(color: p.cardBorder, width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide(color: p.cardBorder, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide(color: p.primary, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide(color: colorScheme.error, width: 1.4),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide(color: colorScheme.error, width: 1.8),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: graphicsQuality.enableShadows ? null : 0,
        backgroundColor: isDark ? p.surfaceSoft : p.textPrimary,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: isDark ? p.textPrimary : Colors.white,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }
}

class ThemeController extends Notifier<DearlyThemeId> {
  @override
  DearlyThemeId build() {
    final cachedId = ref.watch(
      devicePreferencesProvider.select((p) => p.cachedThemeId),
    );
    return DearlyThemeId.fromId(cachedId);
  }

  void setTheme(DearlyThemeId themeId) {
    if (state != themeId) {
      state = themeId;
    }
    unawaited(
      ref.read(devicePreferencesProvider.notifier).setCachedThemeId(themeId.id),
    );
  }

  void setThemeById(String? id) {
    setTheme(DearlyThemeId.fromId(id));
  }
}

final themeControllerProvider =
    NotifierProvider<ThemeController, DearlyThemeId>(ThemeController.new);
