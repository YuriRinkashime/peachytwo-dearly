import 'package:material_ui/material_ui.dart';

import 'dearly_theme.dart';

abstract final class StrawberryMilkColors {
  static const sky = Color(0xFFBFE6F6);
  static const butter = Color(0xFFFFDF87);
  static const honeyWood = Color(0xFFBC845F);
  static const sage = Color(0xFF679C80);
  static const matcha = Color(0xFFB7D998);
  static const twilight = Color(0xFF76659D);
  static const Color lavenderMist = Color(0xFFE8E2FA);
  static const Color warmDawn = Color(0xFFFFE6CE);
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
  static ThemeData get light => DearlyTheme.build(DearlyThemeId.strawberryMilk);
}
