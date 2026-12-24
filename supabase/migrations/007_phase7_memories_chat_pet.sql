-- =============================================================================
-- Peachytwo Dearly — Phase 7: Memories Feed, Private Chat & Shared Couple Pet
-- Migration: 007_phase7_memories_chat_pet.sql
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Memories Feed (`memory_posts`, `memory_comments`, `memory_reactions`)
-- -----------------------------------------------------------------------------

create table if not exists public.memory_posts (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  author_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  caption text not null default ''
    check (char_length(caption) <= 600),
  photo_path text
    check (photo_path is null or char_length(photo_path) <= 500),
  visibility text not null default 'private'
    check (visibility in ('private', 'public')),
  memory_date date not null default current_date,
  created_at timestamptz not null default now(),
  constraint memory_posts_content_required check (
    char_length(trim(caption)) > 0 or photo_path is not null
  )
);

create index if not exists idx_memory_posts_couple_created
  on public.memory_posts (couple_id, created_at desc);

create index if not exists idx_memory_posts_public_created
  on public.memory_posts (created_at desc)
  where visibility = 'public';

create index if not exists idx_memory_posts_author_id
  on public.memory_posts (author_id);

create index if not exists idx_memory_posts_photo_path
  on public.memory_posts (photo_path)
  where photo_path is not null;

create table if not exists public.memory_comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.memory_posts(id) on delete cascade,
  parent_comment_id uuid references public.memory_comments(id) on delete cascade,
  author_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  body text not null
    check (char_length(trim(body)) between 1 and 300),
  created_at timestamptz not null default now()
);

create index if not exists idx_memory_comments_post_created
  on public.memory_comments (post_id, created_at asc);

create index if not exists idx_memory_comments_parent_id
  on public.memory_comments (parent_comment_id)
  where parent_comment_id is not null;

create index if not exists idx_memory_comments_author_id
  on public.memory_comments (author_id);

