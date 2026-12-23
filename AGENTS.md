# Peachytwo Dearly — Agent Guide

## Project Summary
- **App**: Peachytwo Dearly — private Android-only couples app for two partners.
- **Package ID**: `com.yuri.dearly` (`pubspec.yaml` name: `dearly`).
- **Repository**: `https://github.com/YuriRinkashime/peachytwo-dearly`

## Tech Stack
- **Client**: Flutter (Android only, `package:material_ui/material_ui.dart`) + `go_router` + `google_fonts` + `flutter_animate`
- **Flutter 3.50+**: Import Material widgets with `import 'package:material_ui/material_ui.dart';` in all UI files.
- **State**: Riverpod (`flutter_riverpod`)
- **Backend**: Supabase (Auth, Postgres with RLS, Storage, Realtime)
- **Distribution & Updates**: GitHub Releases signed APKs + in-app updater (`dio`, `package_info_plus`, `path_provider`, `open_filex`)

## Folder Map
```text
lib/
  core/
    theme/      # Strawberry Milk pastel theme tokens & ThemeData
    updater/    # GitHub Releases APK version check & installer
    widgets/    # Shared rounded cards, pill buttons, badges
  features/
    auth/       # Sign-in, session state
    onboarding/ # Profile setup & 1-partner invite/pairing flow
    home/       # Couple dashboard & daily overview
    decide/     # Date/food/activity decision helpers
    play/       # Couples mini-games & prompts
    memories/   # Shared photos, notes, milestones
    goals/      # Shared couple goals & bucket lists
.agents/skills/ # On-demand task skills (cute-ui-system, supabase-couple-db, apk-auto-updater, release-semver)
```

## Non-Negotiable Rules
1. **Android-only**: Target Android exclusively; never add iOS, web, macOS, Linux, or Windows platform folders or platform-specific code.
2. **Strict 1-partner couple isolation**: A user may belong to at most one active couple of max 2 members; every couple-scoped table must enforce `couple_id` + Supabase RLS policies.
3. **Conventional Commits & SemVer**: Use Conventional Commits (`feat:`, `fix:`, `chore:`, `feat!:`) and tag releases strictly as `vX.Y.Z` synced with `pubspec.yaml` (`X.Y.Z+N`).
4. **Analyze before finishing**: Always run `flutter analyze` (and pass with zero issues) before concluding any Flutter/Dart change.
5. **Never commit secrets or signing keys**: Never commit `.env`, `key.properties`, `*.jks`, or `*.keystore` files.
