-- =============================================================================
-- Peachytwo Dearly — Phase 6: Storage, Profile Upgrades, Monthsary Hub & Fixes
-- Migration: 006_phase6_monthsary_profile_and_fixes.sql
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Supabase Storage Bucket (`dearly-media`) & Strict Couple RLS
-- -----------------------------------------------------------------------------

insert into storage.buckets (
  id,
  name,
  public,
  file_size_limit,
  allowed_mime_types
)
values (
  'dearly-media',
  'dearly-media',
  false,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "dearly_media_select" on storage.objects;
create policy "dearly_media_select"
  on storage.objects
  for select
  to authenticated
  using (
    bucket_id = 'dearly-media'
    and (
      (
        (storage.foldername(name))[1] = 'avatars'
        and (
          (storage.foldername(name))[2] = (select auth.uid())::text
          or exists (
            select 1
            from public.profiles p
            where p.id::text = (storage.foldername(name))[2]
              and p.couple_id is not null
              and p.couple_id = (select public.current_user_couple_id())
          )
        )
      )
      or (
        (storage.foldername(name))[1] = 'monthsary'
        and (storage.foldername(name))[2] = (select public.current_user_couple_id())::text
      )
    )
  );

drop policy if exists "dearly_media_insert" on storage.objects;
create policy "dearly_media_insert"
  on storage.objects
  for insert
  to authenticated
  with check (
    bucket_id = 'dearly-media'
    and (
      (
        (storage.foldername(name))[1] = 'avatars'
        and (storage.foldername(name))[2] = (select auth.uid())::text
      )
      or (
        (storage.foldername(name))[1] = 'monthsary'
        and (storage.foldername(name))[2] = (select public.current_user_couple_id())::text
      )
    )
  );

drop policy if exists "dearly_media_update" on storage.objects;
create policy "dearly_media_update"
  on storage.objects
  for update
  to authenticated
  using (
    bucket_id = 'dearly-media'
    and (
      (
        (storage.foldername(name))[1] = 'avatars'
        and (storage.foldername(name))[2] = (select auth.uid())::text
      )
      or (
        (storage.foldername(name))[1] = 'monthsary'
        and (storage.foldername(name))[2] = (select public.current_user_couple_id())::text
      )
    )
  )
  with check (
    bucket_id = 'dearly-media'
    and (
      (
        (storage.foldername(name))[1] = 'avatars'
        and (storage.foldername(name))[2] = (select auth.uid())::text
      )
      or (
        (storage.foldername(name))[1] = 'monthsary'
        and (storage.foldername(name))[2] = (select public.current_user_couple_id())::text
      )
    )
  );

drop policy if exists "dearly_media_delete" on storage.objects;
create policy "dearly_media_delete"
  on storage.objects
  for delete
  to authenticated
  using (
    bucket_id = 'dearly-media'
    and (
      (
        (storage.foldername(name))[1] = 'avatars'
        and (storage.foldername(name))[2] = (select auth.uid())::text
      )
      or (
        (storage.foldername(name))[1] = 'monthsary'
        and (storage.foldername(name))[2] = (select public.current_user_couple_id())::text
      )
    )
  );

-- -----------------------------------------------------------------------------
-- 2. Profile Upgrades (`profiles`: bio, avatar_url, birthday_visibility)
-- -----------------------------------------------------------------------------

alter table public.profiles
  add column if not exists bio text,
  add column if not exists avatar_url text,
  add column if not exists birthday_visibility text not null default 'private';

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'profiles_bio_length_check'
      and conrelid = 'public.profiles'::regclass
  ) then
    alter table public.profiles
      add constraint profiles_bio_length_check
      check (bio is null or char_length(bio) <= 160);
  end if;

  if not exists (
    select 1
    from pg_constraint
    where conname = 'profiles_birthday_visibility_check'
      and conrelid = 'public.profiles'::regclass
  ) then
    alter table public.profiles
      add constraint profiles_birthday_visibility_check
      check (birthday_visibility in ('private', 'public'));
  end if;
end;
$$;

grant update (bio, avatar_url, birthday_visibility)
  on public.profiles to authenticated;

