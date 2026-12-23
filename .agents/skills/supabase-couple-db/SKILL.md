---
name: supabase-couple-db
description: "Design Supabase Postgres tables, RLS policies, invite-code pairing, migrations, and Riverpod repositories with strict 1-partner couple isolation (couple_id). Don't use for UI styling, APK auto-updating, or release/SemVer tasks."
---

# Supabase Couple DB & Strict 1-Partner Isolation

## Core Invariant (1-Partner Couple Isolation)
- Every authenticated user (`auth.users.id`) maps to a `profiles` row (`id uuid primary key references auth.users`).
- A `couples` table represents a private pair of **at most 2 users** (`partner_a_id`, `partner_b_id`, unique constraints preventing a user from belonging to two active couples simultaneously).
- **Every** shared feature table (`memories`, `goals`, `decisions`, `game_sessions`, etc.) MUST include:
  - `couple_id uuid not null references public.couples(id) on delete cascade`
  - `created_by uuid not null references auth.users(id)`
  - `created_at timestamptz not null default now()`

## Mandatory RLS Pattern
- Enable RLS on **100% of tables** (`alter table ... enable row level security;`).
- Create a `SECURITY DEFINER` helper function (with fixed `search_path = public`) such as `current_user_couple_id()` returning the active `couple_id` for `auth.uid()`.
- Standard policy for every couple-scoped table:
  - `SELECT / INSERT / UPDATE / DELETE`: `couple_id = public.current_user_couple_id()`.
  - `INSERT` additionally enforces `created_by = auth.uid()`.
- Storage buckets (e.g., `couple-memories`) must scope object paths as `<couple_id>/<filename>` and enforce storage RLS matching `foldername(name)[1] = public.current_user_couple_id()::text`.

## Invite-Code Pairing Flow
- Unpaired user creates a `couples` row with `partner_a_id = auth.uid()`, `partner_b_id = null`, and a short random `invite_code` with expiration.
- Joining partner calls a single atomic Postgres RPC (`join_couple_by_code(code text)`) that:
  1. Verifies caller is not already in an active couple.
  2. Verifies target couple exists, is not expired, `partner_b_id is null`, and `partner_a_id <> auth.uid()`.
  3. Sets `partner_b_id = auth.uid()` and clears/invalidates the invite code in one transaction.

## Flutter & Riverpod Integration
- Keep credentials in `.env` (loaded via `--dart-define` or gitignored `.env`)—never hardcode keys in `lib/`.
- Place feature repositories under `lib/features/<feature>/data/` and expose state via `flutter_riverpod` providers.
- Never trust client-supplied `couple_id` alone; rely on RLS as the security boundary.
- Store SQL schema changes as ordered files under `supabase/migrations/`.
