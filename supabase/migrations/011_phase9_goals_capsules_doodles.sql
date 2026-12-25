-- =============================================================================
-- Peachytwo Dearly — Phase 9 (v0.10.0 Part 2):
--   1. Storage RLS extensions (`goals/`, `capsules/`, `doodles/`)
--   2. Bucket List (`couple_bucket_items`)
--   3. Date Fund Savings Jars (`couple_savings_jars`, `couple_savings_logs`, RPC)
--   4. Open-When Time Capsules (`couple_time_capsules`, masking & unlock RPCs)
--   5. Shared Doodle Pad (`couple_doodles`, publish RPC, notification types)
--   6. Realtime Publication & REPLICA IDENTITY FULL
-- Migration: 011_phase9_goals_capsules_doodles.sql
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Storage RLS Updates (`dearly-media`: + goals, capsules, doodles)
-- -----------------------------------------------------------------------------

alter policy "dearly_media_select"
  on storage.objects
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
          or exists (
            select 1
            from public.memory_posts mp
            where mp.author_id::text = (storage.foldername(name))[2]
              and mp.visibility = 'public'
          )
        )
      )
      or (
        (storage.foldername(name))[1] in (
          'monthsary',
          'chat',
          'goals',
          'capsules',
          'doodles'
        )
        and (storage.foldername(name))[2] = (select public.current_user_couple_id())::text
      )
      or (
        (storage.foldername(name))[1] = 'memories'
        and (
          (storage.foldername(name))[2] = (select public.current_user_couple_id())::text
          or exists (
            select 1
            from public.memory_posts mp
            where mp.photo_path = storage.objects.name
              and mp.visibility = 'public'
          )
        )
      )
    )
  );

alter policy "dearly_media_insert"
  on storage.objects
  with check (
    bucket_id = 'dearly-media'
    and (
      (
        (storage.foldername(name))[1] = 'avatars'
        and (storage.foldername(name))[2] = (select auth.uid())::text
      )
      or (
        (storage.foldername(name))[1] in (
          'monthsary',
          'memories',
          'chat',
          'goals',
          'capsules',
          'doodles'
        )
        and (storage.foldername(name))[2] = (select public.current_user_couple_id())::text
      )
    )
  );

alter policy "dearly_media_update"
  on storage.objects
  using (
    bucket_id = 'dearly-media'
    and (
      (
        (storage.foldername(name))[1] = 'avatars'
        and (storage.foldername(name))[2] = (select auth.uid())::text
      )
      or (
        (storage.foldername(name))[1] in (
          'monthsary',
          'memories',
          'chat',
          'goals',
          'capsules',
          'doodles'
        )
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
        (storage.foldername(name))[1] in (
          'monthsary',
          'memories',
          'chat',
          'goals',
          'capsules',
          'doodles'
        )
        and (storage.foldername(name))[2] = (select public.current_user_couple_id())::text
      )
    )
  );

alter policy "dearly_media_delete"
  on storage.objects
  using (
    bucket_id = 'dearly-media'
    and (
      (
        (storage.foldername(name))[1] = 'avatars'
        and (storage.foldername(name))[2] = (select auth.uid())::text
      )
      or (
        (storage.foldername(name))[1] in (
          'monthsary',
          'memories',
          'chat',
          'goals',
          'capsules',
          'doodles'
        )
        and (storage.foldername(name))[2] = (select public.current_user_couple_id())::text
      )
    )
  );

-- -----------------------------------------------------------------------------
-- 2. Expand `couple_notifications.type` Check (`'doodle'`, `'capsule'`)
-- -----------------------------------------------------------------------------

alter table public.couple_notifications
  drop constraint if exists couple_notifications_type_check;

alter table public.couple_notifications
  add constraint couple_notifications_type_check check (
    type in (
      'boop',
      'mood',
      'love_note',
      'match',
      'daily_answer',
      'chat',
      'comment',
      'pet_care',
      'doodle',
      'capsule',
      'unlink_request',
      'unlink_cancelled',
      'unlink_completed',
      'system'
    )
  );