-- -----------------------------------------------------------------------------
-- 3. Monthsary Hub (`couples.celebrate_monthsary`, entries & items)
-- -----------------------------------------------------------------------------

alter table public.couples
  add column if not exists celebrate_monthsary boolean not null default false;

grant update (celebrate_monthsary)
  on public.couples to authenticated;

-- Replace create_couple_space with optional p_celebrate_monthsary parameter
drop function if exists public.create_couple_space(text, date);

create or replace function public.create_couple_space(
  p_couple_type text,
  p_anniversary date default null,
  p_celebrate_monthsary boolean default false
)
returns public.couples
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple public.couples;
  v_code char(6);
  v_celebrate boolean := coalesce(p_celebrate_monthsary, false);
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  if p_couple_type not in (
    'long_distance',
    'dating',
    'living_together',
    'engaged_married'
  ) then
    raise exception 'INVALID_COUPLE_TYPE';
  end if;

  insert into public.profiles (id)
  values (v_uid)
  on conflict (id) do nothing;

  perform 1
  from public.profiles
  where id = v_uid
  for update;

  select *
  into v_couple
  from public.couples
  where partner_a_id = v_uid or partner_b_id = v_uid
  for update;

  if found then
    if v_couple.partner_b_id is not null then
      raise exception 'ALREADY_PAIRED';
    end if;

    if v_couple.invite_code is null
       or v_couple.invite_expires_at is null
       or v_couple.invite_expires_at <= now() then
      v_code := public.generate_couple_invite_code();

      update public.couples
      set couple_type = p_couple_type,
          anniversary_date = coalesce(p_anniversary, anniversary_date),
          celebrate_monthsary = v_celebrate,
          invite_code = v_code,
          invite_expires_at = now() + interval '24 hours',
          updated_at = now()
      where id = v_couple.id
      returning * into v_couple;
    else
      update public.couples
      set couple_type = p_couple_type,
          anniversary_date = coalesce(p_anniversary, anniversary_date),
          celebrate_monthsary = v_celebrate,
          updated_at = now()
      where id = v_couple.id
      returning * into v_couple;
    end if;

    update public.profiles
    set couple_id = v_couple.id,
        updated_at = now()
    where id = v_uid
      and couple_id is distinct from v_couple.id;

    return v_couple;
  end if;

  v_code := public.generate_couple_invite_code();

  insert into public.couples (
    partner_a_id,
    couple_type,
    anniversary_date,
    celebrate_monthsary,
    invite_code,
    invite_expires_at
  )
  values (
    v_uid,
    p_couple_type,
    p_anniversary,
    v_celebrate,
    v_code,
    now() + interval '24 hours'
  )
  returning * into v_couple;

  update public.profiles
  set couple_id = v_couple.id,
      updated_at = now()
  where id = v_uid;

  return v_couple;
end;
$$;

revoke all on function public.create_couple_space(text, date, boolean) from public, anon;
grant execute on function public.create_couple_space(text, date, boolean) to authenticated;

-- Replace update_couple_details with optional p_celebrate_monthsary parameter
drop function if exists public.update_couple_details(text, date);

create or replace function public.update_couple_details(
  p_couple_type text,
  p_anniversary date default null,
  p_celebrate_monthsary boolean default null
)
returns public.couples
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_couple public.couples;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  if p_couple_type not in (
    'long_distance',
    'dating',
    'living_together',
    'engaged_married'
  ) then
    raise exception 'INVALID_COUPLE_TYPE';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  update public.couples
  set
    couple_type = p_couple_type,
    anniversary_date = p_anniversary,
    celebrate_monthsary = coalesce(p_celebrate_monthsary, celebrate_monthsary),
    updated_at = now()
  where id = v_couple_id
    and (partner_a_id = v_uid or partner_b_id = v_uid)
  returning * into v_couple;

  if not found then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  return v_couple;
end;
$$;

revoke all on function public.update_couple_details(text, date, boolean) from public, anon;
grant execute on function public.update_couple_details(text, date, boolean) to authenticated;

-- Monthsary entries (1 per couple per month_number)
create table if not exists public.monthsary_entries (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  month_number integer not null check (month_number >= 1),
  target_date date not null,
  plan_summary text not null default ''
    check (char_length(plan_summary) <= 400),
  ideas_notes text not null default ''
    check (char_length(ideas_notes) <= 600),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint monthsary_entries_couple_month_unique unique (couple_id, month_number)
);

