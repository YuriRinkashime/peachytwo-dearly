-- =============================================================================
-- Peachytwo Dearly — Phase 10 (Part 1):
--   1. Developer-Only Feedback (`developer_admins`, `is_app_developer`, `app_feedback`)
--   2. Doodle Reactions (`couple_doodles.partner_reaction` & `react_to_couple_doodle`)
--   3. Auto-Read Notification Helper (`mark_notifications_read_by_type`)
--   4. Privacy-Safe Profile Preview RPC (`get_profile_preview`)
--   5. Pet 3.0 Backend (Mini-Game, Daily Wishes, Badges & 4 New Outfits)
-- Migration: 013_phase10_feedback_reactions_pet3.sql
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Developer-Only Feedback (`developer_admins` & `app_feedback`)
-- -----------------------------------------------------------------------------

create table if not exists public.developer_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

alter table public.developer_admins enable row level security;

-- No public write policies: only service-role / migrations manage admin membership.
revoke all on public.developer_admins from anon, authenticated;
grant select on public.developer_admins to authenticated;

drop policy if exists "developer_admins_select_self" on public.developer_admins;
create policy "developer_admins_select_self"
  on public.developer_admins
  for select
  to authenticated
  using (user_id = (select auth.uid()));

-- Seed ONLY the repo owner's verified user_id (nickname 'Yuri') safely.
insert into public.developer_admins (user_id)
select p.id
from public.profiles p
where p.id = '738ce63c-ef65-42ac-966f-7c4407408e84'::uuid
on conflict (user_id) do nothing;

create or replace function public.is_app_developer()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select auth.uid() is not null
    and exists (
      select 1
      from public.developer_admins da
      where da.user_id = auth.uid()
    );
$$;

revoke all on function public.is_app_developer() from public, anon;
grant execute on function public.is_app_developer() to authenticated;

create table if not exists public.app_feedback (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  couple_id uuid references public.couples(id) on delete set null,
  category text not null
    check (category in ('bug', 'suggestion', 'feedback')),
  subject text not null
    check (char_length(trim(subject)) between 1 and 100),
  message text not null
    check (char_length(trim(message)) between 1 and 1500),
  app_version text not null default ''
    check (char_length(app_version) <= 40),
  device_info text not null default ''
    check (char_length(device_info) <= 240),
  status text not null default 'new'
    check (status in ('new', 'reviewed', 'resolved')),
  created_at timestamptz not null default now()
);

create index if not exists idx_app_feedback_status_created
  on public.app_feedback (status, created_at desc);

create index if not exists idx_app_feedback_user_id
  on public.app_feedback (user_id);

create index if not exists idx_app_feedback_couple_id
  on public.app_feedback (couple_id)
  where couple_id is not null;

alter table public.app_feedback enable row level security;

revoke all on public.app_feedback from anon, authenticated;
grant select, insert, update, delete on public.app_feedback to authenticated;

drop policy if exists "app_feedback_insert_authenticated" on public.app_feedback;
create policy "app_feedback_insert_authenticated"
  on public.app_feedback
  for insert
  to authenticated
  with check (
    user_id = (select auth.uid())
    and (
      couple_id is null
      or couple_id = (select public.current_user_couple_id())
    )
  );

drop policy if exists "app_feedback_select_developer_only" on public.app_feedback;
create policy "app_feedback_select_developer_only"
  on public.app_feedback
  for select
  to authenticated
  using ((select public.is_app_developer()));

drop policy if exists "app_feedback_update_developer_only" on public.app_feedback;
create policy "app_feedback_update_developer_only"
  on public.app_feedback
  for update
  to authenticated
  using ((select public.is_app_developer()))
  with check ((select public.is_app_developer()));

drop policy if exists "app_feedback_delete_developer_only" on public.app_feedback;
create policy "app_feedback_delete_developer_only"
  on public.app_feedback
  for delete
  to authenticated
  using ((select public.is_app_developer()));