-- Avoid duplicate `'chat'` + `'doodle'` alerts when `publish_couple_doodle`
-- mirrors a drawing into `couple_messages`.
create or replace function public.notify_partner_on_chat_message()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_partner_id uuid;
  v_sender_name text;
  v_body text;
begin
  if new.photo_path is not null and new.photo_path like 'doodles/%' then
    return new;
  end if;

  select case
    when c.partner_a_id = new.sender_id then c.partner_b_id
    else c.partner_a_id
  end
  into v_partner_id
  from public.couples c
  where c.id = new.couple_id;

  if v_partner_id is null or v_partner_id = new.sender_id then
    return new;
  end if;

  select coalesce(nullif(trim(nickname), ''), 'Your partner')
  into v_sender_name
  from public.profiles
  where id = new.sender_id;

  v_body := case
    when length(trim(coalesce(new.body, ''))) > 0 then left(trim(new.body), 220)
    when new.shared_post_id is not null then 'Shared a Community moment with you 🌸'
    when new.photo_path is not null then 'Sent you a photo 📸'
    else 'Sent you a message 💌'
  end;

  insert into public.couple_notifications (
    couple_id,
    recipient_id,
    sender_id,
    type,
    title,
    body,
    payload
  )
  values (
    new.couple_id,
    v_partner_id,
    new.sender_id,
    'chat',
    left(v_sender_name || ' sent a message 💌', 100),
    v_body,
    jsonb_build_object(
      'route', '/chat',
      'message_id', new.id,
      'sender_id', new.sender_id,
      'sender_name', v_sender_name
    )
  );

  return new;
exception when others then
  return new;
end;
$$;

-- -----------------------------------------------------------------------------
-- 3. Bucket List (`couple_bucket_items`)
-- -----------------------------------------------------------------------------

create table if not exists public.couple_bucket_items (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  title text not null
    check (char_length(trim(title)) between 1 and 120),
  category text not null default 'dates'
    check (category in ('travel', 'dates', 'movies', 'food', 'milestones')),
  notes text not null default ''
    check (char_length(notes) <= 300),
  is_completed boolean not null default false,
  completed_at timestamptz,
  proof_photo_path text
    check (proof_photo_path is null or char_length(proof_photo_path) <= 500),
  created_by uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now()
);

create index if not exists idx_couple_bucket_items_couple_created
  on public.couple_bucket_items (couple_id, is_completed, created_at desc);

create index if not exists idx_couple_bucket_items_created_by
  on public.couple_bucket_items (created_by);

alter table public.couple_bucket_items enable row level security;

revoke all on public.couple_bucket_items from anon, authenticated;
grant select, insert, update, delete on public.couple_bucket_items to authenticated;

drop policy if exists "couple_bucket_items_select_couple" on public.couple_bucket_items;
create policy "couple_bucket_items_select_couple"
  on public.couple_bucket_items
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

drop policy if exists "couple_bucket_items_insert_couple" on public.couple_bucket_items;
create policy "couple_bucket_items_insert_couple"
  on public.couple_bucket_items
  for insert
  to authenticated
  with check (
    couple_id = (select public.current_user_couple_id())
    and created_by = (select auth.uid())
  );

drop policy if exists "couple_bucket_items_update_couple" on public.couple_bucket_items;
create policy "couple_bucket_items_update_couple"
  on public.couple_bucket_items
  for update
  to authenticated
  using (couple_id = (select public.current_user_couple_id()))
  with check (couple_id = (select public.current_user_couple_id()));

drop policy if exists "couple_bucket_items_delete_couple" on public.couple_bucket_items;
create policy "couple_bucket_items_delete_couple"
  on public.couple_bucket_items
  for delete
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

