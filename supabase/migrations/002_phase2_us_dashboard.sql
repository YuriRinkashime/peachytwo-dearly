-- =============================================================================
-- Peachytwo Dearly — Phase 2: Cozy Us Dashboard
-- Migration: 002_phase2_us_dashboard.sql
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Tables
-- -----------------------------------------------------------------------------

-- a) Live Mood & Status Pills (1 row per partner, synced within the couple)
create table if not exists public.couple_statuses (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  couple_id uuid not null references public.couples(id) on delete cascade,
  mood_emoji text not null
    check (char_length(trim(mood_emoji)) between 1 and 16),
  mood_label text not null
    check (char_length(trim(mood_label)) between 1 and 40),
  status_note text
    check (status_note is null or char_length(status_note) <= 80),
  updated_at timestamptz not null default now()
);

create index if not exists idx_couple_statuses_couple_id
  on public.couple_statuses (couple_id);

drop trigger if exists trg_couple_statuses_set_updated_at on public.couple_statuses;
create trigger trg_couple_statuses_set_updated_at
  before update on public.couple_statuses
  for each row
  execute function public.set_updated_at();

-- b) Smart Couple-Type Countdowns
create table if not exists public.couple_countdowns (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  title text not null
    check (char_length(trim(title)) between 1 and 80),
  target_date date not null,
  icon_emoji text not null default '💕'
    check (char_length(trim(icon_emoji)) between 1 and 16),
  is_primary boolean not null default false,
  created_by uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now()
);

create index if not exists idx_couple_countdowns_couple_date
  on public.couple_countdowns (couple_id, target_date asc);

create index if not exists idx_couple_countdowns_created_by
  on public.couple_countdowns (created_by);

-- c) Sticky Love Notes
create table if not exists public.love_notes (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  author_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  content text not null
    check (char_length(trim(content)) between 1 and 240),
  paper_tint text not null default 'blush'
    check (paper_tint in ('blush', 'peach', 'butter', 'mint', 'lavender')),
  is_hearted boolean not null default false,
  created_at timestamptz not null default now()
);

create index if not exists idx_love_notes_couple_created
  on public.love_notes (couple_id, created_at desc);

create index if not exists idx_love_notes_author_id
  on public.love_notes (author_id);