-- Developer-only inbox listing with submitter nickname/avatar metadata.
create or replace function public.list_developer_feedback(
  p_category text default null,
  p_status text default null
)
returns table (
  id uuid,
  user_id uuid,
  couple_id uuid,
  category text,
  subject text,
  message text,
  app_version text,
  device_info text,
  status text,
  created_at timestamptz,
  submitter_nickname text,
  submitter_avatar_url text
)
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  if not public.is_app_developer() then
    raise exception 'FORBIDDEN';
  end if;

  return query
  select
    f.id,
    f.user_id,
    f.couple_id,
    f.category,
    f.subject,
    f.message,
    f.app_version,
    f.device_info,
    f.status,
    f.created_at,
    p.nickname as submitter_nickname,
    p.avatar_url as submitter_avatar_url
  from public.app_feedback f
  left join public.profiles p on p.id = f.user_id
  where (p_category is null or f.category = p_category)
    and (p_status is null or f.status = p_status)
  order by f.created_at desc
  limit 200;
end;
$$;

revoke all on function public.list_developer_feedback(text, text) from public, anon;
grant execute on function public.list_developer_feedback(text, text) to authenticated;

-- -----------------------------------------------------------------------------
-- 2. Doodle Reactions (`couple_doodles.partner_reaction` & RPC)
-- -----------------------------------------------------------------------------

alter table public.couple_doodles
  add column if not exists partner_reaction text;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'couple_doodles_partner_reaction_check'
      and conrelid = 'public.couple_doodles'::regclass
  ) then
    alter table public.couple_doodles
      add constraint couple_doodles_partner_reaction_check
      check (
        partner_reaction is null
        or char_length(trim(partner_reaction)) between 1 and 16
      );
  end if;
end;
$$;

create or replace function public.react_to_couple_doodle(
  p_doodle_id uuid,
  p_reaction text default null
)
returns public.couple_doodles
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_clean_reaction text;
  v_doodle public.couple_doodles;
  v_updated public.couple_doodles;
  v_actor_name text;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  v_clean_reaction := nullif(trim(coalesce(p_reaction, '')), '');
  if v_clean_reaction is not null and char_length(v_clean_reaction) > 16 then
    raise exception 'INVALID_REACTION';
  end if;

  select *
  into v_doodle
  from public.couple_doodles
  where id = p_doodle_id
    and couple_id = v_couple_id
  for update;

  if not found then
    raise exception 'DOODLE_NOT_FOUND';
  end if;

  update public.couple_doodles
  set partner_reaction = v_clean_reaction
  where id = v_doodle.id
  returning * into v_updated;

  if v_clean_reaction is not null and v_updated.author_id <> v_uid then
    select coalesce(nullif(trim(nickname), ''), 'Your partner')
    into v_actor_name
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
      v_updated.author_id,
      v_uid,
      'doodle',
      left(v_actor_name || ' reacted ' || v_clean_reaction || ' to your doodle 🎨', 100),
      left(
        coalesce(
          nullif(trim(v_updated.caption), ''),
          'Sent a sweet reaction on your drawing!'
        ),
        240
      ),
      jsonb_build_object(
        'route', '/home',
        'doodle_id', v_updated.id,
        'reaction', v_clean_reaction,
        'sender_id', v_uid,
        'sender_name', v_actor_name
      )
    );
  end if;

  return v_updated;
end;
$$;

revoke all on function public.react_to_couple_doodle(uuid, text) from public, anon;
grant execute on function public.react_to_couple_doodle(uuid, text) to authenticated;

-- -----------------------------------------------------------------------------
-- 3. Auto-Read Notification Helper (`mark_notifications_read_by_type`)
-- -----------------------------------------------------------------------------

create or replace function public.mark_notifications_read_by_type(
  p_types text[]
)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_updated_count integer := 0;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  if p_types is null or cardinality(p_types) = 0 then
    return 0;
  end if;

  update public.couple_notifications
  set is_read = true
  where recipient_id = v_uid
    and is_read = false
    and type = any(p_types);

  get diagnostics v_updated_count = row_count;
  return v_updated_count;
