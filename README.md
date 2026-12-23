<div align="center">
  <img alt="Peachytwo Dearly — Android · Private Space for Two. Bunny and Bear beside the dashboard with live moods, a visit countdown, love notes and a shared list" src="docs/assets/social-preview.png" width="100%" />

  <br />
  <br />

  <p>
    <a href="https://github.com/YuriRinkashime/peachytwo-dearly/releases/latest">
      <img src="https://img.shields.io/github/v/release/YuriRinkashime/peachytwo-dearly?style=for-the-badge&color=F0809D&labelColor=4A2E35&label=Release" alt="Latest Release" />
    </a>
    <a href="https://github.com/YuriRinkashime/peachytwo-dearly/releases">
      <img src="https://img.shields.io/github/downloads/YuriRinkashime/peachytwo-dearly/total?style=for-the-badge&color=FFAA80&labelColor=4A2E35&label=Downloads" alt="Total Downloads" />
    </a>
    <a href="https://github.com/YuriRinkashime/peachytwo-dearly/releases/latest">
      <img src="https://img.shields.io/badge/Android-APK-91C39B?style=for-the-badge&logo=android&logoColor=183524&labelColor=4A2E35" alt="Android APK" />
    </a>
    <a href="https://flutter.dev">
      <img src="https://img.shields.io/badge/Flutter-3.50+-C3A9F5?style=for-the-badge&logo=flutter&logoColor=1D1530&labelColor=4A2E35" alt="Flutter" />
    </a>
    <a href="#architecture--privacy">
      <img src="https://img.shields.io/badge/Supabase-RLS%20Isolated-91C39B?style=for-the-badge&logo=supabase&logoColor=183524&labelColor=4A2E35" alt="Supabase RLS" />
    </a>
    <a href="LICENSE">
      <img src="https://img.shields.io/github/license/YuriRinkashime/peachytwo-dearly?style=for-the-badge&color=FFD3C4&labelColor=4A2E35" alt="MIT License" />
    </a>
  </p>

  <p>
    <strong>A private, pastel-crafted Android sanctuary built exclusively for two partners.</strong><br />
    Zero ads. Zero public feeds. Database-enforced 1-partner privacy.
  </p>

  <p>
    <a href="#install-peachytwo-dearly-android">Download APK</a> ·
    <a href="#why-peachytwo-dearly">Features</a> ·
    <a href="#4-cozy-themes">Themes</a> ·
    <a href="#architecture--privacy">Privacy &amp; Architecture</a> ·
    <a href="#roadmap-v010--v100">Roadmap</a>
  </p>
</div>

---

## Install Peachytwo Dearly (Android)

