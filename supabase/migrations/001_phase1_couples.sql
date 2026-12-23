-- =============================================================================
-- Peachytwo Dearly — Phase 1: Cloud Accounts, Profiles, and Strict 1-Partner Lock
-- Migration: 001_phase1_couples.sql
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Tables
-- -----------------------------------------------------------------------------

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  nickname text,
  avatar_url text,
  birthday date,
  theme_id text not null default 'strawberry_milk'
    check (theme_id in (
      'strawberry_milk',
      'matcha_cream',
      'midnight_lavender',
      'warm_peach'
    )),
  onboarding_completed boolean not null default false,
  couple_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.couples (
  id uuid primary key default gen_random_uuid(),
  partner_a_id uuid not null unique references public.profiles(id) on delete cascade,
  partner_b_id uuid unique references public.profiles(id) on delete set null,
  couple_type text not null
    check (couple_type in (
      'long_distance',
      'dating',
      'living_together',
      'engaged_married'
    )),
  anniversary_date date,
  invite_code char(6) unique,
  invite_expires_at timestamptz,
  paired_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint couples_distinct_partners check (partner_a_id <> partner_b_id)
);

-- Add deferred FK from profiles.couple_id -> couples.id
do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'profiles_couple_id_fkey'
      and conrelid = 'public.profiles'::regclass
  ) then
    alter table public.profiles
      add constraint profiles_couple_id_fkey
      foreign key (couple_id)
      references public.couples(id)
      on delete set null;
  end if;
end;
$$;

create index if not exists idx_profiles_couple_id
  on public.profiles (couple_id);

create index if not exists idx_couples_invite_code
  on public.couples (invite_code)
  where invite_code is not null;

-- -----------------------------------------------------------------------------
-- 2. Triggers & Invariant Guards
-- -----------------------------------------------------------------------------

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists trg_profiles_set_updated_at on public.profiles;
create trigger trg_profiles_set_updated_at
  before update on public.profiles
  for each row
  execute function public.set_updated_at();

drop trigger if exists trg_couples_set_updated_at on public.couples;
create trigger trg_couples_set_updated_at
  before update on public.couples
  for each row
  execute function public.set_updated_at();

-- Prevent a user from appearing as partner_a in one couple and partner_b in another.
create or replace function public.enforce_single_couple_membership()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if exists (
    select 1
    from public.couples c
    where c.id <> new.id
      and (
        c.partner_a_id = new.partner_a_id
        or c.partner_b_id = new.partner_a_id
        or (
          new.partner_b_id is not null
          and (c.partner_a_id = new.partner_b_id or c.partner_b_id = new.partner_b_id)
        )
      )
  ) then
    raise exception 'ALREADY_PAIRED: A user may belong to at most one couple.';
  end if;

  return new;
end;
$$;

drop trigger if exists trg_couples_single_membership on public.couples;
create trigger trg_couples_single_membership
  before insert or update on public.couples
  for each row
  execute function public.enforce_single_couple_membership();