end;
$$;

revoke all on function public.mark_notifications_read_by_type(text[]) from public, anon;
grant execute on function public.mark_notifications_read_by_type(text[]) to authenticated;

-- -----------------------------------------------------------------------------
-- 4. Privacy-Safe Profile Preview RPC (`get_profile_preview`)
-- -----------------------------------------------------------------------------

create or replace function public.get_profile_preview(
  p_user_id uuid
)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_profile public.profiles;
  v_is_self boolean;
  v_is_partner boolean;
  v_can_view boolean;
  v_show_birthday boolean;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  if p_user_id is null then
    return null;
  end if;

  v_couple_id := public.current_user_couple_id();

  select *
  into v_profile
  from public.profiles
  where id = p_user_id;

  if not found then
    return null;
  end if;

  v_is_self := (v_profile.id = v_uid);
  v_is_partner := (
    not v_is_self
    and v_couple_id is not null
    and v_profile.couple_id = v_couple_id
  );

  v_can_view := v_is_self
    or v_is_partner
    or exists (
      select 1
      from public.memory_posts mp
      where mp.author_id = v_profile.id
        and mp.visibility = 'public'
    )
    or exists (
      select 1
      from public.memory_comments mc
      join public.memory_posts mp on mp.id = mc.post_id
      where mc.author_id = v_profile.id
        and mp.visibility = 'public'
    );

  if not v_can_view then
    return null;
  end if;

  v_show_birthday := v_is_self
    or v_is_partner
    or (v_profile.birthday_visibility = 'public');

  return jsonb_build_object(
    'id', v_profile.id,
    'nickname', v_profile.nickname,
    'avatar_url', v_profile.avatar_url,
    'bio', v_profile.bio,
    'birthday', case when v_show_birthday then v_profile.birthday else null end,
    'birthday_visibility', v_profile.birthday_visibility,
    'is_self', v_is_self,
    'is_partner', v_is_partner
  );
end;
$$;

revoke all on function public.get_profile_preview(uuid) from public, anon;
grant execute on function public.get_profile_preview(uuid) to authenticated;

-- -----------------------------------------------------------------------------
-- 5. Pet 3.0 Backend (Mini-Game + Daily Wishes + Badges + 4 New Outfits)
-- -----------------------------------------------------------------------------

alter table public.couple_pets
  add column if not exists minigame_last_played_at timestamptz,
  add column if not exists minigame_high_score integer not null default 0,
  add column if not exists unlocked_badges text[] not null default '{}'::text[],
  add column if not exists daily_wish_date date,
  add column if not exists completed_wishes text[] not null default '{}'::text[],
  add column if not exists owned_accessories text[] not null default '{}'::text[];

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'couple_pets_minigame_high_score_check'
      and conrelid = 'public.couple_pets'::regclass
  ) then
    alter table public.couple_pets
      add constraint couple_pets_minigame_high_score_check
      check (minigame_high_score >= 0);
  end if;
end;
$$;

-- Expand allowed pet accessories to include the 4 new Pet 3.0 outfits.
alter table public.couple_pets
  drop constraint if exists couple_pets_accessory_check;

alter table public.couple_pets
  add constraint couple_pets_accessory_check
  check (
    accessory is null
    or accessory in (
      'ribbon',
      'sprout',
      'beret',
      'scarf',
      'flower_crown',
      'cozy_hoodie',
      'tiny_glasses',
      'strawberry_hat'
    )
  );

-- Expand `couple_pet_diary.event_type` to log mini-game plays, daily wishes, and badges.
alter table public.couple_pet_diary
  drop constraint if exists couple_pet_diary_event_type_check;

alter table public.couple_pet_diary
  add constraint couple_pet_diary_event_type_check
  check (
    event_type in (
      'feed',
      'cuddle',
      'play',
      'tuck_in',
      'adventure_start',
      'adventure_claim',
      'decor_buy',
      'evolve',
      'minigame',
      'daily_wish',
      'badge'
    )
  );