drop trigger if exists trg_monthsary_entries_set_updated_at on public.monthsary_entries;
create trigger trg_monthsary_entries_set_updated_at
  before update on public.monthsary_entries
  for each row
  execute function public.set_updated_at();

-- Monthsary items (gift links, proof photos, todos, ideas)
create table if not exists public.monthsary_items (
  id uuid primary key default gen_random_uuid(),
  entry_id uuid not null references public.monthsary_entries(id) on delete cascade,
  couple_id uuid not null references public.couples(id) on delete cascade,
  item_type text not null
    check (item_type in ('gift_link', 'proof_photo', 'todo', 'idea')),
  title text not null
    check (char_length(trim(title)) between 1 and 120),
  url text
    check (url is null or char_length(url) <= 500),
  storage_path text
    check (storage_path is null or char_length(storage_path) <= 500),
  note text
    check (note is null or char_length(note) <= 240),
  is_done boolean not null default false,
  created_by uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now()
);

create index if not exists idx_monthsary_items_entry_created
  on public.monthsary_items (entry_id, created_at desc);

create index if not exists idx_monthsary_items_couple_entry
  on public.monthsary_items (couple_id, entry_id);

create index if not exists idx_monthsary_items_created_by
  on public.monthsary_items (created_by);

alter table public.monthsary_entries enable row level security;
alter table public.monthsary_items enable row level security;

revoke all on public.monthsary_entries from anon, authenticated;
grant select, insert, update, delete on public.monthsary_entries to authenticated;

revoke all on public.monthsary_items from anon, authenticated;
grant select, insert, update, delete on public.monthsary_items to authenticated;

-- monthsary_entries policies
drop policy if exists "monthsary_entries_select_couple" on public.monthsary_entries;
create policy "monthsary_entries_select_couple"
  on public.monthsary_entries
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

drop policy if exists "monthsary_entries_insert_couple" on public.monthsary_entries;
create policy "monthsary_entries_insert_couple"
  on public.monthsary_entries
  for insert
  to authenticated
  with check (couple_id = (select public.current_user_couple_id()));

drop policy if exists "monthsary_entries_update_couple" on public.monthsary_entries;
create policy "monthsary_entries_update_couple"
  on public.monthsary_entries
  for update
  to authenticated
  using (couple_id = (select public.current_user_couple_id()))
  with check (couple_id = (select public.current_user_couple_id()));

drop policy if exists "monthsary_entries_delete_couple" on public.monthsary_entries;
create policy "monthsary_entries_delete_couple"
  on public.monthsary_entries
  for delete
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

-- monthsary_items policies
drop policy if exists "monthsary_items_select_couple" on public.monthsary_items;
create policy "monthsary_items_select_couple"
  on public.monthsary_items
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

drop policy if exists "monthsary_items_insert_couple" on public.monthsary_items;
create policy "monthsary_items_insert_couple"
  on public.monthsary_items
  for insert
  to authenticated
  with check (
    couple_id = (select public.current_user_couple_id())
    and created_by = (select auth.uid())
    and exists (
      select 1
      from public.monthsary_entries e
      where e.id = monthsary_items.entry_id
        and e.couple_id = (select public.current_user_couple_id())
    )
  );

drop policy if exists "monthsary_items_update_couple" on public.monthsary_items;
create policy "monthsary_items_update_couple"
  on public.monthsary_items
  for update
  to authenticated
  using (couple_id = (select public.current_user_couple_id()))
  with check (couple_id = (select public.current_user_couple_id()));

drop policy if exists "monthsary_items_delete_couple" on public.monthsary_items;
create policy "monthsary_items_delete_couple"
  on public.monthsary_items
  for delete
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

-- Realtime for Monthsary tables
alter table public.monthsary_entries replica identity full;
alter table public.monthsary_items replica identity full;