create table if not exists public.memory_reactions (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.memory_posts(id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  emoji text not null default '❤️'
    check (char_length(trim(emoji)) between 1 and 16),
  created_at timestamptz not null default now(),
  constraint memory_reactions_post_user_unique unique (post_id, user_id)
);

create index if not exists idx_memory_reactions_user_id
  on public.memory_reactions (user_id);

alter table public.memory_posts enable row level security;
alter table public.memory_comments enable row level security;
alter table public.memory_reactions enable row level security;

revoke all on public.memory_posts from anon, authenticated;
grant select, insert, update, delete on public.memory_posts to authenticated;

revoke all on public.memory_comments from anon, authenticated;
grant select, insert, delete on public.memory_comments to authenticated;

revoke all on public.memory_reactions from anon, authenticated;
grant select, insert, update, delete on public.memory_reactions to authenticated;

-- memory_posts RLS
create policy "memory_posts_select_visible"
  on public.memory_posts
  for select
  to authenticated
  using (
    couple_id = (select public.current_user_couple_id())
    or visibility = 'public'
  );

create policy "memory_posts_insert_couple"
  on public.memory_posts
  for insert
  to authenticated
  with check (
    couple_id = (select public.current_user_couple_id())
    and author_id = (select auth.uid())
  );

create policy "memory_posts_update_author"
  on public.memory_posts
  for update
  to authenticated
  using (
    author_id = (select auth.uid())
    and couple_id = (select public.current_user_couple_id())
  )
  with check (
    author_id = (select auth.uid())
    and couple_id = (select public.current_user_couple_id())
  );

create policy "memory_posts_delete_author"
  on public.memory_posts
  for delete
  to authenticated
  using (author_id = (select auth.uid()));

-- memory_comments RLS
create policy "memory_comments_select_visible"
  on public.memory_comments
  for select
  to authenticated
  using (
    exists (
      select 1
      from public.memory_posts mp
      where mp.id = memory_comments.post_id
        and (
          mp.couple_id = (select public.current_user_couple_id())
          or mp.visibility = 'public'
        )
    )
  );

create policy "memory_comments_insert_visible"
  on public.memory_comments
  for insert
  to authenticated
  with check (
    author_id = (select auth.uid())
    and exists (
      select 1
      from public.memory_posts mp
      where mp.id = memory_comments.post_id
        and (
          mp.couple_id = (select public.current_user_couple_id())
          or mp.visibility = 'public'
        )
    )
    and (
      parent_comment_id is null
      or exists (
        select 1
        from public.memory_comments pc
        where pc.id = memory_comments.parent_comment_id
          and pc.post_id = memory_comments.post_id
      )
    )
  );

create policy "memory_comments_delete_author_or_post_owner"
  on public.memory_comments
  for delete
  to authenticated
  using (
    author_id = (select auth.uid())
    or exists (
      select 1
      from public.memory_posts mp
      where mp.id = memory_comments.post_id
        and mp.author_id = (select auth.uid())
    )
  );

-- memory_reactions RLS
create policy "memory_reactions_select_visible"
  on public.memory_reactions
  for select
  to authenticated
  using (
    exists (
      select 1
      from public.memory_posts mp
      where mp.id = memory_reactions.post_id
        and (
          mp.couple_id = (select public.current_user_couple_id())
          or mp.visibility = 'public'
        )
    )
  );

create policy "memory_reactions_insert_own"
  on public.memory_reactions
  for insert
  to authenticated
  with check (
    user_id = (select auth.uid())
    and exists (
      select 1
      from public.memory_posts mp
      where mp.id = memory_reactions.post_id
        and (
          mp.couple_id = (select public.current_user_couple_id())
          or mp.visibility = 'public'
        )
    )
  );

create policy "memory_reactions_update_own"
  on public.memory_reactions
  for update
  to authenticated
  using (
    user_id = (select auth.uid())
    and exists (
      select 1
      from public.memory_posts mp
      where mp.id = memory_reactions.post_id
        and (
          mp.couple_id = (select public.current_user_couple_id())
          or mp.visibility = 'public'
        )
    )
  )
  with check (
    user_id = (select auth.uid())
    and exists (
      select 1
      from public.memory_posts mp
      where mp.id = memory_reactions.post_id
        and (
          mp.couple_id = (select public.current_user_couple_id())
          or mp.visibility = 'public'
        )
    )
  );

create policy "memory_reactions_delete_own"
  on public.memory_reactions
  for delete
  to authenticated
  using (user_id = (select auth.uid()));

-- Safe minimal profile lookup for Community memory authors & commenters
-- (exposes ONLY id, nickname, avatar_url — never birthday, bio, or couple_id).
create or replace function public.get_memory_author_profiles(p_user_ids uuid[])
returns table (
  id uuid,
  nickname text,
  avatar_url text
)
language sql
stable
security definer
set search_path = public
as $$
  select p.id, p.nickname, p.avatar_url
  from public.profiles p
  where auth.uid() is not null
    and p.id = any(coalesce(p_user_ids, array[]::uuid[]))
    and (
      p.id = auth.uid()
      or (
        p.couple_id is not null
        and p.couple_id = public.current_user_couple_id()
      )
      or exists (
        select 1
        from public.memory_posts mp
        where mp.author_id = p.id
          and mp.visibility = 'public'
      )
      or exists (
        select 1
        from public.memory_comments mc
        join public.memory_posts mp on mp.id = mc.post_id
        where mc.author_id = p.id
          and mp.visibility = 'public'
      )
    );
$$;

revoke all on function public.get_memory_author_profiles(uuid[]) from public, anon;
grant execute on function public.get_memory_author_profiles(uuid[]) to authenticated;

-- -----------------------------------------------------------------------------
-- 2. Private Partner Chat (`couple_messages`, 100% couple-locked)
-- -----------------------------------------------------------------------------

create table if not exists public.couple_messages (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  sender_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  body text not null default ''
    check (char_length(body) <= 1000),
  photo_path text
    check (photo_path is null or char_length(photo_path) <= 500),
  reply_to_id uuid references public.couple_messages(id) on delete set null,
  reaction_emoji text
    check (reaction_emoji is null or char_length(trim(reaction_emoji)) between 1 and 16),
  read_at timestamptz,
  created_at timestamptz not null default now(),
  constraint couple_messages_content_required check (
    length(trim(body)) > 0 or photo_path is not null
  )
);

create index if not exists idx_couple_messages_couple_created
  on public.couple_messages (couple_id, created_at desc);

create index if not exists idx_couple_messages_unread
  on public.couple_messages (couple_id, sender_id)
  where read_at is null;

create index if not exists idx_couple_messages_sender_id
  on public.couple_messages (sender_id);

create index if not exists idx_couple_messages_reply_to_id
  on public.couple_messages (reply_to_id)
  where reply_to_id is not null;

alter table public.couple_messages enable row level security;

revoke all on public.couple_messages from anon, authenticated;
grant select, insert, delete on public.couple_messages to authenticated;
grant update (read_at, reaction_emoji) on public.couple_messages to authenticated;

create policy "couple_messages_select_couple"
  on public.couple_messages
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

create policy "couple_messages_insert_sender"
  on public.couple_messages
  for insert
  to authenticated
  with check (
    couple_id = (select public.current_user_couple_id())
    and sender_id = (select auth.uid())
    and (
      reply_to_id is null
      or exists (
        select 1
        from public.couple_messages m
        where m.id = couple_messages.reply_to_id
          and m.couple_id = (select public.current_user_couple_id())
      )
    )
  );

create policy "couple_messages_update_partner_receipt_or_reaction"
  on public.couple_messages
  for update
  to authenticated
  using (
    couple_id = (select public.current_user_couple_id())
    and sender_id <> (select auth.uid())
  )
  with check (
    couple_id = (select public.current_user_couple_id())
    and sender_id <> (select auth.uid())
  );

create policy "couple_messages_delete_sender"
  on public.couple_messages
  for delete
  to authenticated
  using (
    couple_id = (select public.current_user_couple_id())
    and sender_id = (select auth.uid())
  );

-- -----------------------------------------------------------------------------
-- 3. Shared Couple Pet (`couple_pets`, `couple_pet_treat_logs` & RPCs)
-- -----------------------------------------------------------------------------

create table if not exists public.couple_pets (
  couple_id uuid primary key references public.couples(id) on delete cascade,
  species text not null
    check (species in ('peach_cat', 'mochi_bunny', 'matcha_bear', 'lavender_puppy')),
  name text not null
    check (char_length(trim(name)) between 1 and 24),
  xp integer not null default 0
    check (xp >= 0),
  stage text not null default 'egg'
    check (stage in ('egg', 'baby', 'companion')),
  treats integer not null default 5
    check (treats >= 0),
  hunger smallint not null default 80
    check (hunger between 0 and 100),
  happiness smallint not null default 80
    check (happiness between 0 and 100),
  energy smallint not null default 80
    check (energy between 0 and 100),
  accessory text
    check (accessory is null or accessory in ('ribbon', 'beret', 'sprout', 'scarf')),
  last_fed_at timestamptz,
  last_cuddled_at timestamptz,
  last_played_at timestamptz,
  last_tucked_at timestamptz,
  last_cared_by uuid references public.profiles(id) on delete set null,
  last_action text,
  updated_at timestamptz not null default now()
);

create index if not exists idx_couple_pets_last_cared_by
  on public.couple_pets (last_cared_by)
  where last_cared_by is not null;

create table if not exists public.couple_pet_treat_logs (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  awarded_by uuid not null references public.profiles(id) on delete cascade,
  earned_date date not null default (now() at time zone 'utc')::date,
  amount integer not null check (amount between 1 and 3),
  reason text not null check (char_length(trim(reason)) between 1 and 64),
  created_at timestamptz not null default now()
);

create index if not exists idx_couple_pet_treat_logs_couple_date
  on public.couple_pet_treat_logs (couple_id, earned_date);

create index if not exists idx_couple_pet_treat_logs_awarded_by
  on public.couple_pet_treat_logs (awarded_by);

alter table public.couple_pets enable row level security;
alter table public.couple_pet_treat_logs enable row level security;

revoke all on public.couple_pets from anon, authenticated;
grant select on public.couple_pets to authenticated;

revoke all on public.couple_pet_treat_logs from anon, authenticated;
grant select on public.couple_pet_treat_logs to authenticated;

create policy "couple_pets_select_couple"
  on public.couple_pets
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

create policy "couple_pet_treat_logs_select_couple"
  on public.couple_pet_treat_logs
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

-- RPC 1: Adopt or rename the couple's shared pet.
create or replace function public.adopt_couple_pet(
  p_species text,
  p_name text
)
returns public.couple_pets
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_clean_name text;
  v_pet public.couple_pets;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  if p_species not in ('peach_cat', 'mochi_bunny', 'matcha_bear', 'lavender_puppy') then
    raise exception 'INVALID_PET_SPECIES';
  end if;

  v_clean_name := trim(coalesce(p_name, ''));
  if char_length(v_clean_name) < 1 or char_length(v_clean_name) > 24 then
    raise exception 'INVALID_PET_NAME';
  end if;

  insert into public.couple_pets (
    couple_id,
    species,
    name,
    last_cared_by,
    last_action,
    updated_at
  )
  values (
    v_couple_id,
    p_species,
    v_clean_name,
    v_uid,
    'adopted',
    now()
  )
  on conflict (couple_id) do update
  set
    species = excluded.species,
    name = excluded.name,
    updated_at = now()
  returning * into v_pet;

  return v_pet;
end;
$$;

revoke all on function public.adopt_couple_pet(text, text) from public, anon;
grant execute on function public.adopt_couple_pet(text, text) to authenticated;

-- RPC 2: Care for the couple's pet with anti-spam cooldowns & auto-evolution.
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
  v_updated public.couple_pets;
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

  update public.couple_pets
  set
    xp = v_new_xp,
    stage = v_new_stage,
    treats = v_new_treats,
    hunger = v_hunger::smallint,
    happiness = v_happiness::smallint,
    energy = v_energy::smallint,
    last_fed_at = case when p_action = 'feed' then v_now else last_fed_at end,
    last_cuddled_at = case when p_action = 'cuddle' then v_now else last_cuddled_at end,
    last_played_at = case when p_action = 'play' then v_now else last_played_at end,
    last_tucked_at = case when p_action = 'tuck_in' then v_now else last_tucked_at end,
    last_cared_by = v_uid,
    last_action = p_action,
    updated_at = v_now
  where couple_id = v_couple_id
  returning * into v_updated;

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

-- RPC 3: Safely award +1..+3 Peach Treats (daily capped at 6 per couple).
create or replace function public.award_couple_treats(
  p_amount integer,
  p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_today date := (now() at time zone 'utc')::date;
  v_clean_reason text;
  v_pet public.couple_pets;
  v_earned_today integer := 0;
  v_daily_cap constant integer := 6;
  v_awarded integer := 0;
  v_updated public.couple_pets;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  if p_amount is null or p_amount < 1 or p_amount > 3 then
    raise exception 'INVALID_TREAT_AMOUNT';
  end if;

  v_clean_reason := trim(coalesce(p_reason, ''));
  if char_length(v_clean_reason) < 1 or char_length(v_clean_reason) > 64 then
    raise exception 'INVALID_TREAT_REASON';
  end if;

  select *
  into v_pet
  from public.couple_pets
  where couple_id = v_couple_id
  for update;

  if not found then
    return jsonb_build_object(
      'awarded', 0,
      'reason', 'no_pet',
      'treats', 0
    );
  end if;

  select coalesce(sum(amount), 0)::integer
  into v_earned_today
  from public.couple_pet_treat_logs
  where couple_id = v_couple_id
    and earned_date = v_today;

  if v_earned_today >= v_daily_cap then
    return jsonb_build_object(
      'awarded', 0,
      'reason', 'daily_cap',
      'treats', v_pet.treats,
      'pet', to_jsonb(v_pet)
    );
  end if;

  v_awarded := least(p_amount, v_daily_cap - v_earned_today);

  insert into public.couple_pet_treat_logs (
    couple_id,
    awarded_by,
    earned_date,
    amount,
    reason
  )
  values (
    v_couple_id,
    v_uid,
    v_today,
    v_awarded,
    v_clean_reason
  );

  update public.couple_pets
  set treats = treats + v_awarded,
      updated_at = now()
  where couple_id = v_couple_id
  returning * into v_updated;

  return jsonb_build_object(
    'awarded', v_awarded,
    'reason', v_clean_reason,
    'treats', v_updated.treats,
    'pet', to_jsonb(v_updated)
  );
end;
$$;

revoke all on function public.award_couple_treats(integer, text) from public, anon;
grant execute on function public.award_couple_treats(integer, text) to authenticated;

-- RPC 4: Equip or remove an unlocked pet accessory.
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
     and p_accessory not in ('ribbon', 'sprout', 'beret', 'scarf') then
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

  v_required_xp := case p_accessory
    when 'ribbon' then 0
    when 'sprout' then 30
    when 'beret' then 75
    when 'scarf' then 120
    else 0
  end;

  if p_accessory is not null and v_pet.xp < v_required_xp then
    raise exception 'ACCESSORY_LOCKED';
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

-- -----------------------------------------------------------------------------
-- 4. Storage RLS Updates (`dearly-media`: avatars, monthsary, memories, chat)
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
        (storage.foldername(name))[1] = 'monthsary'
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
      or (
        (storage.foldername(name))[1] = 'chat'
        and (storage.foldername(name))[2] = (select public.current_user_couple_id())::text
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
        (storage.foldername(name))[1] in ('monthsary', 'memories', 'chat')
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
        (storage.foldername(name))[1] in ('monthsary', 'memories', 'chat')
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
        (storage.foldername(name))[1] in ('monthsary', 'memories', 'chat')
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
        (storage.foldername(name))[1] in ('monthsary', 'memories', 'chat')
        and (storage.foldername(name))[2] = (select public.current_user_couple_id())::text
      )
    )
  );

-- -----------------------------------------------------------------------------
-- 5. Realtime Publication & REPLICA IDENTITY FULL
-- -----------------------------------------------------------------------------

alter table public.memory_posts replica identity full;
alter table public.memory_comments replica identity full;
alter table public.memory_reactions replica identity full;
alter table public.couple_messages replica identity full;
alter table public.couple_pets replica identity full;

do $$
declare
  v_table text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    foreach v_table in array array[
      'memory_posts',
      'memory_comments',
      'memory_reactions',
      'couple_messages',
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