-- Expand `equip_couple_pet_accessory` to support both XP classics and Pet 3.0 outfits.
create or replace function public.equip_couple_pet_accessory(
  p_accessory text default null
)
returns public.couple_pets
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_pet public.couple_pets;
  v_required_xp integer := 0;
  v_owned boolean := false;
  v_updated public.couple_pets;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  if p_accessory is not null
     and p_accessory not in (
       'ribbon',
       'sprout',
       'beret',
       'scarf',
       'flower_crown',
       'cozy_hoodie',
       'tiny_glasses',
       'strawberry_hat'
     ) then
    raise exception 'INVALID_PET_ACCESSORY';
  end if;

  select *
  into v_pet
  from public.couple_pets
  where couple_id = v_couple_id
  for update;

  if not found then
    raise exception 'PET_NOT_ADOPTED';
  end if;

  if p_accessory is not null then
    if p_accessory in ('flower_crown', 'cozy_hoodie', 'tiny_glasses', 'strawberry_hat') then
      v_owned := p_accessory = any(coalesce(v_pet.owned_accessories, '{}'::text[]));
      if not v_owned then
        raise exception 'ACCESSORY_LOCKED';
      end if;
    else
      v_required_xp := case p_accessory
        when 'ribbon' then 0
        when 'sprout' then 30
        when 'beret' then 75
        when 'scarf' then 120
        else 0
      end;
      if v_pet.xp < v_required_xp
         and not (p_accessory = any(coalesce(v_pet.owned_accessories, '{}'::text[]))) then
        raise exception 'ACCESSORY_LOCKED';
      end if;
    end if;
  end if;

  update public.couple_pets
  set accessory = p_accessory,
      updated_at = now()
  where couple_id = v_couple_id
  returning * into v_updated;

  return v_updated;
end;
$$;

revoke all on function public.equip_couple_pet_accessory(text) from public, anon;
grant execute on function public.equip_couple_pet_accessory(text) to authenticated;

-- Expand `purchase_or_equip_pet_decor` to also purchase/equip the 4 new outfits.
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
  v_new_owned_accessories text[];
  v_new_backdrop text;
  v_new_accessory text;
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

  if p_kind not in ('backdrop', 'prop', 'accessory') then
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
  elsif p_kind = 'prop' then
    case p_item_id
      when 'fairy_lights' then v_price := 4; v_item_label := 'Fairy Lights';
      when 'potted_monstera' then v_price := 4; v_item_label := 'Potted Plant';
      when 'plush_cushion' then v_price := 5; v_item_label := 'Plush Cushion';
      when 'tea_set' then v_price := 6; v_item_label := 'Matcha Tea Set';
      when 'vinyl_player' then v_price := 7; v_item_label := 'Vinyl Player';
      when 'moon_lamp' then v_price := 8; v_item_label := 'Moon Lamp';
      else raise exception 'INVALID_DECOR_ITEM';
    end case;
  else
    case p_item_id
      when 'flower_crown' then v_price := 5; v_item_label := 'Flower Crown';
      when 'cozy_hoodie' then v_price := 6; v_item_label := 'Cozy Hoodie';
      when 'tiny_glasses' then v_price := 5; v_item_label := 'Tiny Glasses';
      when 'strawberry_hat' then v_price := 7; v_item_label := 'Strawberry Hat';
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
  v_new_owned_accessories := coalesce(v_pet.owned_accessories, '{}'::text[]);
  v_new_backdrop := v_pet.room_backdrop;
  v_new_accessory := v_pet.accessory;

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
  elsif p_kind = 'prop' then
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
  else
    v_owned := p_item_id = any(v_new_owned_accessories);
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
      v_new_owned_accessories := array_append(v_new_owned_accessories, p_item_id);
      v_new_accessory := p_item_id;
      v_purchased := true;
      v_equipped := true;
    else
      if v_pet.accessory = p_item_id then
        v_new_accessory := null;
        v_equipped := false;
      else
        v_new_accessory := p_item_id;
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
    owned_accessories = v_new_owned_accessories,
    accessory = v_new_accessory,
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
        v_actor_name || ' unlocked ' || v_item_label || ' for ' || v_updated.name || ' ✨',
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

