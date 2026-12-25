-- =============================================================================
-- Peachytwo Dearly — Phase 9 (v0.10.0 Part 1):
--   1. Status Countdowns, "Right Now" Music/Watch/Reading & Debounced Mood Alerts
--   2. Pet 2.0: Cozy Room & Decor Shop, 2-Hour Adventures, Care Streak & Diary
--   3. Couple Notification 'pet_care' Type & Performance Indexes
-- Migration: 010_phase9_pet2_status_and_perf.sql
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Status Countdowns & "Right Now" Vibe (`couple_statuses`)
-- -----------------------------------------------------------------------------

alter table public.couple_statuses
  add column if not exists status_expires_at timestamptz,
  add column if not exists now_playing_type text,
  add column if not exists now_playing_title text,
  add column if not exists now_playing_url text;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'couple_statuses_now_playing_type_check'
      and conrelid = 'public.couple_statuses'::regclass
  ) then
    alter table public.couple_statuses
      add constraint couple_statuses_now_playing_type_check
      check (
        now_playing_type is null
        or now_playing_type in ('music', 'watching', 'reading')
      );
  end if;

  if not exists (
    select 1
    from pg_constraint
    where conname = 'couple_statuses_now_playing_title_check'
      and conrelid = 'public.couple_statuses'::regclass
  ) then
    alter table public.couple_statuses
      add constraint couple_statuses_now_playing_title_check
      check (
        now_playing_title is null
        or char_length(now_playing_title) <= 80
      );
  end if;

  if not exists (
    select 1
    from pg_constraint
    where conname = 'couple_statuses_now_playing_url_check'
      and conrelid = 'public.couple_statuses'::regclass
  ) then
    alter table public.couple_statuses
      add constraint couple_statuses_now_playing_url_check
      check (
        now_playing_url is null
        or char_length(now_playing_url) <= 300
      );
  end if;
end;
$$;

-- Support fast anti-spam debounce lookups by (sender_id, type, created_at desc)
create index if not exists idx_couple_notifications_sender_type_created
  on public.couple_notifications (sender_id, type, created_at desc)
  where sender_id is not null;

-- Trigger: Notify partner on meaningful mood/status updates with a 10-minute
-- anti-spam debounce per sender. Partner reactions alone do not trigger alerts.
create or replace function public.notify_partner_on_status_update()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_partner_id uuid;
  v_sender_name text;
  v_now timestamptz := now();
  v_last_mood_at timestamptz;
  v_body text;
begin
  if tg_op = 'UPDATE' then
    if new.mood_emoji is not distinct from old.mood_emoji
       and new.mood_label is not distinct from old.mood_label
       and new.status_note is not distinct from old.status_note
       and new.status_expires_at is not distinct from old.status_expires_at
       and new.now_playing_type is not distinct from old.now_playing_type
       and new.now_playing_title is not distinct from old.now_playing_title
       and new.now_playing_url is not distinct from old.now_playing_url then
      return new;
    end if;
  end if;

  select case
    when c.partner_a_id = new.user_id then c.partner_b_id
    else c.partner_a_id
  end
  into v_partner_id
  from public.couples c
  where c.id = new.couple_id;

  if v_partner_id is null or v_partner_id = new.user_id then
    return new;
  end if;

  -- 10-minute anti-spam debounce per sender for 'mood' notifications
  select created_at
  into v_last_mood_at
  from public.couple_notifications
  where sender_id = new.user_id
    and type = 'mood'
  order by created_at desc
  limit 1;

  if v_last_mood_at is not null
     and v_last_mood_at > (v_now - interval '10 minutes') then
    return new;
  end if;

  select coalesce(nullif(trim(nickname), ''), 'Your partner')
  into v_sender_name
  from public.profiles
  where id = new.user_id;

  v_body := new.mood_label || ' ' || new.mood_emoji;
  if nullif(trim(coalesce(new.status_note, '')), '') is not null then
    v_body := v_body || ' — “' || trim(new.status_note) || '”';
  elsif nullif(trim(coalesce(new.now_playing_title, '')), '') is not null then
    v_body := v_body || ' · ' || trim(new.now_playing_title);
  end if;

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
    new.user_id,
    'mood',
    left(v_sender_name || ' updated their mood ' || new.mood_emoji, 100),
    left(v_body, 240),
    jsonb_build_object(
      'route', '/home',
      'open_partner_note', true,
      'sender_id', new.user_id,
      'sender_name', v_sender_name
    )
  );

  return new;