-- -----------------------------------------------------------------------------
-- 4. Date Fund Savings Jars (`couple_savings_jars` & `couple_savings_logs`)
-- -----------------------------------------------------------------------------

create table if not exists public.couple_savings_jars (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  title text not null
    check (char_length(trim(title)) between 1 and 80),
  emoji text not null default '🫙'
    check (char_length(trim(emoji)) between 1 and 16),
  currency text not null default '₱'
    check (char_length(trim(currency)) between 1 and 8),
  target_amount numeric(12, 2) not null
    check (target_amount > 0),
  current_amount numeric(12, 2) not null default 0
    check (current_amount >= 0),
  target_date date,
  created_by uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now()
);

create index if not exists idx_couple_savings_jars_couple_created
  on public.couple_savings_jars (couple_id, created_at desc);

create index if not exists idx_couple_savings_jars_created_by
  on public.couple_savings_jars (created_by);

create table if not exists public.couple_savings_logs (
  id uuid primary key default gen_random_uuid(),
  jar_id uuid not null references public.couple_savings_jars(id) on delete cascade,
  couple_id uuid not null references public.couples(id) on delete cascade,
  contributor_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  amount numeric(12, 2) not null
    check (amount <> 0),
  note text not null default ''
    check (char_length(note) <= 120),
  created_at timestamptz not null default now()
);

create index if not exists idx_couple_savings_logs_jar_created
  on public.couple_savings_logs (jar_id, created_at desc);

create index if not exists idx_couple_savings_logs_couple_created
  on public.couple_savings_logs (couple_id, created_at desc);

create index if not exists idx_couple_savings_logs_contributor_id
  on public.couple_savings_logs (contributor_id);

alter table public.couple_savings_jars enable row level security;
alter table public.couple_savings_logs enable row level security;

revoke all on public.couple_savings_jars from anon, authenticated;
grant select, insert, update, delete on public.couple_savings_jars to authenticated;

revoke all on public.couple_savings_logs from anon, authenticated;
grant select on public.couple_savings_logs to authenticated;

drop policy if exists "couple_savings_jars_select_couple" on public.couple_savings_jars;
create policy "couple_savings_jars_select_couple"
  on public.couple_savings_jars
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

drop policy if exists "couple_savings_jars_insert_couple" on public.couple_savings_jars;
create policy "couple_savings_jars_insert_couple"
  on public.couple_savings_jars
  for insert
  to authenticated
  with check (
    couple_id = (select public.current_user_couple_id())
    and created_by = (select auth.uid())
  );

drop policy if exists "couple_savings_jars_update_couple" on public.couple_savings_jars;
create policy "couple_savings_jars_update_couple"
  on public.couple_savings_jars
  for update
  to authenticated
  using (couple_id = (select public.current_user_couple_id()))
  with check (couple_id = (select public.current_user_couple_id()));

drop policy if exists "couple_savings_jars_delete_couple" on public.couple_savings_jars;
create policy "couple_savings_jars_delete_couple"
  on public.couple_savings_jars
  for delete
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

drop policy if exists "couple_savings_logs_select_couple" on public.couple_savings_logs;
create policy "couple_savings_logs_select_couple"
  on public.couple_savings_logs
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

