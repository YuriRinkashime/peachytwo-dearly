# Contributing to Peachytwo Dearly 🍑💕

Thanks for wanting to help make **Peachytwo Dearly** even cozier! Whether you are fixing a subtle UI paper cut, writing tests, or proposing a new couples feature, here is everything you need to know.

---

## Core Guardrails

1. **Android-Only Target** — Peachytwo Dearly targets Android exclusively. Do not add iOS, web, macOS, Linux, or Windows platform folders or platform-specific code.
2. **Strict 1-Partner Couple Isolation** — A user may belong to at most one active couple of max 2 members. Every couple-scoped Supabase table **must** carry a `couple_id` column and enforce Postgres Row-Level Security (RLS) so two couples using the same APK can never read or mutate each other's data.
3. **Cute UI System (`material_ui`)** — Import Material widgets from `package:material_ui/material_ui.dart` (Flutter 3.50+), read colors through `context.dearlyPalette`, and test UI changes across all 4 themes (`strawberry_milk`, `matcha_cream`, `midnight_lavender`, `warm_peach`).
4. **Never Commit Secrets or Signing Keys** — Never commit `.env`, `key.properties`, `*.jks`, or `*.keystore` files.

---

## Conventional Commits & `vX.Y.Z` Releases

Releases are automated via `release-please` and GitHub Actions. Commit messages directly control the next Semantic Version (`vX.Y.Z`) and changelog entries, so please use **Conventional Commits**:

| Prefix | Version Bump | Example |
| :--- | :--- | :--- |
| `fix:` | Patch (`0.2.0` → `0.2.1`) | `fix(pairing): handle expired 6-char invite code gracefully` |
| `feat:` | Minor (`0.2.0` → `0.3.0`) | `feat(decide): add swipeable food matcher deck` |
| `feat!:` / `BREAKING CHANGE:` | Major (`0.x.y` → `1.0.0`) | `feat!: migrate couple storage buckets to v2 layout` |
| `chore:`, `docs:`, `test:`, `refactor:` | No version bump | `docs: add social preview and contributing guide` |

---

## Local Verification Checklist

Before opening a Pull Request, make sure your branch passes both static analysis and tests with **zero issues**:

```bash
flutter pub get
flutter analyze
flutter test
```

If your change adds or modifies a Supabase migration in `supabase/migrations/`:
- Verify that RLS is enabled on every new table (`alter table ... enable row level security;`).
- Verify that policies scope access strictly to `couple_id = public.current_user_couple_id()` (or `auth.uid()` for user-owned rows).
- Never trust client-supplied `couple_id` values without RLS `with check` validation or a `SECURITY DEFINER` RPC guard.

---

## Pull Request Flow

1. Fork the repository and create a focused branch from `main` (e.g., `feat/daily-prompt-card` or `fix/theme-contrast`).
2. Keep PRs small, readable, and easy to review.
3. Run `flutter analyze` and `flutter test`.
4. Open a Pull Request using the PR template and include screenshots for any UI change (ideally showing both a light theme and **Midnight Lavender**).

Thank you for helping build a warm, private space for couples! 🌸