exception when others then
  -- Never block status updates if notification insertion fails.
  return new;
end;
$$;

drop trigger if exists trg_couple_statuses_notify_partner on public.couple_statuses;
create trigger trg_couple_statuses_notify_partner
  after insert or update on public.couple_statuses
  for each row
  execute function public.notify_partner_on_status_update();

revoke all on function public.notify_partner_on_status_update() from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- 2. Expand `couple_notifications.type` Check to Include `'pet_care'`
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
      'unlink_request',
      'unlink_cancelled',
      'unlink_completed',
      'system'
    )
  );

-- -----------------------------------------------------------------------------
-- 3. Pet 2.0 Schema (`couple_pets` extensions & `couple_pet_diary`)
-- -----------------------------------------------------------------------------

alter table public.couple_pets
  add column if not exists room_backdrop text not null default 'sunny_window',
  add column if not exists owned_backdrops text[] not null default array['sunny_window']::text[],
  add column if not exists room_props text[] not null default '{}'::text[],
  add column if not exists owned_props text[] not null default '{}'::text[],
  add column if not exists care_streak integer not null default 0,
  add column if not exists last_streak_date date,
  add column if not exists adventure_destination text,
  add column if not exists adventure_started_at timestamptz,
  add column if not exists adventure_ends_at timestamptz,
  add column if not exists collected_stickers text[] not null default '{}'::text[];

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'couple_pets_room_backdrop_check'
      and conrelid = 'public.couple_pets'::regclass
  ) then
    alter table public.couple_pets
      add constraint couple_pets_room_backdrop_check
      check (
        room_backdrop in (
          'sunny_window',
          'sakura_cafe',
          'peach_meadow',
          'cozy_library',
          'starry_loft'
        )
      );
  end if;

  if not exists (
    select 1
    from pg_constraint
    where conname = 'couple_pets_care_streak_check'
      and conrelid = 'public.couple_pets'::regclass
  ) then
    alter table public.couple_pets
      add constraint couple_pets_care_streak_check
      check (care_streak >= 0);
  end if;

  if not exists (
    select 1
    from pg_constraint
    where conname = 'couple_pets_adventure_destination_check'
      and conrelid = 'public.couple_pets'::regclass
  ) then
    alter table public.couple_pets
      add constraint couple_pets_adventure_destination_check
      check (
        adventure_destination is null
        or adventure_destination in (
          'boba_alley',
          'starlight_hill',
          'strawberry_orchard',
          'cozy_bookshop',
          'moonlit_beach'
        )
      );
  end if;
end;
$$;

create table if not exists public.couple_pet_diary (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  actor_id uuid references public.profiles(id) on delete set null,
  event_type text not null
    check (
      event_type in (
        'feed',
        'cuddle',
        'play',
        'tuck_in',
        'adventure_start',
        'adventure_claim',
        'decor_buy',
        'evolve'
      )
    ),
  summary text not null
    check (char_length(trim(summary)) between 1 and 180),
  created_at timestamptz not null default now()
);

create index if not exists idx_couple_pet_diary_couple_created
  on public.couple_pet_diary (couple_id, created_at desc);

create index if not exists idx_couple_pet_diary_actor_id
  on public.couple_pet_diary (actor_id)
  where actor_id is not null;

alter table public.couple_pet_diary enable row level security;

revoke all on public.couple_pet_diary from anon, authenticated;
grant select on public.couple_pet_diary to authenticated;

drop policy if exists "couple_pet_diary_select_couple" on public.couple_pet_diary;
create policy "couple_pet_diary_select_couple"
  on public.couple_pet_diary
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

-- -----------------------------------------------------------------------------
-- 4. Pet 2.0 RPCs (SECURITY DEFINER, search_path = public)
-- -----------------------------------------------------------------------------

