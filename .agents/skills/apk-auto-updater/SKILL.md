---
name: apk-auto-updater
description: "Implement or debug Android in-app APK updates from GitHub Releases using dio, package_info_plus, path_provider, open_filex, and FileProvider/install permissions. Don't use for UI theming, Supabase queries, or CI release tagging."
---

# Android In-App APK Auto-Updater

## Release Source
- Repository: `YuriRinkashime/peachytwo-dearly`
- Endpoint: `https://api.github.com/repos/YuriRinkashime/peachytwo-dearly/releases/latest`
- Asset convention: pick the first release asset ending in `.apk` (prefer `dearly-v<X.Y.Z>.apk` if multiple).
- Code location: `lib/core/updater/`

## Version Comparison Rules
- Read installed version with `PackageInfo.fromPlatform().version` (e.g., `0.1.0`).
- Strip leading `v` from GitHub `tag_name` (e.g., `v0.2.0` -> `0.2.0`).
- Compare numeric `major.minor.patch` tuples (ignore pre-releases unless explicitly enabled). Trigger update only when `remote > local`.
- Silently ignore network/rate-limit errors during background startup checks; show friendly retry feedback only on manual "Check for Updates".

## Download & Install Flow
1. Fetch latest release JSON via `dio` (`Accept: application/vnd.github+json`, short connect/receive timeouts).
2. Download the `.apk` into `getTemporaryDirectory()` (or `getApplicationCacheDirectory()`) with `dio.download(..., onReceiveProgress: ...)` so the UI can show progress.
3. Verify the downloaded file exists and is non-empty (and matches expected size/SHA-256 if published in release notes).
4. Launch the Android package installer via `OpenFilex.open(apkPath, type: 'application/vnd.android.package-archive')`.

## Required Android Manifest & Signing Constraints
- `android/app/src/main/AndroidManifest.xml` must declare:
  - `<uses-permission android:name="android.permission.INTERNET" />`
  - `<uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES" />`
- Ensure `open_filex` FileProvider authority uses `${applicationId}.fileProvider` without conflicting with other providers.
- **Same keystore required**: In-place Android upgrades only succeed when the new APK is signed with the exact same release keystore (`com.yuri.dearly`) as the installed app. Never mix debug and release signatures.
- Clean up stale downloaded `.apk` files in cache on startup after a successful upgrade.