-- Pet 3.0 RPC 1: Complete Catch-the-Peaches / Pet Mini-Game (30-min cooldown)
create or replace function public.complete_pet_minigame(
  p_score integer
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
  v_cooldown constant interval := interval '30 minutes';
  v_retry_seconds integer;
  v_treats_awarded integer;
  v_xp_gain integer;
  v_new_xp integer;
  v_new_stage text;
  v_new_streak integer;
  v_new_high_score integer;
  v_is_new_high boolean;
  v_badges text[];
  v_newly_unlocked text[] := '{}'::text[];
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

  if p_score is null or p_score < 0 or p_score > 100 then
    raise exception 'INVALID_MINIGAME_SCORE';
  end if;

  select *
  into v_pet
  from public.couple_pets
  where couple_id = v_couple_id
  for update;

  if not found then
    raise exception 'PET_NOT_ADOPTED';
  end if;

  if v_pet.minigame_last_played_at is not null
     and v_pet.minigame_last_played_at > (v_now - v_cooldown) then
    v_retry_seconds := greatest(
      1,
      ceil(extract(epoch from ((v_pet.minigame_last_played_at + v_cooldown) - v_now)))::integer
    );
    return jsonb_build_object(
      'ok', false,
      'reason', 'cooldown',
      'retry_after_seconds', v_retry_seconds,
      'pet', to_jsonb(v_pet)
    );
  end if;

  v_treats_awarded := case when p_score >= 15 then 2 else 1 end;
  v_xp_gain := least(20, 6 + (p_score / 3));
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

  v_is_new_high := p_score > v_pet.minigame_high_score;
  v_new_high_score := greatest(v_pet.minigame_high_score, p_score);

  v_badges := coalesce(v_pet.unlocked_badges, '{}'::text[]);
  if not ('first_friend' = any(v_badges)) then
    v_badges := array_append(v_badges, 'first_friend');
    v_newly_unlocked := array_append(v_newly_unlocked, 'first_friend');
  end if;
  if v_new_streak >= 7 and not ('streak_7' = any(v_badges)) then
    v_badges := array_append(v_badges, 'streak_7');
    v_newly_unlocked := array_append(v_newly_unlocked, 'streak_7');
  end if;
  if coalesce(cardinality(v_pet.collected_stickers), 0) >= 5
     and not ('explorer_5' = any(v_badges)) then
    v_badges := array_append(v_badges, 'explorer_5');
    v_newly_unlocked := array_append(v_newly_unlocked, 'explorer_5');
  end if;
  if v_new_high_score >= 20 and not ('gamer_20' = any(v_badges)) then
    v_badges := array_append(v_badges, 'gamer_20');
    v_newly_unlocked := array_append(v_newly_unlocked, 'gamer_20');
  end if;

  update public.couple_pets
  set
    treats = treats + v_treats_awarded,
    xp = v_new_xp,
    stage = v_new_stage,
    happiness = least(100, happiness + 10)::smallint,
    care_streak = v_new_streak,
    last_streak_date = v_today,
    minigame_last_played_at = v_now,
    minigame_high_score = v_new_high_score,
    unlocked_badges = v_badges,
    last_cared_by = v_uid,
    last_action = 'minigame',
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
    'minigame',
    left(
      v_actor_name || ' scored ' || p_score || ' playing with ' || v_updated.name ||
      ' and won +' || v_treats_awarded || ' Peach Treat' ||
      case when v_treats_awarded = 1 then '' else 's' end || ' 🎮',
      180
    )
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
    'retry_after_seconds', 0,
    'score', p_score,
    'is_new_high_score', v_is_new_high,
    'treats_awarded', v_treats_awarded,
    'xp_gained', v_xp_gain,
    'evolved', (v_new_stage <> v_pet.stage),
    'newly_unlocked_badges', to_jsonb(v_newly_unlocked),
    'pet', to_jsonb(v_updated)
  );