do $$
declare
  v_table text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    foreach v_table in array array[
      'monthsary_entries',
      'monthsary_items'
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

-- -----------------------------------------------------------------------------
-- 4. Boop Anti-Spam 5-Minute Cooldown
-- -----------------------------------------------------------------------------

create index if not exists idx_couple_notifications_sender_type_created
  on public.couple_notifications (sender_id, type, created_at desc)
  where sender_id is not null;

drop function if exists public.send_partner_boop(text);

create or replace function public.send_partner_boop(
  p_message text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_couple public.couples;
  v_partner_id uuid;
  v_sender_name text;
  v_clean_message text;
  v_title text;
  v_body text;
  v_now timestamptz := now();
  v_last_boop_at timestamptz;
  v_retry_seconds integer;
  v_notif public.couple_notifications;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  -- Serialize concurrent boop taps from the same sender.
  perform 1
  from public.profiles
  where id = v_uid
  for update;

  select *
  into v_couple
  from public.couples
  where id = v_couple_id
    and (partner_a_id = v_uid or partner_b_id = v_uid);

  if not found then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  v_partner_id := case
    when v_couple.partner_a_id = v_uid then v_couple.partner_b_id
    else v_couple.partner_a_id
  end;

  if v_partner_id is null then
    raise exception 'PARTNER_NOT_PAIRED';
  end if;

  -- Enforce 5-minute cooldown per sender.
  select created_at
  into v_last_boop_at
  from public.couple_notifications
  where sender_id = v_uid
    and type = 'boop'
  order by created_at desc
  limit 1;

  if v_last_boop_at is not null
     and v_last_boop_at > (v_now - interval '5 minutes') then
    v_retry_seconds := greatest(
      1,
      ceil(extract(epoch from ((v_last_boop_at + interval '5 minutes') - v_now)))::integer
    );
    return jsonb_build_object(
      'sent', false,
      'retry_after_seconds', v_retry_seconds,
      'notification', null
    );
  end if;

  select coalesce(nullif(trim(nickname), ''), 'Your partner')
  into v_sender_name
  from public.profiles
  where id = v_uid;

  v_clean_message := nullif(trim(coalesce(p_message, '')), '');
  if v_clean_message is not null and char_length(v_clean_message) > 240 then
    raise exception 'INVALID_BOOP_MESSAGE';
  end if;

  v_title := left(v_sender_name || ' booped you! 🍑', 100);
  v_body := coalesce(
    v_clean_message,
    'Sending a tiny tap to say I''m thinking of you right now 💕'
  );

  insert into public.couple_notifications (
    couple_id,
    recipient_id,
    sender_id,
    type,
    title,
    body
  )
  values (
    v_couple_id,
    v_partner_id,
    v_uid,
    'boop',
    v_title,
    v_body
  )
  returning * into v_notif;

  return jsonb_build_object(
    'sent', true,
    'retry_after_seconds', 300,
    'notification', to_jsonb(v_notif)
  );
end;
$$;

revoke all on function public.send_partner_boop(text) from public, anon;
grant execute on function public.send_partner_boop(text) to authenticated;

create or replace function public.get_boop_cooldown_seconds()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_now timestamptz := now();
  v_last_boop_at timestamptz;
begin
  if v_uid is null then
    return 0;
  end if;

  select created_at
  into v_last_boop_at
  from public.couple_notifications
  where sender_id = v_uid
    and type = 'boop'
  order by created_at desc
  limit 1;

  if v_last_boop_at is null
     or v_last_boop_at <= (v_now - interval '5 minutes') then
    return 0;
  end if;

  return greatest(
    1,
    ceil(extract(epoch from ((v_last_boop_at + interval '5 minutes') - v_now)))::integer
  );
end;
$$;

revoke all on function public.get_boop_cooldown_seconds() from public, anon;
grant execute on function public.get_boop_cooldown_seconds() to authenticated;

-- -----------------------------------------------------------------------------
-- 5. Play Together: Anti-Spam Cap, 38 Prompts & "Nobody" Vote Option
-- -----------------------------------------------------------------------------

alter table public.likely_votes
  alter column picked_user_id drop not null,
  add column if not exists is_nobody boolean not null default false;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'likely_votes_pick_or_nobody_check'
      and conrelid = 'public.likely_votes'::regclass
  ) then
    alter table public.likely_votes
      add constraint likely_votes_pick_or_nobody_check
      check (
        (is_nobody = true and picked_user_id is null)
        or (is_nobody = false and picked_user_id is not null)
      );
  end if;
end;
$$;

-- Update create_likely_round: 3-open-round anti-spam cap + 38 varied prompts
create or replace function public.create_likely_round(
  p_prompt_text text default null
)
returns public.likely_rounds
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_open_count integer := 0;
  v_clean text;
  v_is_preset boolean := false;
  v_chosen_prompt text;
  v_round public.likely_rounds;
  v_presets constant text[] := array[
    'Who''s more likely to fall asleep 15 minutes into movie night?',
    'Who''s more likely to say "I''m not hungry" and then eat half the fries?',
    'Who''s more likely to adopt a stray cat on a random Tuesday?',
    'Who''s more likely to plan a whole trip down to the snack stops?',
    'Who''s more likely to cry first during a sweet Pixar movie?',
    'Who''s more likely to spend 20 minutes taking the "perfect" food photo?',
    'Who''s more likely to forget where they put their phone while holding it?',
    'Who''s more likely to start singing loudly in the car at a red light?',
    'Who''s more likely to suggest midnight dessert out of nowhere?',
    'Who''s more likely to overpack for a two-day weekend getaway?',
    'Who''s more likely to win a chaotic board game night?',
    'Who''s more likely to say "just one more episode" at 1 AM?',
    'Who''s more likely to steal all the blankets before sunrise?',
    'Who''s more likely to befriend the neighborhood dog on a walk?',
    'Who''s more likely to spontaneously buy matching cozy hoodies?',
    'Who''s more likely to burn toast while trying to make a fancy brunch?',
    'Who''s more likely to remember the exact date of a tiny random memory?',
    'Who''s more likely to turn a quick grocery run into a two-hour adventure?',
    'Who''s more likely to send five voice notes in a row when excited?',
    'Who''s more likely to leave cute surprise notes in unexpected places?',
    'Who''s more likely to get lost even with GPS on full volume?',
    'Who''s more likely to pick the spiciest dish on the menu and regret it?',
    'Who''s more likely to start laughing at the worst possible serious moment?',
    'Who''s more likely to wake up early just to make coffee for the other?',
    'Who''s more likely to spend an hour choosing what to watch and pick an old favorite?',
    'Who''s more likely to come home with a new houseplant nobody planned for?',
    'Who''s more likely to survive longer in a cozy zombie apocalypse?',
    'Who''s more likely to accidentally spoil a surprise gift because they''re too excited?',
    'Who''s more likely to order iced coffee even when it''s pouring rain outside?',
    'Who''s more likely to insist on taking the scenic route just for the view?',
    'Who''s more likely to hoard cute mugs and stationery we definitely don''t need?',
    'Who''s more likely to hit snooze four times before finally rolling out of bed?',
    'Who''s more likely to turn a random weekday dinner into a candlelit date?',
    'Who''s more likely to memorize every lyric to a goofy throwback song?',
    'Who''s more likely to talk to animals in a tiny baby voice in public?',
    'Who''s more likely to suggest redecorating the whole room at midnight?',
    'Who''s more likely to keep every movie ticket and tiny souvenir in a secret box?',
    'Who''s more likely to win an impromptu kitchen dance-off?'
  ];
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  -- Serialize concurrent round creation so the 3-open-round cap is atomic.
  perform 1
  from public.couples
  where id = v_couple_id
  for update;

  select count(*)
  into v_open_count
  from public.likely_rounds
  where couple_id = v_couple_id
    and both_voted_at is null;

  if v_open_count >= 3 then
    raise exception 'TOO_MANY_OPEN_ROUNDS: Finish your open rounds first before starting a new one!';
  end if;

  v_clean := trim(coalesce(p_prompt_text, ''));
  if char_length(v_clean) > 0 then
    if char_length(v_clean) > 160 then
      raise exception 'INVALID_PROMPT_TEXT';
    end if;
    v_chosen_prompt := v_clean;
    v_is_preset := false;
  else
    v_is_preset := true;
    select p.prompt_text
    into v_chosen_prompt
    from unnest(v_presets) as p(prompt_text)
    order by
      (
        select max(lr.created_at)
        from public.likely_rounds lr
        where lr.couple_id = v_couple_id
          and lr.prompt_text = p.prompt_text
      ) asc nulls first,
      random()
    limit 1;
  end if;

  insert into public.likely_rounds (
    couple_id,
    prompt_text,
    is_preset,
    created_by
  )
  values (
    v_couple_id,
    v_chosen_prompt,
    v_is_preset,
    v_uid
  )
  returning * into v_round;

  return v_round;
end;
$$;

revoke all on function public.create_likely_round(text) from public, anon;
grant execute on function public.create_likely_round(text) to authenticated;

-- Replace submit_likely_vote to support optional p_is_nobody while staying backward compatible
drop function if exists public.submit_likely_vote(uuid, uuid);

create or replace function public.submit_likely_vote(
  p_round_id uuid,
  p_picked_user_id uuid default null,
  p_is_nobody boolean default false
)
returns public.likely_rounds
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_round public.likely_rounds;
  v_partner_a_id uuid;
  v_partner_b_id uuid;
  v_vote_count integer;
  v_now timestamptz := now();
  v_is_nobody boolean := coalesce(p_is_nobody, false);
  v_picked_user_id uuid := case when coalesce(p_is_nobody, false) then null else p_picked_user_id end;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  if p_round_id is null then
    raise exception 'INVALID_VOTE_INPUT';
  end if;

  if not v_is_nobody and v_picked_user_id is null then
    raise exception 'INVALID_VOTE_INPUT';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  select *
  into v_round
  from public.likely_rounds
  where id = p_round_id
  for update;

  if not found or v_round.couple_id <> v_couple_id then
    raise exception 'ROUND_NOT_FOUND';
  end if;

  if v_round.both_voted_at is not null then
    raise exception 'ROUND_ALREADY_REVEALED';
  end if;

  select partner_a_id, partner_b_id
  into v_partner_a_id, v_partner_b_id
  from public.couples
  where id = v_couple_id;

  if v_uid <> v_partner_a_id and v_uid <> v_partner_b_id then
    raise exception 'NOT_COUPLE_MEMBER';
  end if;

  if not v_is_nobody
     and v_picked_user_id <> v_partner_a_id
     and (v_partner_b_id is null or v_picked_user_id <> v_partner_b_id) then
    raise exception 'INVALID_PICKED_USER';
  end if;

  insert into public.likely_votes (
    round_id,
    couple_id,
    voter_id,
    picked_user_id,
    is_nobody,
    voted_at
  )
  values (
    p_round_id,
    v_couple_id,
    v_uid,
    v_picked_user_id,
    v_is_nobody,
    v_now
  )
  on conflict (round_id, voter_id)
  do update set
    picked_user_id = excluded.picked_user_id,
    is_nobody = excluded.is_nobody,
    voted_at = v_now;

  select count(distinct voter_id)
  into v_vote_count
  from public.likely_votes
  where round_id = p_round_id
    and couple_id = v_couple_id;

  if v_vote_count >= 2 then
    update public.likely_rounds
    set both_voted_at = v_now
    where id = p_round_id
    returning * into v_round;
  end if;

  return v_round;
end;
$$;

revoke all on function public.submit_likely_vote(uuid, uuid, boolean) from public, anon;
grant execute on function public.submit_likely_vote(uuid, uuid, boolean) to authenticated;

-- -----------------------------------------------------------------------------
-- 6. Decide Partner-Swiped Hint RPC (No Spoiler of `liked`)
-- -----------------------------------------------------------------------------

create or replace function public.get_decide_partner_swiped_card_ids()
returns uuid[]
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_card_ids uuid[];
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    return '{}'::uuid[];
  end if;

  select coalesce(array_agg(distinct s.card_id), '{}'::uuid[])
  into v_card_ids
  from public.decide_swipes s
  join public.decide_cards c on c.id = s.card_id
  where s.couple_id = v_couple_id
    and c.couple_id = v_couple_id
    and c.is_archived = false
    and s.user_id <> v_uid;

  return v_card_ids;
end;
$$;

revoke all on function public.get_decide_partner_swiped_card_ids() from public, anon;
grant execute on function public.get_decide_partner_swiped_card_ids() to authenticated;