-- d) Shared Quick-List Items
create table if not exists public.shared_list_items (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  title text not null
    check (char_length(trim(title)) between 1 and 120),
  category text not null default 'errands'
    check (category in ('errands', 'groceries', 'date_ideas')),
  is_done boolean not null default false,
  created_by uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  completed_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

create index if not exists idx_shared_list_items_couple_state
  on public.shared_list_items (couple_id, is_done, created_at desc);

create index if not exists idx_shared_list_items_created_by
  on public.shared_list_items (created_by);

create index if not exists idx_shared_list_items_completed_by
  on public.shared_list_items (completed_by)
  where completed_by is not null;

-- -----------------------------------------------------------------------------
-- 2. Grants & Row-Level Security (Strict 1-Partner Couple Isolation)
-- -----------------------------------------------------------------------------

alter table public.couple_statuses enable row level security;
alter table public.couple_countdowns enable row level security;
alter table public.love_notes enable row level security;
alter table public.shared_list_items enable row level security;

-- couple_statuses grants (table-level update needed for PostgREST upsert;
-- RLS WITH CHECK locks user_id = auth.uid() and couple_id = current_user_couple_id())
revoke all on public.couple_statuses from anon, authenticated;
grant select, insert, update, delete on public.couple_statuses to authenticated;

-- couple_countdowns grants
revoke all on public.couple_countdowns from anon, authenticated;
grant select, insert, delete on public.couple_countdowns to authenticated;
grant update (title, target_date, icon_emoji, is_primary)
  on public.couple_countdowns to authenticated;

-- love_notes grants (partner may only toggle is_hearted)
revoke all on public.love_notes from anon, authenticated;
grant select, insert, delete on public.love_notes to authenticated;
grant update (is_hearted) on public.love_notes to authenticated;

-- shared_list_items grants
revoke all on public.shared_list_items from anon, authenticated;
grant select, insert, delete on public.shared_list_items to authenticated;
grant update (title, category, is_done, completed_by)
  on public.shared_list_items to authenticated;

-- couple_statuses policies
drop policy if exists "couple_statuses_select_couple" on public.couple_statuses;
create policy "couple_statuses_select_couple"
  on public.couple_statuses
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

drop policy if exists "couple_statuses_insert_own" on public.couple_statuses;
create policy "couple_statuses_insert_own"
  on public.couple_statuses
  for insert
  to authenticated
  with check (
    user_id = (select auth.uid())
    and couple_id = (select public.current_user_couple_id())
  );

drop policy if exists "couple_statuses_update_own" on public.couple_statuses;
create policy "couple_statuses_update_own"
  on public.couple_statuses
  for update
  to authenticated
  using (
    user_id = (select auth.uid())
    and couple_id = (select public.current_user_couple_id())
  )
  with check (
    user_id = (select auth.uid())
    and couple_id = (select public.current_user_couple_id())
  );

drop policy if exists "couple_statuses_delete_own" on public.couple_statuses;
create policy "couple_statuses_delete_own"
  on public.couple_statuses
  for delete
  to authenticated
  using (
    user_id = (select auth.uid())
    and couple_id = (select public.current_user_couple_id())
  );

-- couple_countdowns policies
drop policy if exists "couple_countdowns_select_couple" on public.couple_countdowns;
create policy "couple_countdowns_select_couple"
  on public.couple_countdowns
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

drop policy if exists "couple_countdowns_insert_couple" on public.couple_countdowns;
create policy "couple_countdowns_insert_couple"
  on public.couple_countdowns
  for insert
  to authenticated
  with check (
    couple_id = (select public.current_user_couple_id())
    and created_by = (select auth.uid())
  );

drop policy if exists "couple_countdowns_update_couple" on public.couple_countdowns;
create policy "couple_countdowns_update_couple"
  on public.couple_countdowns
  for update
  to authenticated
  using (couple_id = (select public.current_user_couple_id()))
  with check (couple_id = (select public.current_user_couple_id()));

drop policy if exists "couple_countdowns_delete_couple" on public.couple_countdowns;
create policy "couple_countdowns_delete_couple"
  on public.couple_countdowns
  for delete
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

-- love_notes policies
drop policy if exists "love_notes_select_couple" on public.love_notes;
create policy "love_notes_select_couple"
  on public.love_notes
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

drop policy if exists "love_notes_insert_author" on public.love_notes;
create policy "love_notes_insert_author"
  on public.love_notes
  for insert
  to authenticated
  with check (
    couple_id = (select public.current_user_couple_id())
    and author_id = (select auth.uid())
    and is_hearted = false
  );

drop policy if exists "love_notes_update_partner_heart" on public.love_notes;
create policy "love_notes_update_partner_heart"
  on public.love_notes
  for update
  to authenticated
  using (
    couple_id = (select public.current_user_couple_id())
    and author_id <> (select auth.uid())
  )
  with check (
    couple_id = (select public.current_user_couple_id())
    and author_id <> (select auth.uid())
  );

drop policy if exists "love_notes_delete_author" on public.love_notes;
create policy "love_notes_delete_author"
  on public.love_notes
  for delete
  to authenticated
  using (
    couple_id = (select public.current_user_couple_id())
    and author_id = (select auth.uid())
  );

-- shared_list_items policies
drop policy if exists "shared_list_items_select_couple" on public.shared_list_items;
create policy "shared_list_items_select_couple"
  on public.shared_list_items
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

drop policy if exists "shared_list_items_insert_couple" on public.shared_list_items;
create policy "shared_list_items_insert_couple"
  on public.shared_list_items
  for insert
  to authenticated
  with check (
    couple_id = (select public.current_user_couple_id())
    and created_by = (select auth.uid())
  );

drop policy if exists "shared_list_items_update_couple" on public.shared_list_items;
create policy "shared_list_items_update_couple"
  on public.shared_list_items
  for update
  to authenticated
  using (couple_id = (select public.current_user_couple_id()))
  with check (couple_id = (select public.current_user_couple_id()));

drop policy if exists "shared_list_items_delete_couple" on public.shared_list_items;
create policy "shared_list_items_delete_couple"
  on public.shared_list_items
  for delete
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

-- -----------------------------------------------------------------------------
-- 3. Realtime Publication & Replica Identity
-- -----------------------------------------------------------------------------

alter table public.couple_statuses replica identity full;
alter table public.couple_countdowns replica identity full;
alter table public.love_notes replica identity full;
alter table public.shared_list_items replica identity full;

do $$
declare
  v_table text;
begin
  if exists (
    select 1 from pg_publication where pubname = 'supabase_realtime'
  ) then
    foreach v_table in array array[
      'couple_statuses',
      'couple_countdowns',
      'love_notes',
      'shared_list_items'
    ] loop
      if not exists (
        select 1
        from pg_publication_tables
        where pubname = 'supabase_realtime'
          and schemaname = 'public'
          and tablename = v_table
      ) then
        execute format(
          'alter publication supabase_realtime add table public.%I',
          v_table
        );
      end if;
    end loop;
  end if;
end;
$$;