> [!TIP]
> **Ready for your phone!** Grab the latest signed release APK directly from GitHub — no Play Store account required.
>
> **👉 [Download Latest Signed APK (`releases/latest`)](https://github.com/YuriRinkashime/peachytwo-dearly/releases/latest)**

### 3-Step Couple Quickstart

1. **Install the APK** — Download `dearly-vX.Y.Z.apk` from the [Latest Release](https://github.com/YuriRinkashime/peachytwo-dearly/releases/latest) on both partners' Android phones and tap to install (allow *"Install unknown apps"* once if prompted).
2. **Pick your couple vibe & theme** — Sign up with your email, personalize your nickname, choose your relationship vibe (`Long Distance`, `Dating`, `Living Together`, or `Engaged / Married`), and pick one of 4 cozy pastel themes.
3. **Pair via 6-char code or QR** — One partner creates your space to generate a 24-hour **6-character invite code & QR card**; the other scans or types it in to lock in your private 2-person room in real time.

> **✨ Seamless In-App `vX.Y.Z` Auto-Updates**
> Once installed, you never need to hunt GitHub Releases manually again. Peachytwo Dearly checks `releases/latest`, compares Semantic Versions (`vX.Y.Z`), verifies the downloaded APK's size and **SHA-256 digest**, and hands it straight to Android's package installer with one tap.

---

## Why Peachytwo Dearly?

### New in `v0.3.0` · Cozy "Us" Dashboard

Look for **Bunny & Bear** on your Android home screen. The new adaptive icon sits on a blush-peach gradient, and the app opens on a Strawberry Milk splash.

| On Home | What you can do together |
| :--- | :--- |
| **Us Right Now** | Pick a mood and add a short status. Both partners see live updates and when each mood was shared. |
| **Smart Countdowns** | Count the days together, see your next anniversary, or pin a visit for a long-distance countdown. |
| **Sticky Love Notes** | Choose pastel paper, leave a note, and tap the heart on your partner’s message. |
| **Shared Quick-List** | Share errands, groceries, and date ideas. Tap to check an item off or swipe left to delete it. |

### More about Dearly

| Feature | What It Brings to Your Relationship |
| :--- | :--- |
| **🍜 Date & Food Matcher** | End the *"what should we eat?"* loop with cozy swipe-to-match food & date-night decks, match celebrations, and a pastel Spin-the-Wheel tiebreaker. |
| **🎲 Daily Question & Mini-Games** (planned) | Spark meaningful conversations with synchronized daily prompts (answers unlock once you both reply) and lightweight couples mini-games. |
| **🫙 Digital Memory Jar** (planned) | Tuck away private photos, sweet voice/text notes, and favorite milestones inside a cloud-synced jar only you two can open. |
| **🎯 Bucket List & Date Fund** (planned) | Dream together with shared couple goals, weekend checklists, and a dedicated date-fund tracker for trips and treats. |
| **🔐 Cloud Delete-Safe Accounts & Strict 1-Partner Lock** | Switch or reset phones without losing memories — backed by Supabase Auth and database-level **1-partner-only Row-Level Security (RLS)** so even friends using the exact same APK can never see each other's data. |

---

## 4 Cozy Themes

Every screen, card, pill button, and surface adapts effortlessly across four handcrafted palettes defined in [`lib/core/theme/dearly_theme.dart`](lib/core/theme/dearly_theme.dart) — three airy light themes and one dreamy twilight dark theme:

<div align="center">
  <img src="docs/assets/themes-showcase.svg" alt="Peachytwo Dearly 4 Cozy Themes: Strawberry Milk, Matcha Cream, Midnight Lavender, and Warm Peach" width="100%" />
</div>

| Theme | Theme ID | Mode | Vibe |
| :--- | :--- | :---: | :--- |
| **Strawberry Milk** | `strawberry_milk` | Light | Soft blush & cozy cream (`#FFF5F7` / `#F0809D`) |
| **Matcha Cream** | `matcha_cream` | Light | Calm sage & oat milk (`#F5F9EF` / `#91C39B`) |
| **Midnight Lavender** | `midnight_lavender` | Dark | Dreamy twilight lilac (`#201B2C` / `#C3A9F5`) |
| **Warm Peach** | `warm_peach` | Light | Golden apricot & honey (`#FFF7F2` / `#FFAA80`) |

---

## Screenshots

<details open>
<summary><strong>📱 Android App Gallery (ready for <code>v0.3.0</code> phone captures)</strong></summary>

<br />

| Onboarding & Vibe Picker | 6-Char Code & QR Pairing | Cozy "Us" Dashboard | 4-Theme Switcher |
| :---: | :---: | :---: | :---: |
| *Drop `01-onboarding.png` here* | *Drop `02-pairing.png` here* | *Drop `03-dashboard.png` here* | *Drop `04-themes.png` here* |

The banner is an [illustrated preview](docs/assets/social-preview.svg). See [the gallery guide](docs/assets/screenshots/README.md) for real Android captures.

</details>

---

## Architecture & Privacy

Peachytwo Dearly is designed around two core engineering guarantees: **strict couple-level data isolation** at the Postgres layer and **reproducible, signed SemVer releases** delivered straight to Android devices.

### 1. Strict 1-Partner Pairing & Supabase RLS Isolation

Multiple couples (and friends) can install the **exact same APK** pointing at the same Supabase project while remaining completely invisible to one another. Direct table inserts/deletes are revoked from client roles; pairing runs through atomic `SECURITY DEFINER` RPCs (`create_couple_space` & `pair_with_invite_code`) guarded by `enforce_single_couple_membership`, and every couple-scoped read/write enforces `couple_id = current_user_couple_id()`.

```mermaid
flowchart LR
    subgraph A["Couple A (Friends / You)"]
        A1["Partner A1\n(Android APK)"]
        A2["Partner A2\n(Android APK)"]
    end

    subgraph B["Couple B (Another Couple)"]
        B1["Partner B1\n(Same APK)"]
        B2["Partner B2\n(Same APK)"]
    end

    subgraph SB["Supabase Auth + Postgres"]
        AUTH["Supabase Auth\n(JWT auth.uid)"]
        RPC["Atomic Pairing RPCs\n(6-char 24h code · Max 2 members)"]
        RLS{"Row-Level Security\ncouple_id = current_user_couple_id()"}
        DBA[("Couple A Rows\n(couple_id = uuid-A)")]
        DBB[("Couple B Rows\n(couple_id = uuid-B)")]
    end

    A1 & A2 --> AUTH
    B1 & B2 --> AUTH
    AUTH --> RPC
    RPC --> RLS
    RLS -- "Allow uuid-A only" --> DBA
    RLS -- "Allow uuid-B only" --> DBB
    DBA -. "Zero cross-couple visibility" .- DBB
```

### 2. Automated `vX.Y.Z` SemVer Release & Signed APK Auto-Update Pipeline

Every Conventional Commit merged into `main` drives an automated release lifecycle — from version bumping and `flutter analyze` / `flutter test` verification to signed APK publishing and verified on-device installation:

```mermaid
flowchart LR
    CC["Conventional Commits\n(feat:, fix:, feat!:)"] --> RP["release-please\n(Bumps pubspec.yaml + vX.Y.Z tag)"]
    RP --> CI["GitHub Actions\n(flutter analyze + flutter test)"]
    CI --> SIGN["Build Signed APK\n(dearly-vX.Y.Z.apk + SHA-256)"]
    SIGN --> GH["GitHub Releases\n(releases/latest)"]
    GH --> APP["In-App UpdateService\n(SemVer compare + SHA-256 verify)"]
    APP --> INSTALL["Android Package Installer\n(1-Tap In-App Upgrade)"]
```

---

## Roadmap (`v0.1.0` → `v1.0.0`)

- [x] **Phase 0 (`v0.1.0`) — Foundation, Cute UI System & APK Auto-Updater**
  Flutter 3.50+ (`material_ui`) Android architecture, Strawberry Milk theme tokens, `release-please` SemVer workflow, signed APK pipeline, and SHA-256 verified in-app updater.
- [x] **Phase 1 (`v0.2.0`) — Cloud Accounts, Onboarding Wizard, 4 Themes & Strict 1-Partner Pairing**
  Delete-safe Supabase Auth + password recovery, 4 handcrafted pastel themes, relationship vibe wizard, atomic 6-character invite code & QR pairing with Realtime sync, and Postgres RLS isolation.
- [x] **Phase 2 (`v0.3.0`) — Cozy "Us" Dashboard** · Shipped
  Live mood and status updates, smart countdowns, sticky love notes with heart reactions, a shared quick-list, and the Bunny & Bear Android icon.
- [x] **Phase 3 (`v0.4.0`) — Date & Food Matcher (`/decide`)** · Shipped
  Tactile swipe-to-match food, movie & date-night deck, Bunny & Bear match celebration overlay, pastel Spin-the-Wheel tiebreaker across all 4 themes, and shared saved spots.
- [x] **Phase 4 (`v0.5.0`) — Daily Question & Mini-Games (`/play`)** · Shipped
  Open sealed answers together and build a daily streak. Compare secret votes in “Who’s More Likely To?” and write three-choice quizzes for each other in Know Me Trivia.
- [ ] **Phase 5 — Digital Memory Jar (`/memories`)**
  Private couple-scoped Supabase Storage photo memories, love notes, and milestone timeline.
- [ ] **Phase 6 — Bucket List & Date Fund (`/goals`)**
  Shared bucket list checklists, collaborative date-fund savings goals, and milestone celebrations.
- [ ] **Phase 7 (`v1.0.0`) — Polish, Offline Resilience & Release Hardening**
  Push reminders, offline-first caching, accessibility pass, and full `v1.0.0` production release.

---

## Self-Hosting / Local Dev

<details>
<summary><strong>🛠️ Developer Setup, Environment Variables &amp; Supabase Migrations</strong></summary>

### Prerequisites
- **Flutter SDK** `3.50+` (Dart SDK `^3.14.4`) & Android SDK (Android-only target; no iOS/web/desktop folders)
- A free [Supabase](https://supabase.com) project

### 1. Clone & Configure Environment
```bash
git clone https://github.com/YuriRinkashime/peachytwo-dearly.git
cd peachytwo-dearly
cp .env.example .env
```

Fill in `.env` with your Supabase project credentials (`.env` is gitignored — **never commit real keys or Android keystores**):
```dotenv
SUPABASE_URL=https://your-project-ref.supabase.co
SUPABASE_PUBLISHABLE_KEY=sb_publishable_your_key_here
```

### 2. Apply Supabase SQL Migrations
Run every migration in [`supabase/migrations/`](supabase/migrations/) in numerical order inside the Supabase SQL Editor (or via the Supabase CLI):
1. `supabase/migrations/001_phase1_couples.sql` — Creates `profiles`, `couples`, single-couple triggers, atomic pairing RPCs, strict RLS policies, and Realtime publication.
2. `supabase/migrations/002_phase2_us_dashboard.sql` — Adds the shared moods, countdowns, love notes, and quick-list for Home.

### 3. Install Dependencies, Verify & Run
```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

### 4. Building a Local Release APK
For release builds, pass credentials via `--dart-define` (debug builds fall back to `.env` automatically):
```bash
flutter build apk --release \
  --dart-define="SUPABASE_URL=https://your-project-ref.supabase.co" \
  --dart-define="SUPABASE_PUBLISHABLE_KEY=sb_publishable_your_key_here"
```

### Tech Stack Snapshot
- **UI**: Flutter (`package:material_ui/material_ui.dart`), `google_fonts` (Quicksand & Nunito), `flutter_animate`, `qr_flutter`
- **Routing & State**: `go_router` + `flutter_riverpod`
- **Backend**: `supabase_flutter` (Auth, Postgres RLS, Realtime, Storage)
- **Updater**: `dio`, `package_info_plus`, `path_provider`, `open_filex`, `crypto`

</details>

---

## Contributing & License

Contributions, bug reports, and cozy feature ideas are warmly welcome! Please check out [`CONTRIBUTING.md`](CONTRIBUTING.md) for our Conventional Commits (`vX.Y.Z`), `flutter analyze` / `flutter test`, and couple-privacy guidelines.

Released under the [MIT License](LICENSE) © 2026 [YuriRinkashime](https://github.com/YuriRinkashime).
