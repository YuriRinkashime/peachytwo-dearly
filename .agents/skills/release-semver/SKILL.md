---
name: release-semver
description: "Bump pubspec.yaml version, write Conventional Commits, tag vX.Y.Z SemVer releases, and publish signed Android APKs to GitHub Releases for com.yuri.dearly. Don't use for feature UI, database schema, or in-app downloader code."
---

# SemVer Releases & Signed Android APK Publishing

## Versioning Contract
- Format in `pubspec.yaml`: `version: X.Y.Z+N` (`versionName = X.Y.Z`, `versionCode = N`).
- Git tag format: `vX.Y.Z` (must match `pubspec.yaml` `X.Y.Z` exactly).
- Always increment build number `+N` monotonically on every release (`+1`, `+2`, `+3`...).

## Conventional Commits -> SemVer Bump
- `fix:` / `perf:` -> **PATCH** (`0.1.0` -> `0.1.1`)
- `feat:` -> **MINOR** (`0.1.0` -> `0.2.0`)
- `feat!:` / `fix!:` or `BREAKING CHANGE:` footer -> **MAJOR** (`0.x.y` -> `1.0.0`, or `1.x.y` -> `2.0.0`)
- `docs:`, `chore:`, `refactor:`, `test:`, `style:` -> no bump unless bundled with a release.

## Pre-Release Verification Checklist
1. Ensure clean working tree (`git status`) and verify no `.env`, `key.properties`, `*.jks`, or `*.keystore` files are staged.
2. Run `flutter analyze` (must report `No issues found!`) and `flutter test`.
3. Update `version: X.Y.Z+N` in `pubspec.yaml`.
4. Commit with `chore(release): vX.Y.Z`.

## Signing & Building the Release APK
- Store signing credentials only in gitignored `android/key.properties` referencing a local `.jks`/`.keystore` outside version control (or GitHub Actions secrets for CI).
- Build release APK:
  ```bash
  flutter build apk --release
  ```
- Rename/upload artifact as `dearly-vX.Y.Z.apk` so `apk-auto-updater` resolves it cleanly.
- Tag and push:
  ```bash
  git tag -a vX.Y.Z -m "Release vX.Y.Z"
  git push origin main --follow-tags
  ```
- The release workflow attaches `dearly-vX.Y.Z.apk` and its `.sha256` file to the GitHub Release.

## Release highlights
- Optionally commit `docs/releases/vX.Y.Z.md` before tagging. Keep highlights short for the plain-text update sheet.
- The workflow appends that version’s release-please changelog and Install & Verify details even without highlights.