-- Atomic savings contribution / withdrawal RPC with milestone +1 Peach Treat
create or replace function public.log_savings_contribution(
  p_jar_id uuid,
  p_amount numeric,
  p_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_clean_amount numeric(12, 2);
  v_clean_note text;
  v_jar public.couple_savings_jars;
  v_old_amount numeric(12, 2);
  v_new_amount numeric(12, 2);
  v_old_tier integer;
  v_new_tier integer;
  v_milestone_hit boolean := false;
  v_treats_awarded integer := 0;
  v_treat_result jsonb;
  v_log public.couple_savings_logs;
  v_updated_jar public.couple_savings_jars;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  if p_amount is null or round(p_amount, 2) = 0 then
    raise exception 'INVALID_AMOUNT';
  end if;

  v_clean_amount := round(p_amount, 2);
  v_clean_note := left(trim(coalesce(p_note, '')), 120);

  select *
  into v_jar
  from public.couple_savings_jars
  where id = p_jar_id
    and couple_id = v_couple_id
  for update;

  if not found then
    raise exception 'JAR_NOT_FOUND';
  end if;

  v_old_amount := v_jar.current_amount;
  v_new_amount := greatest(0::numeric(12, 2), round(v_old_amount + v_clean_amount, 2));

  insert into public.couple_savings_logs (
    jar_id,
    couple_id,
    contributor_id,
    amount,
    note
  )
  values (
    v_jar.id,
    v_couple_id,
    v_uid,
    v_clean_amount,
    v_clean_note
  )
  returning * into v_log;

  update public.couple_savings_jars
  set current_amount = v_new_amount
  where id = v_jar.id
  returning * into v_updated_jar;

  -- Award +1 Peach Treat when crossing a 25% / 50% / 75% / 100% jar milestone
  if v_clean_amount > 0 and v_jar.target_amount > 0 then
    v_old_tier := least(4, floor((v_old_amount / v_jar.target_amount) * 4)::integer);
    v_new_tier := least(4, floor((v_new_amount / v_jar.target_amount) * 4)::integer);
    if v_new_tier > v_old_tier then
      v_milestone_hit := true;
      begin
        v_treat_result := public.award_couple_treats(1, 'savings_milestone');
        v_treats_awarded := coalesce((v_treat_result ->> 'awarded')::integer, 0);
      exception when others then
        v_treats_awarded := 0;
      end;
    end if;
  end if;

  return jsonb_build_object(
    'jar', to_jsonb(v_updated_jar),
    'log', to_jsonb(v_log),
    'milestone_hit', v_milestone_hit,
    'treats_awarded', v_treats_awarded
  );
end;
$$;

revoke all on function public.log_savings_contribution(uuid, numeric, text) from public, anon;
grant execute on function public.log_savings_contribution(uuid, numeric, text) to authenticated;

-- -----------------------------------------------------------------------------
-- 5. Open-When Time Capsules (`couple_time_capsules` & RPCs)
-- -----------------------------------------------------------------------------

create table if not exists public.couple_time_capsules (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  author_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  title text not null
    check (char_length(trim(title)) between 1 and 100),
  occasion_label text not null default 'Future Date'
    check (char_length(trim(occasion_label)) between 1 and 80),
  message_body text not null
    check (char_length(trim(message_body)) between 1 and 1500),
  photo_path text
    check (photo_path is null or char_length(photo_path) <= 500),
  unlock_at timestamptz not null,
  opened_at timestamptz,
  created_at timestamptz not null default now()
);

create index if not exists idx_couple_time_capsules_couple_unlock
  on public.couple_time_capsules (couple_id, unlock_at asc);

create index if not exists idx_couple_time_capsules_author_id
  on public.couple_time_capsules (author_id);

alter table public.couple_time_capsules enable row level security;

revoke all on public.couple_time_capsules from anon, authenticated;
grant select, insert, delete on public.couple_time_capsules to authenticated;

-- Direct table SELECT only exposes a user's own capsules or already-unlocked
-- capsules so sealed partner secrets never leak via PostgREST or Realtime.
drop policy if exists "couple_time_capsules_select_safe" on public.couple_time_capsules;
create policy "couple_time_capsules_select_safe"
  on public.couple_time_capsules
  for select
  to authenticated
  using (
    couple_id = (select public.current_user_couple_id())
    and (
      author_id = (select auth.uid())
      or now() >= unlock_at
    )
  );

drop policy if exists "couple_time_capsules_insert_author" on public.couple_time_capsules;
create policy "couple_time_capsules_insert_author"
  on public.couple_time_capsules
  for insert
  to authenticated
  with check (
    couple_id = (select public.current_user_couple_id())
    and author_id = (select auth.uid())
  );

drop policy if exists "couple_time_capsules_delete_author" on public.couple_time_capsules;
create policy "couple_time_capsules_delete_author"
  on public.couple_time_capsules
  for delete
  to authenticated
  using (
    couple_id = (select public.current_user_couple_id())
    and author_id = (select auth.uid())
  );

-- Notify partner gently when a new Time Capsule is sealed (never reveals body).
create or replace function public.notify_partner_on_time_capsule_sealed()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_partner_id uuid;
  v_author_name text;
begin
  select case
    when c.partner_a_id = new.author_id then c.partner_b_id
    else c.partner_a_id
  end
  into v_partner_id
  from public.couples c
  where c.id = new.couple_id;

  if v_partner_id is null or v_partner_id = new.author_id then
    return new;
  end if;

  select coalesce(nullif(trim(nickname), ''), 'Your partner')
  into v_author_name
  from public.profiles
  where id = new.author_id;

  insert into public.couple_notifications (
    couple_id,
    recipient_id,
    sender_id,
    type,
    title,
    body,
    payload
  )
  values (
    new.couple_id,
    v_partner_id,
    new.author_id,
    'capsule',
    left(v_author_name || ' sealed a Time Capsule for you 💌', 100),
    left('“' || trim(new.title) || '” · ' || trim(new.occasion_label), 240),
    jsonb_build_object(
      'route', '/goals',
      'tab', 'capsules',
      'capsule_id', new.id,
      'sender_id', new.author_id,
      'sender_name', v_author_name
    )
  );

  return new;
exception when others then
  return new;
end;
$$;

drop trigger if exists trg_couple_time_capsules_notify_sealed on public.couple_time_capsules;
create trigger trg_couple_time_capsules_notify_sealed
  after insert on public.couple_time_capsules
  for each row
  execute function public.notify_partner_on_time_capsule_sealed();

revoke all on function public.notify_partner_on_time_capsule_sealed() from public, anon, authenticated;

-- RPC 1: Read all couple time capsules with server-side masking for sealed items
create or replace function public.get_couple_time_capsules()
returns table (
  id uuid,
  couple_id uuid,
  author_id uuid,
  title text,
  occasion_label text,
  message_body text,
  photo_path text,
  unlock_at timestamptz,
  opened_at timestamptz,
  created_at timestamptz,
  is_unlocked boolean,
  has_photo boolean
)
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_now timestamptz := now();
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    return;
  end if;

  return query
  select
    c.id,
    c.couple_id,
    c.author_id,
    c.title,
    c.occasion_label,
    case
      when v_now >= c.unlock_at or c.author_id = v_uid then c.message_body
      else null
    end as message_body,
    case
      when v_now >= c.unlock_at or c.author_id = v_uid then c.photo_path
      else null
    end as photo_path,
    c.unlock_at,
    c.opened_at,
    c.created_at,
    (v_now >= c.unlock_at) as is_unlocked,
    (c.photo_path is not null) as has_photo
  from public.couple_time_capsules c
  where c.couple_id = v_couple_id
  order by c.unlock_at asc, c.created_at desc;
end;
$$;

revoke all on function public.get_couple_time_capsules() from public, anon;
grant execute on function public.get_couple_time_capsules() to authenticated;

-- RPC 2: Unseal an unlocked time capsule, record `opened_at`, and notify author
create or replace function public.open_time_capsule(
  p_capsule_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_now timestamptz := now();
  v_capsule public.couple_time_capsules;
  v_first_open boolean := false;
  v_opener_name text;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  select *
  into v_capsule
  from public.couple_time_capsules
  where id = p_capsule_id
    and couple_id = v_couple_id
  for update;

  if not found then
    raise exception 'CAPSULE_NOT_FOUND';
  end if;

  if v_now < v_capsule.unlock_at then
    raise exception 'CAPSULE_LOCKED';
  end if;

  if v_capsule.opened_at is null then
    v_first_open := true;
    update public.couple_time_capsules
    set opened_at = v_now
    where id = v_capsule.id
    returning * into v_capsule;

    if v_capsule.author_id <> v_uid then
      select coalesce(nullif(trim(nickname), ''), 'Your partner')
      into v_opener_name
      from public.profiles
      where id = v_uid;

      insert into public.couple_notifications (
        couple_id,
        recipient_id,
        sender_id,
        type,
        title,
        body,
        payload
      )
      values (
        v_couple_id,
        v_capsule.author_id,
        v_uid,
        'capsule',
        left(v_opener_name || ' opened your Time Capsule ✨', 100),
        left('“' || trim(v_capsule.title) || '” has been unsealed!', 240),
        jsonb_build_object(
          'route', '/goals',
          'tab', 'capsules',
          'capsule_id', v_capsule.id,
          'sender_id', v_uid,
          'sender_name', v_opener_name
        )
      );
    end if;
  end if;

  return jsonb_build_object(
    'id', v_capsule.id,
    'couple_id', v_capsule.couple_id,
    'author_id', v_capsule.author_id,
    'title', v_capsule.title,
    'occasion_label', v_capsule.occasion_label,
    'message_body', v_capsule.message_body,
    'photo_path', v_capsule.photo_path,
    'unlock_at', v_capsule.unlock_at,
    'opened_at', v_capsule.opened_at,
    'created_at', v_capsule.created_at,
    'is_unlocked', true,
    'has_photo', (v_capsule.photo_path is not null),
    'first_open', v_first_open
  );
end;
$$;

revoke all on function public.open_time_capsule(uuid) from public, anon;
grant execute on function public.open_time_capsule(uuid) to authenticated;

-- -----------------------------------------------------------------------------
-- 6. Shared Doodle Pad (`couple_doodles` & `publish_couple_doodle` RPC)
-- -----------------------------------------------------------------------------

create table if not exists public.couple_doodles (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  author_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  image_path text not null
    check (char_length(trim(image_path)) between 1 and 500),
  caption text not null default ''
    check (char_length(caption) <= 100),
  pinned_to_home boolean not null default false,
  created_at timestamptz not null default now()
);

create index if not exists idx_couple_doodles_couple_created
  on public.couple_doodles (couple_id, created_at desc);

create index if not exists idx_couple_doodles_pinned
  on public.couple_doodles (couple_id)
  where pinned_to_home = true;

create index if not exists idx_couple_doodles_author_id
  on public.couple_doodles (author_id);

alter table public.couple_doodles enable row level security;

revoke all on public.couple_doodles from anon, authenticated;
grant select, insert, update, delete on public.couple_doodles to authenticated;

drop policy if exists "couple_doodles_select_couple" on public.couple_doodles;
create policy "couple_doodles_select_couple"
  on public.couple_doodles
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

drop policy if exists "couple_doodles_insert_author" on public.couple_doodles;
create policy "couple_doodles_insert_author"
  on public.couple_doodles
  for insert
  to authenticated
  with check (
    couple_id = (select public.current_user_couple_id())
    and author_id = (select auth.uid())
  );

drop policy if exists "couple_doodles_update_couple" on public.couple_doodles;
create policy "couple_doodles_update_couple"
  on public.couple_doodles
  for update
  to authenticated
  using (couple_id = (select public.current_user_couple_id()))
  with check (couple_id = (select public.current_user_couple_id()));

drop policy if exists "couple_doodles_delete_author" on public.couple_doodles;
create policy "couple_doodles_delete_author"
  on public.couple_doodles
  for delete
  to authenticated
  using (
    couple_id = (select public.current_user_couple_id())
    and author_id = (select auth.uid())
  );

create or replace function public.publish_couple_doodle(
  p_image_path text,
  p_caption text default '',
  p_pin_to_home boolean default false,
  p_send_to_chat boolean default false
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_clean_path text;
  v_clean_caption text;
  v_pin boolean := coalesce(p_pin_to_home, false);
  v_send_chat boolean := coalesce(p_send_to_chat, false);
  v_doodle public.couple_doodles;
  v_message_id uuid;
  v_partner_id uuid;
  v_author_name text;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  v_clean_path := trim(coalesce(p_image_path, ''));
  if char_length(v_clean_path) < 1 or char_length(v_clean_path) > 500 then
    raise exception 'INVALID_IMAGE_PATH';
  end if;

  if left(v_clean_path, char_length('doodles/' || v_couple_id::text || '/'))
     <> ('doodles/' || v_couple_id::text || '/') then
    raise exception 'INVALID_DOODLE_PATH';
  end if;

  v_clean_caption := left(trim(coalesce(p_caption, '')), 100);

  if v_pin then
    update public.couple_doodles
    set pinned_to_home = false
    where couple_id = v_couple_id
      and pinned_to_home = true;
  end if;

  insert into public.couple_doodles (
    couple_id,
    author_id,
    image_path,
    caption,
    pinned_to_home
  )
  values (
    v_couple_id,
    v_uid,
    v_clean_path,
    v_clean_caption,
    v_pin
  )
  returning * into v_doodle;

  if v_send_chat then
    insert into public.couple_messages (
      couple_id,
      sender_id,
      body,
      photo_path
    )
    values (
      v_couple_id,
      v_uid,
      coalesce(nullif(v_clean_caption, ''), 'Drew a doodle for you 🎨'),
      v_clean_path
    )
    returning id into v_message_id;
  end if;

  select case
    when c.partner_a_id = v_uid then c.partner_b_id
    else c.partner_a_id
  end
  into v_partner_id
  from public.couples c
  where c.id = v_couple_id;

  if v_partner_id is not null and v_partner_id <> v_uid then
    select coalesce(nullif(trim(nickname), ''), 'Your partner')
    into v_author_name
    from public.profiles
    where id = v_uid;

    insert into public.couple_notifications (
      couple_id,
      recipient_id,
      sender_id,
      type,
      title,
      body,
      payload
    )
    values (
      v_couple_id,
      v_partner_id,
      v_uid,
      'doodle',
      left(v_author_name || ' drew a doodle for you 🎨', 100),
      left(
        coalesce(
          nullif(v_clean_caption, ''),
          case
            when v_pin and v_send_chat then 'Pinned to Home & sent in Chat!'
            when v_pin then 'Pinned a sweet drawing to Home!'
            else 'Sent a hand-drawn doodle in Chat!'
          end
        ),
        240
      ),
      jsonb_build_object(
        'route', case when v_send_chat then '/chat' else '/home' end,
        'doodle_id', v_doodle.id,
        'pinned_to_home', v_pin,
        'sent_to_chat', v_send_chat,
        'sender_id', v_uid,
        'sender_name', v_author_name
      )
    );
  end if;

  return jsonb_build_object(
    'doodle', to_jsonb(v_doodle),
    'message_id', v_message_id
  );
end;
$$;

revoke all on function public.publish_couple_doodle(text, text, boolean, boolean) from public, anon;
grant execute on function public.publish_couple_doodle(text, text, boolean, boolean) to authenticated;

-- -----------------------------------------------------------------------------
-- 7. Realtime Publication & REPLICA IDENTITY FULL
-- -----------------------------------------------------------------------------

alter table public.couple_bucket_items replica identity full;
alter table public.couple_savings_jars replica identity full;
alter table public.couple_savings_logs replica identity full;
alter table public.couple_time_capsules replica identity full;
alter table public.couple_doodles replica identity full;

do $$
declare
  v_table text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    foreach v_table in array array[
      'couple_bucket_items',
      'couple_savings_jars',
      'couple_savings_logs',
      'couple_time_capsules',
      'couple_doodles'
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