end;
$$;

revoke all on function public.complete_pet_minigame(integer) from public, anon;
grant execute on function public.complete_pet_minigame(integer) to authenticated;

-- Pet 3.0 RPC 2: Claim a Daily Wish (+1 Peach Treat once per UTC day per wish)
create or replace function public.claim_pet_daily_wish(
  p_wish_id text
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
  v_completed text[];
  v_wish_label text;
  v_new_xp integer;
  v_new_stage text;
  v_badges text[];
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

  case p_wish_id
    when 'pet_cuddle' then v_wish_label := 'Cozy Pet Cuddle';
    when 'daily_connect' then v_wish_label := 'Daily Couple Check-In';
    else raise exception 'INVALID_WISH_ID';
  end case;

  select *
  into v_pet
  from public.couple_pets
  where couple_id = v_couple_id
  for update;

  if not found then
    raise exception 'PET_NOT_ADOPTED';
  end if;

  if v_pet.daily_wish_date is distinct from v_today then
    v_completed := '{}'::text[];
  else
    v_completed := coalesce(v_pet.completed_wishes, '{}'::text[]);
  end if;

  if p_wish_id = any(v_completed) or cardinality(v_completed) >= 2 then
    return jsonb_build_object(
      'ok', false,
      'reason', 'already_claimed',
      'treats_awarded', 0,
      'pet', to_jsonb(v_pet)
    );
  end if;

  v_completed := array_append(v_completed, p_wish_id);
  v_new_xp := v_pet.xp + 5;
  v_new_stage := case
    when v_new_xp >= 120 then 'companion'
    when v_new_xp >= 30 then 'baby'
    else 'egg'
  end;

  v_badges := coalesce(v_pet.unlocked_badges, '{}'::text[]);
  if not ('first_friend' = any(v_badges)) then
    v_badges := array_append(v_badges, 'first_friend');
  end if;
  if v_pet.care_streak >= 7 and not ('streak_7' = any(v_badges)) then
    v_badges := array_append(v_badges, 'streak_7');
  end if;
  if coalesce(cardinality(v_pet.collected_stickers), 0) >= 5
     and not ('explorer_5' = any(v_badges)) then
    v_badges := array_append(v_badges, 'explorer_5');
  end if;
  if v_pet.minigame_high_score >= 20 and not ('gamer_20' = any(v_badges)) then
    v_badges := array_append(v_badges, 'gamer_20');
  end if;

  update public.couple_pets
  set
    treats = treats + 1,
    xp = v_new_xp,
    stage = v_new_stage,
    daily_wish_date = v_today,
    completed_wishes = v_completed,
    unlocked_badges = v_badges,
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
    'daily_wish',
    left(
      v_actor_name || ' fulfilled ' || v_updated.name || '''s Daily Wish (' ||
      v_wish_label || ') for +1 Peach Treat 🌟',
      180
    )
  );

  return jsonb_build_object(
    'ok', true,
    'wish_id', p_wish_id,
    'treats_awarded', 1,
    'xp_gained', 5,
    'evolved', (v_new_stage <> v_pet.stage),
    'pet', to_jsonb(v_updated)
  );
end;
$$;

revoke all on function public.claim_pet_daily_wish(text) from public, anon;
grant execute on function public.claim_pet_daily_wish(text) to authenticated;

-- -----------------------------------------------------------------------------
-- 6. Realtime Publication & REPLICA IDENTITY FULL
-- -----------------------------------------------------------------------------

alter table public.app_feedback replica identity full;

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    if not exists (
      select 1
      from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'app_feedback'
    ) then
      alter publication supabase_realtime add table public.app_feedback;
    end if;
  end if;
end;
$$;
