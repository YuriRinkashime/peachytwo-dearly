---
name: cute-ui-system
description: "Build or style Peachytwo Dearly UI screens, cards, pill buttons, typography, animations, and Strawberry Milk pastel theme tokens in Flutter (material_ui). Don't use for backend DB schemas, auth logic, APK updates, or release tagging."
---

# Cute UI System — Strawberry Milk Theme

## Material Package (Flutter 3.50+)
- Always import `package:material_ui/material_ui.dart` (do **not** import deprecated `package:flutter/material.dart`).
- Centralize all colors and `ThemeData` in `lib/core/theme/strawberry_milk_theme.dart`.
- Reuse shared surfaces and badges from `lib/core/widgets/`.

## Strawberry Milk Design Tokens
| Token | Hex | Usage |
| :--- | :--- | :--- |
| `blushBackground` | `#FFF5F7` | Default scaffold / screen canvas |
| `blushSurface` | `#FFE8EE` | Soft chips, pills, icon containers |
| `creamyWhite` | `#FFFCFD` | Primary card surfaces & bottom sheets |
| `cardBorder` | `#F9D8E2` | Hairline 1.2px pastel borders |
| `strawberryPrimary` | `#F0809D` | Primary pill CTA buttons & active states |
| `strawberryDeep` | `#D96484` | Accent icons, badge text, emphasis |
| `peachGlow` | `#FFD3C4` | Secondary warm highlights & subtle gradients |
| `warmCocoa` | `#4A2E35` | Primary headings & readable body text |
| `mutedRose` | `#8C6670` | Secondary descriptions & timestamps |

## Component Rules
- **Cards**: Use `PastelCard` (`BorderRadius.circular(28)`, `creamyWhite` fill, `cardBorder` 1.2px border, soft strawberry-tinted shadow at ~10% alpha—never harsh black shadows).
- **Buttons**: Primary actions use `FilledButton` with `StadiumBorder` pill shape and generous vertical padding (`>= 14px`). Secondary actions use soft `blushSurface` fills with `warmCocoa` labels.
- **Typography**: `GoogleFonts.quicksand` (w700) for headings/titles and `GoogleFonts.nunito` for body/labels. Never use cold pure black (`#000000`) or pure grey text—stick to `warmCocoa` and `mutedRose`.
- **Spacing & Layout**: Favor airy padding (`20–28px`), `SafeArea`, and comfortable touch targets (`>= 48dp`) tuned for Android one-handed ergonomics.
- **Motion**: Use subtle `flutter_animate` entrances (`fadeIn` + gentle `slideY`, 250–450ms, `Curves.easeOutCubic`). Avoid jarring or looping high-contrast motion.

## Widget Testing Note
- In widget tests, disable network font fetching in `setUpAll`:
  `GoogleFonts.config.allowRuntimeFetching = false;`
- Always verify changes with `flutter analyze`.