-- Update `care_for_couple_pet(p_action text)` to track care_streak, log diary
-- entries, and notify the paired partner with a `'pet_care'` alert.
create or replace function public.care_for_couple_pet(
  p_action text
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
  v_today date := (now() at time zone 'utc')::date;
  v_pet public.couple_pets;
  v_cooldown interval;
  v_last_at timestamptz;
  v_retry_seconds integer;
  v_hours_elapsed double precision;
  v_decay integer;
  v_hunger integer;
  v_happiness integer;
  v_energy integer;
  v_xp_gain integer := 0;
  v_new_xp integer;
  v_new_stage text;
  v_new_treats integer;
  v_new_streak integer;
  v_updated public.couple_pets;
  v_actor_name text;
  v_partner_id uuid;
  v_summary text;
  v_notif_title text;
  v_notif_body text;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  if p_action not in ('feed', 'cuddle', 'play', 'tuck_in') then
    raise exception 'INVALID_PET_ACTION';
  end if;

  select *
  into v_pet
  from public.couple_pets
  where couple_id = v_couple_id
  for update;

  if not found then
    raise exception 'PET_NOT_ADOPTED';
  end if;

  v_cooldown := case p_action
    when 'feed' then interval '2 hours'
    when 'cuddle' then interval '30 minutes'
    when 'play' then interval '1 hour'
    when 'tuck_in' then interval '4 hours'
  end;

  v_last_at := case p_action
    when 'feed' then v_pet.last_fed_at
    when 'cuddle' then v_pet.last_cuddled_at
    when 'play' then v_pet.last_played_at
    when 'tuck_in' then v_pet.last_tucked_at
  end;

  if v_last_at is not null and v_last_at > (v_now - v_cooldown) then
    v_retry_seconds := greatest(
      1,
      ceil(extract(epoch from ((v_last_at + v_cooldown) - v_now)))::integer
    );
    return jsonb_build_object(
      'ok', false,
      'reason', 'cooldown',
      'retry_after_seconds', v_retry_seconds,
      'pet', to_jsonb(v_pet)
    );
  end if;

  if p_action = 'feed' and v_pet.treats < 1 then
    return jsonb_build_object(
      'ok', false,
      'reason', 'no_treats',
      'retry_after_seconds', 0,
      'pet', to_jsonb(v_pet)
    );
  end if;

  v_hours_elapsed := greatest(0, extract(epoch from (v_now - v_pet.updated_at)) / 3600.0);
  v_decay := floor(v_hours_elapsed * 2.0)::integer;
  v_hunger := greatest(20, v_pet.hunger - v_decay);
  v_happiness := greatest(20, v_pet.happiness - floor(v_hours_elapsed * 1.5)::integer);
  v_energy := greatest(20, v_pet.energy - floor(v_hours_elapsed * 1.5)::integer);
  v_new_treats := v_pet.treats;

  if p_action = 'feed' then
    v_new_treats := v_pet.treats - 1;
    v_hunger := least(100, v_hunger + 28);
    v_happiness := least(100, v_happiness + 6);
    v_xp_gain := 12;
  elsif p_action = 'cuddle' then
    v_happiness := least(100, v_happiness + 22);
    v_xp_gain := 8;
  elsif p_action = 'play' then
    v_happiness := least(100, v_happiness + 24);
    v_energy := greatest(20, v_energy - 8);
    v_xp_gain := 10;
  elsif p_action = 'tuck_in' then
    v_energy := least(100, v_energy + 32);
    v_happiness := least(100, v_happiness + 8);
    v_xp_gain := 10;
  end if;

  v_new_xp := v_pet.xp + v_xp_gain;
  v_new_stage := case
    when v_new_xp >= 120 then 'companion'
    when v_new_xp >= 30 then 'baby'
    else 'egg'
  end;

  if v_pet.last_streak_date is null then
    v_new_streak := 1;
  elsif v_pet.last_streak_date = v_today then
    v_new_streak := greatest(1, v_pet.care_streak);
  elsif v_pet.last_streak_date = (v_today - 1) then
    v_new_streak := v_pet.care_streak + 1;
  else
    v_new_streak := 1;
  end if;

  update public.couple_pets
  set
    xp = v_new_xp,
    stage = v_new_stage,
    treats = v_new_treats,
    hunger = v_hunger::smallint,
    happiness = v_happiness::smallint,
    energy = v_energy::smallint,
    care_streak = v_new_streak,
    last_streak_date = v_today,
    last_fed_at = case when p_action = 'feed' then v_now else last_fed_at end,
    last_cuddled_at = case when p_action = 'cuddle' then v_now else last_cuddled_at end,
    last_played_at = case when p_action = 'play' then v_now else last_played_at end,
    last_tucked_at = case when p_action = 'tuck_in' then v_now else last_tucked_at end,
    last_cared_by = v_uid,
    last_action = p_action,
    updated_at = v_now
  where couple_id = v_couple_id
  returning * into v_updated;

  select coalesce(nullif(trim(nickname), ''), 'Your partner')
  into v_actor_name
  from public.profiles
  where id = v_uid;

  v_summary := case p_action
    when 'feed' then v_actor_name || ' fed ' || v_updated.name || ' a sweet Peach Treat 🍑'
    when 'cuddle' then v_actor_name || ' gave ' || v_updated.name || ' warm cuddles 🤗'
    when 'play' then v_actor_name || ' played a cozy game with ' || v_updated.name || ' 🧶'
    when 'tuck_in' then v_actor_name || ' tucked ' || v_updated.name || ' in for a nap 🌙'
  end;

  insert into public.couple_pet_diary (
    couple_id,
    actor_id,
    event_type,
    summary
  )
  values (
    v_couple_id,
    v_uid,
    p_action,
    left(v_summary, 180)
  );

  if v_new_stage <> v_pet.stage then
    insert into public.couple_pet_diary (
      couple_id,
      actor_id,
      event_type,
      summary
    )
    values (
      v_couple_id,
      v_uid,
      'evolve',
      left(
        '✨ ' || v_updated.name || ' evolved into a ' ||
        case v_new_stage
          when 'companion' then 'Companion'
          when 'baby' then 'Baby Pal'
          else 'Cozy Egg'
        end || '!',
        180
      )
    );
  end if;

  -- Notify the paired partner about pet care
  select case
    when c.partner_a_id = v_uid then c.partner_b_id
    else c.partner_a_id
  end
  into v_partner_id
  from public.couples c
  where c.id = v_couple_id;

  if v_partner_id is not null and v_partner_id <> v_uid then
    v_notif_title := left(
      v_actor_name || ' cared for ' || v_updated.name || ' 🐾',
      100
    );
    v_notif_body := left(v_summary, 240);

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
      'pet_care',
      v_notif_title,
      v_notif_body,
      jsonb_build_object(
        'route', '/pet',
        'action', p_action,
        'pet_name', v_updated.name,
        'sender_id', v_uid,
        'sender_name', v_actor_name
      )
    );
  end if;

  return jsonb_build_object(
    'ok', true,
    'retry_after_seconds', 0,
    'xp_gained', v_xp_gain,
    'evolved', (v_new_stage <> v_pet.stage),
    'pet', to_jsonb(v_updated)
  );