-- Auto-create a profile row whenever a new auth.users record is created.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, nickname)
  values (
    new.id,
    nullif(trim(coalesce(new.raw_user_meta_data ->> 'nickname', '')), '')
  )
  on conflict (id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row
  execute function public.handle_new_user();

-- -----------------------------------------------------------------------------
-- 3. RLS Helper & Invite Code Generator
-- -----------------------------------------------------------------------------

create or replace function public.current_user_couple_id()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select couple_id
  from public.profiles
  where id = auth.uid();
$$;

-- Generates a 6-character uppercase alphanumeric code excluding 0/O/1/I.
create or replace function public.generate_couple_invite_code()
returns char(6)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_bytes bytea;
  v_code text;
  v_idx int;
  v_attempt int := 0;
begin
  loop
    v_attempt := v_attempt + 1;
    if v_attempt > 50 then
      raise exception 'INVITE_CODE_GENERATION_FAILED';
    end if;

    v_bytes := decode(replace(gen_random_uuid()::text, '-', ''), 'hex');
    v_code := '';

    for i in 0..5 loop
      v_idx := (get_byte(v_bytes, i) % 32) + 1;
      v_code := v_code || substr(v_alphabet, v_idx, 1);
    end loop;

    exit when not exists (
      select 1 from public.couples where invite_code = v_code::char(6)
    );
  end loop;

  return v_code::char(6);
end;
$$;

-- -----------------------------------------------------------------------------
-- 4. Atomic Pairing RPCs (SECURITY DEFINER)
-- -----------------------------------------------------------------------------

create or replace function public.create_couple_space(
  p_couple_type text,
  p_anniversary date default null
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

  -- Ensure profile row exists and lock it.
  insert into public.profiles (id)
  values (v_uid)
  on conflict (id) do nothing;

  perform 1
  from public.profiles
  where id = v_uid
  for update;

  -- Check existing couple membership.
  select *
  into v_couple
  from public.couples
  where partner_a_id = v_uid or partner_b_id = v_uid
  for update;

  if found then
    if v_couple.partner_b_id is not null then
      raise exception 'ALREADY_PAIRED';
    end if;

    -- Existing unpaired space created by this user: regenerate if expired/missing.
    if v_couple.invite_code is null
       or v_couple.invite_expires_at is null
       or v_couple.invite_expires_at <= now() then
      v_code := public.generate_couple_invite_code();

      update public.couples
      set couple_type = p_couple_type,
          anniversary_date = coalesce(p_anniversary, anniversary_date),
          invite_code = v_code,
          invite_expires_at = now() + interval '24 hours',
          updated_at = now()
      where id = v_couple.id
      returning * into v_couple;
    else
      update public.couples
      set couple_type = p_couple_type,
          anniversary_date = coalesce(p_anniversary, anniversary_date),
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

  -- Create a brand new couple space with a 24-hour invite code.
  v_code := public.generate_couple_invite_code();

  insert into public.couples (
    partner_a_id,
    couple_type,
    anniversary_date,
    invite_code,
    invite_expires_at
  )
  values (
    v_uid,
    p_couple_type,
    p_anniversary,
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

create or replace function public.pair_with_invite_code(
  p_code text
)
returns public.couples
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_clean_code text;
  v_target public.couples;
  v_own_unpaired_id uuid;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_clean_code := upper(regexp_replace(coalesce(p_code, ''), '\s+', '', 'g'));
  if char_length(v_clean_code) <> 6
     or v_clean_code !~ '^[ABCDEFGHJKLMNPQRSTUVWXYZ23456789]{6}$' then
    raise exception 'INVALID_INVITE_CODE';
  end if;

  -- Ensure caller profile exists and lock it.
  insert into public.profiles (id)
  values (v_uid)
  on conflict (id) do nothing;

  perform 1
  from public.profiles
  where id = v_uid
  for update;

  -- Reject if caller is already in a completed (paired) couple.
  if exists (
    select 1
    from public.couples
    where (partner_a_id = v_uid or partner_b_id = v_uid)
      and partner_b_id is not null
  ) then
    raise exception 'ALREADY_PAIRED';
  end if;

  -- Lock target couple row atomically.
  select *
  into v_target
  from public.couples
  where invite_code = v_clean_code::char(6)
  for update;

  if not found then
    raise exception 'INVITE_CODE_NOT_FOUND';
  end if;

  if v_target.partner_a_id = v_uid then
    raise exception 'CANNOT_PAIR_WITH_SELF';
  end if;

  if v_target.partner_b_id is not null then
    raise exception 'COUPLE_ALREADY_FULL';
  end if;

  if v_target.invite_expires_at is null
     or v_target.invite_expires_at <= now() then
    raise exception 'INVITE_CODE_EXPIRED';
  end if;

  -- If caller previously created an empty unpaired space, clean it up so they
  -- can join their partner's space without violating the 1-partner lock.
  select id
  into v_own_unpaired_id
  from public.couples
  where partner_a_id = v_uid
    and partner_b_id is null
    and id <> v_target.id
  for update;

  if v_own_unpaired_id is not null then
    update public.profiles
    set couple_id = null,
        updated_at = now()
    where id = v_uid;

    delete from public.couples
    where id = v_own_unpaired_id;
  end if;

  -- Pair atomically and invalidate the invite code.
  update public.couples
  set partner_b_id = v_uid,
      paired_at = now(),
      invite_code = null,
      invite_expires_at = null,
      updated_at = now()
  where id = v_target.id
  returning * into v_target;

  -- Link both profiles to the couple.
  update public.profiles
  set couple_id = v_target.id,
      updated_at = now()
  where id in (v_target.partner_a_id, v_uid);

  return v_target;
end;
$$;

-- Restrict RPC and trigger function permissions.
revoke all on function public.set_updated_at() from public, anon, authenticated;
revoke all on function public.enforce_single_couple_membership() from public, anon, authenticated;
revoke all on function public.handle_new_user() from public, anon, authenticated;
revoke all on function public.generate_couple_invite_code() from public, anon, authenticated;
revoke all on function public.current_user_couple_id() from public, anon;
grant execute on function public.current_user_couple_id() to authenticated;

revoke all on function public.create_couple_space(text, date) from public, anon;
grant execute on function public.create_couple_space(text, date) to authenticated;

revoke all on function public.pair_with_invite_code(text) from public, anon;
grant execute on function public.pair_with_invite_code(text) to authenticated;

-- -----------------------------------------------------------------------------
-- 5. Row-Level Security (RLS) Policies & Column Grants
-- -----------------------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.couples enable row level security;

-- Lock down direct table mutations so clients cannot spoof couple_id or partners.
revoke insert, delete, update on public.profiles from anon, authenticated;
grant select on public.profiles to authenticated;
grant update (
  nickname,
  avatar_url,
  birthday,
  theme_id,
  onboarding_completed
) on public.profiles to authenticated;

revoke insert, delete, update on public.couples from anon, authenticated;
grant select on public.couples to authenticated;
grant update (
  couple_type,
  anniversary_date
) on public.couples to authenticated;

-- Profiles policies
drop policy if exists "profiles_select_self_or_partner" on public.profiles;
create policy "profiles_select_self_or_partner"
  on public.profiles
  for select
  to authenticated
  using (
    (select auth.uid()) = id
    or (
      couple_id is not null
      and couple_id = public.current_user_couple_id()
    )
  );

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own"
  on public.profiles
  for update
  to authenticated
  using ((select auth.uid()) = id)
  with check (
    (select auth.uid()) = id
    and couple_id is not distinct from public.current_user_couple_id()
  );

-- Couples policies
drop policy if exists "couples_select_own" on public.couples;
create policy "couples_select_own"
  on public.couples
  for select
  to authenticated
  using (
    (select auth.uid()) = partner_a_id
    or (select auth.uid()) = partner_b_id
  );

drop policy if exists "couples_update_own" on public.couples;
create policy "couples_update_own"
  on public.couples
  for update
  to authenticated
  using (
    (select auth.uid()) = partner_a_id
    or (select auth.uid()) = partner_b_id
  )
  with check (
    (select auth.uid()) = partner_a_id
    or (select auth.uid()) = partner_b_id
  );

-- -----------------------------------------------------------------------------
-- 6. Realtime Publication for Instant Pairing Updates
-- -----------------------------------------------------------------------------

alter table public.couples replica identity full;

do $$
begin
  if exists (
    select 1 from pg_publication where pubname = 'supabase_realtime'
  ) and not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'couples'
  ) then
    alter publication supabase_realtime add table public.couples;
  end if;
end;
$$;
