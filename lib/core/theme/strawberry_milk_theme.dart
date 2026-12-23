import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

abstract final class StrawberryMilkColors {
  static const Color blushBackground = Color(0xFFFFF5F7);
  static const Color blushSurface = Color(0xFFFFE8EE);
  static const Color creamyWhite = Color(0xFFFFFCFD);
  static const Color cardBorder = Color(0xFFF9D8E2);
  static const Color strawberryPrimary = Color(0xFFF0809D);
  static const Color strawberryDeep = Color(0xFFD96484);
  static const Color peachGlow = Color(0xFFFFD3C4);
  static const Color warmCocoa = Color(0xFF4A2E35);
  static const Color mutedRose = Color(0xFF8C6670);
}

abstract final class StrawberryMilkTheme {
  static ThemeData get light {
    const colorScheme = ColorScheme.light(
      primary: StrawberryMilkColors.strawberryPrimary,
      onPrimary: Colors.white,
      primaryContainer: StrawberryMilkColors.blushSurface,
      onPrimaryContainer: StrawberryMilkColors.warmCocoa,
      secondary: StrawberryMilkColors.peachGlow,
      onSecondary: StrawberryMilkColors.warmCocoa,
      surface: StrawberryMilkColors.creamyWhite,
      onSurface: StrawberryMilkColors.warmCocoa,
      surfaceContainerHighest: StrawberryMilkColors.blushSurface,
      outline: StrawberryMilkColors.cardBorder,
    );

    final baseTextTheme = GoogleFonts.nunitoTextTheme(
      ThemeData.light().textTheme,
    ).apply(
      bodyColor: StrawberryMilkColors.warmCocoa,
      displayColor: StrawberryMilkColors.warmCocoa,
    );

    final textTheme = baseTextTheme.copyWith(
      headlineMedium: GoogleFonts.quicksand(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        color: StrawberryMilkColors.warmCocoa,
        letterSpacing: -0.3,
      ),
      titleMedium: GoogleFonts.quicksand(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: StrawberryMilkColors.warmCocoa,
      ),
      bodyMedium: baseTextTheme.bodyMedium?.copyWith(
        fontSize: 15,
        height: 1.5,
        color: StrawberryMilkColors.mutedRose,
      ),
      labelLarge: GoogleFonts.nunito(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.2,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: StrawberryMilkColors.blushBackground,
      textTheme: textTheme,
      cardTheme: CardThemeData(
        color: StrawberryMilkColors.creamyWhite,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: const BorderSide(
            color: StrawberryMilkColors.cardBorder,
            width: 1.2,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: StrawberryMilkColors.strawberryPrimary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 15),
          shape: const StadiumBorder(),
          textStyle: textTheme.labelLarge,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: StrawberryMilkColors.warmCocoa,
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }
}