end;
$$;

revoke all on function public.care_for_couple_pet(text) from public, anon;
grant execute on function public.care_for_couple_pet(text) to authenticated;

-- RPC 1: Purchase or equip/toggle a room backdrop or cozy prop.
create or replace function public.purchase_or_equip_pet_decor(
  p_kind text,
  p_item_id text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_pet public.couple_pets;
  v_price integer;
  v_item_label text;
  v_owned boolean := false;
  v_purchased boolean := false;
  v_equipped boolean := false;
  v_new_treats integer;
  v_new_owned_backdrops text[];
  v_new_owned_props text[];
  v_new_room_props text[];
  v_new_backdrop text;
  v_actor_name text;
  v_updated public.couple_pets;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  if p_kind not in ('backdrop', 'prop') then
    raise exception 'INVALID_DECOR_KIND';
  end if;

  if p_kind = 'backdrop' then
    case p_item_id
      when 'sunny_window' then v_price := 0; v_item_label := 'Sunny Window';
      when 'sakura_cafe' then v_price := 4; v_item_label := 'Sakura Cafe';
      when 'peach_meadow' then v_price := 5; v_item_label := 'Peach Meadow';
      when 'cozy_library' then v_price := 6; v_item_label := 'Cozy Library';
      when 'starry_loft' then v_price := 8; v_item_label := 'Starry Loft';
      else raise exception 'INVALID_DECOR_ITEM';
    end case;
  else
    case p_item_id
      when 'fairy_lights' then v_price := 4; v_item_label := 'Fairy Lights';
      when 'potted_monstera' then v_price := 4; v_item_label := 'Potted Plant';
      when 'plush_cushion' then v_price := 5; v_item_label := 'Plush Cushion';
      when 'tea_set' then v_price := 6; v_item_label := 'Matcha Tea Set';
      when 'vinyl_player' then v_price := 7; v_item_label := 'Vinyl Player';
      when 'moon_lamp' then v_price := 8; v_item_label := 'Moon Lamp';
      else raise exception 'INVALID_DECOR_ITEM';
    end case;
  end if;

  select *
  into v_pet
  from public.couple_pets
  where couple_id = v_couple_id
  for update;

  if not found then
    raise exception 'PET_NOT_ADOPTED';
  end if;

  v_new_treats := v_pet.treats;
  v_new_owned_backdrops := coalesce(v_pet.owned_backdrops, array['sunny_window']::text[]);
  v_new_owned_props := coalesce(v_pet.owned_props, '{}'::text[]);
  v_new_room_props := coalesce(v_pet.room_props, '{}'::text[]);
  v_new_backdrop := v_pet.room_backdrop;

  if p_kind = 'backdrop' then
    v_owned := p_item_id = any(v_new_owned_backdrops) or p_item_id = 'sunny_window';
    if not v_owned then
      if v_pet.treats < v_price then
        return jsonb_build_object(
          'ok', false,
          'reason', 'insufficient_treats',
          'price', v_price,
          'pet', to_jsonb(v_pet)
        );
      end if;
      v_new_treats := v_pet.treats - v_price;
      v_new_owned_backdrops := array_append(v_new_owned_backdrops, p_item_id);
      v_purchased := true;
    end if;
    v_new_backdrop := p_item_id;
    v_equipped := true;
  else
    v_owned := p_item_id = any(v_new_owned_props);
    if not v_owned then
      if v_pet.treats < v_price then
        return jsonb_build_object(
          'ok', false,
          'reason', 'insufficient_treats',
          'price', v_price,
          'pet', to_jsonb(v_pet)
        );
      end if;
      v_new_treats := v_pet.treats - v_price;
      v_new_owned_props := array_append(v_new_owned_props, p_item_id);
      v_new_room_props := array_append(v_new_room_props, p_item_id);
      v_purchased := true;
      v_equipped := true;
    else
      if p_item_id = any(v_new_room_props) then
        v_new_room_props := array_remove(v_new_room_props, p_item_id);
        v_equipped := false;
      else
        v_new_room_props := array_append(v_new_room_props, p_item_id);
        v_equipped := true;
      end if;
    end if;
  end if;

  update public.couple_pets
  set
    treats = v_new_treats,
    room_backdrop = v_new_backdrop,
    owned_backdrops = v_new_owned_backdrops,
    room_props = v_new_room_props,
    owned_props = v_new_owned_props,
    updated_at = now()
  where couple_id = v_couple_id
  returning * into v_updated;

  if v_purchased then
    select coalesce(nullif(trim(nickname), ''), 'Your partner')
    into v_actor_name
    from public.profiles
    where id = v_uid;

    insert into public.couple_pet_diary (
      couple_id,
      actor_id,
      event_type,
      summary
    )
    values (
      v_couple_id,
      v_uid,
      'decor_buy',
      left(
        v_actor_name || ' unlocked ' || v_item_label || ' for ' || v_updated.name || '''s room ✨',
        180
      )
    );
  end if;

  return jsonb_build_object(
    'ok', true,
    'purchased', v_purchased,
    'equipped', v_equipped,
    'price', v_price,
    'pet', to_jsonb(v_updated)
  );
end;
$$;

revoke all on function public.purchase_or_equip_pet_decor(text, text) from public, anon;
grant execute on function public.purchase_or_equip_pet_decor(text, text) to authenticated;

-- RPC 2: Start a 2-hour timed pet adventure.
create or replace function public.start_pet_adventure(
  p_destination text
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
  v_pet public.couple_pets;
  v_dest_label text;
  v_actor_name text;
  v_partner_id uuid;
  v_updated public.couple_pets;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  case p_destination
    when 'boba_alley' then v_dest_label := 'Boba Alley 🧋';
    when 'starlight_hill' then v_dest_label := 'Starlight Hill 🌠';
    when 'strawberry_orchard' then v_dest_label := 'Strawberry Orchard 🍓';
    when 'cozy_bookshop' then v_dest_label := 'Cozy Bookshop 📚';
    when 'moonlit_beach' then v_dest_label := 'Moonlit Beach 🐚';
    else raise exception 'INVALID_ADVENTURE_DESTINATION';
  end case;

  select *
  into v_pet
  from public.couple_pets
  where couple_id = v_couple_id
  for update;

  if not found then
    raise exception 'PET_NOT_ADOPTED';
  end if;

  if v_pet.adventure_destination is not null then
    return jsonb_build_object(
      'ok', false,
      'reason', 'already_active',
      'pet', to_jsonb(v_pet)
    );
  end if;

  update public.couple_pets
  set
    adventure_destination = p_destination,
    adventure_started_at = v_now,
    adventure_ends_at = v_now + interval '2 hours',
    updated_at = v_now
  where couple_id = v_couple_id
  returning * into v_updated;

  select coalesce(nullif(trim(nickname), ''), 'Your partner')
  into v_actor_name
  from public.profiles
  where id = v_uid;

  insert into public.couple_pet_diary (
    couple_id,
    actor_id,
    event_type,
    summary
  )
  values (
    v_couple_id,
    v_uid,
    'adventure_start',
    left(
      v_actor_name || ' sent ' || v_updated.name || ' to explore ' || v_dest_label,
      180
    )
  );

  select case
    when c.partner_a_id = v_uid then c.partner_b_id
    else c.partner_a_id
  end
  into v_partner_id
  from public.couples c
  where c.id = v_couple_id;

  if v_partner_id is not null and v_partner_id <> v_uid then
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
      'pet_care',
      left(v_updated.name || ' headed out on an adventure! 🎒', 100),
      left(v_actor_name || ' sent ' || v_updated.name || ' to ' || v_dest_label || ' for 2 hours.', 240),
      jsonb_build_object(
        'route', '/pet',
        'action', 'adventure_start',
        'destination', p_destination,
        'pet_name', v_updated.name,
        'sender_id', v_uid,
        'sender_name', v_actor_name
      )
    );
  end if;

  return jsonb_build_object(
    'ok', true,
    'pet', to_jsonb(v_updated)
  );
end;
$$;

revoke all on function public.start_pet_adventure(text) from public, anon;
grant execute on function public.start_pet_adventure(text) to authenticated;

-- RPC 3: Claim a finished 2-hour adventure (+2 Peach Treats + collectible sticker).
create or replace function public.claim_pet_adventure()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_now timestamptz := now();
  v_today date := (now() at time zone 'utc')::date;
  v_pet public.couple_pets;
  v_remaining integer;
  v_dest text;
  v_primary_sticker text;
  v_rare_sticker text;
  v_sticker_id text;
  v_is_new_sticker boolean := false;
  v_new_stickers text[];
  v_postcard_note text;
  v_new_xp integer;
  v_new_stage text;
  v_new_streak integer;
  v_updated public.couple_pets;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  select *
  into v_pet
  from public.couple_pets
  where couple_id = v_couple_id
  for update;

  if not found then
    raise exception 'PET_NOT_ADOPTED';
  end if;

  if v_pet.adventure_destination is null or v_pet.adventure_ends_at is null then
    return jsonb_build_object(
      'ok', false,
      'reason', 'no_adventure',
      'pet', to_jsonb(v_pet)
    );
  end if;

  if v_now < v_pet.adventure_ends_at then
    v_remaining := greatest(
      1,
      ceil(extract(epoch from (v_pet.adventure_ends_at - v_now)))::integer
    );
    return jsonb_build_object(
      'ok', false,
      'reason', 'in_progress',
      'remaining_seconds', v_remaining,
      'pet', to_jsonb(v_pet)
    );
  end if;

  v_dest := v_pet.adventure_destination;

  case v_dest
    when 'boba_alley' then
      v_primary_sticker := 'sticker_boba_cup';
      v_rare_sticker := 'sticker_tapioca_cat';
      v_postcard_note := v_pet.name || ' sipped brown-sugar boba at Boba Alley and brought back 2 Peach Treats! 🧋';
    when 'starlight_hill' then
      v_primary_sticker := 'sticker_star_jar';
      v_rare_sticker := 'sticker_shooting_star';
      v_postcard_note := v_pet.name || ' wished on constellations at Starlight Hill and found 2 Peach Treats! 🌠';
    when 'strawberry_orchard' then
      v_primary_sticker := 'sticker_berry_basket';
      v_rare_sticker := 'sticker_jam_toast';
      v_postcard_note := v_pet.name || ' picked sun-ripened berries at Strawberry Orchard with 2 Peach Treats! 🍓';
    when 'cozy_bookshop' then
      v_primary_sticker := 'sticker_tiny_novel';
      v_rare_sticker := 'sticker_wax_seal';
      v_postcard_note := v_pet.name || ' curled up by the shelves at Cozy Bookshop and discovered 2 Peach Treats! 📚';
    else
      v_primary_sticker := 'sticker_seashell';
      v_rare_sticker := 'sticker_message_bottle';
      v_postcard_note := v_pet.name || ' chased sparkling waves at Moonlit Beach and collected 2 Peach Treats! 🐚';
  end case;

  v_new_stickers := coalesce(v_pet.collected_stickers, '{}'::text[]);
  if not (v_primary_sticker = any(v_new_stickers)) then
    v_sticker_id := v_primary_sticker;
    v_new_stickers := array_append(v_new_stickers, v_sticker_id);
    v_is_new_sticker := true;
  elsif not (v_rare_sticker = any(v_new_stickers)) then
    v_sticker_id := v_rare_sticker;
    v_new_stickers := array_append(v_new_stickers, v_sticker_id);
    v_is_new_sticker := true;
  else
    v_sticker_id := v_primary_sticker;
    v_is_new_sticker := false;
  end if;

  v_new_xp := v_pet.xp + 15;
  v_new_stage := case
    when v_new_xp >= 120 then 'companion'
    when v_new_xp >= 30 then 'baby'
    else 'egg'
  end;

  if v_pet.last_streak_date is null then
    v_new_streak := 1;
  elsif v_pet.last_streak_date = v_today then
    v_new_streak := greatest(1, v_pet.care_streak);
  elsif v_pet.last_streak_date = (v_today - 1) then
    v_new_streak := v_pet.care_streak + 1;
  else
    v_new_streak := 1;
  end if;

  update public.couple_pets
  set
    treats = treats + 2,
    xp = v_new_xp,
    stage = v_new_stage,
    care_streak = v_new_streak,
    last_streak_date = v_today,
    adventure_destination = null,
    adventure_started_at = null,
    adventure_ends_at = null,
    collected_stickers = v_new_stickers,
    updated_at = v_now
  where couple_id = v_couple_id
  returning * into v_updated;

  insert into public.couple_pet_diary (
    couple_id,
    actor_id,
    event_type,
    summary
  )
  values (
    v_couple_id,
    v_uid,
    'adventure_claim',
    left(v_postcard_note, 180)
  );

  if v_new_stage <> v_pet.stage then
    insert into public.couple_pet_diary (
      couple_id,
      actor_id,
      event_type,
      summary
    )
    values (
      v_couple_id,
      v_uid,
      'evolve',
      left(
        '✨ ' || v_updated.name || ' evolved into a ' ||
        case v_new_stage
          when 'companion' then 'Companion'
          when 'baby' then 'Baby Pal'
          else 'Cozy Egg'
        end || '!',
        180
      )
    );
  end if;

  return jsonb_build_object(
    'ok', true,
    'treats_awarded', 2,
    'xp_gained', 15,
    'destination', v_dest,
    'sticker_id', v_sticker_id,
    'is_new_sticker', v_is_new_sticker,
    'postcard_note', v_postcard_note,
    'evolved', (v_new_stage <> v_pet.stage),
    'pet', to_jsonb(v_updated)
  );
end;
$$;

revoke all on function public.claim_pet_adventure() from public, anon;
grant execute on function public.claim_pet_adventure() to authenticated;

-- -----------------------------------------------------------------------------
-- 5. Realtime Publication & REPLICA IDENTITY FULL
-- -----------------------------------------------------------------------------

alter table public.couple_pet_diary replica identity full;
alter table public.couple_pets replica identity full;

do $$
declare
  v_table text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    foreach v_table in array array[
      'couple_pet_diary',
      'couple_pets'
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
