-- =============================================================================
-- Peachytwo Dearly — Phase 5: Care, Lively Notifications & Mutual Unlink
-- Migration: 005_phase5_care_and_notifications.sql
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Tables
-- -----------------------------------------------------------------------------

-- a) Couple Notifications (realtime inbox & partner event banners)
create table if not exists public.couple_notifications (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  sender_id uuid references public.profiles(id) on delete set null,
  type text not null
    check (type in (
      'boop',
      'mood',
      'love_note',
      'match',
      'daily_answer',
      'unlink_request',
      'unlink_cancelled',
      'unlink_completed',
      'system'
    )),
  title text not null
    check (char_length(trim(title)) between 1 and 100),
  body text not null
    check (char_length(trim(body)) between 1 and 240),
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);

create index if not exists idx_couple_notifications_recipient_created
  on public.couple_notifications (recipient_id, created_at desc);

create index if not exists idx_couple_notifications_couple_created
  on public.couple_notifications (couple_id, created_at desc);

create index if not exists idx_couple_notifications_sender_id
  on public.couple_notifications (sender_id)
  where sender_id is not null;

-- b) Mutual Unlink Requests (gentle close-this-chapter workflow)
create table if not exists public.unlink_requests (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  requested_by uuid not null references public.profiles(id) on delete cascade,
  reason_code text not null
    check (reason_code in (
      'separate_ways',
      'need_space',
      'switching_accounts',
      'prefer_not_to_say'
    )),
  closing_message text
    check (closing_message is null or char_length(trim(closing_message)) <= 240),
  status text not null default 'pending'
    check (status in ('pending', 'confirmed', 'cancelled')),
  partner_responded_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index if not exists idx_unlink_requests_pending_couple_unique
  on public.unlink_requests (couple_id)
  where status = 'pending';

create index if not exists idx_unlink_requests_couple_created
  on public.unlink_requests (couple_id, created_at desc);

create index if not exists idx_unlink_requests_requested_by
  on public.unlink_requests (requested_by);

drop trigger if exists trg_unlink_requests_set_updated_at on public.unlink_requests;
create trigger trg_unlink_requests_set_updated_at
  before update on public.unlink_requests
  for each row
  execute function public.set_updated_at();

-- -----------------------------------------------------------------------------
-- 2. Grants & Row-Level Security (Strict 1-Partner Couple Isolation)
-- -----------------------------------------------------------------------------

alter table public.couple_notifications enable row level security;
alter table public.unlink_requests enable row level security;

-- couple_notifications: recipients read & mark read; senders insert to partner
revoke all on public.couple_notifications from anon, authenticated;
grant select, insert on public.couple_notifications to authenticated;
grant update (is_read) on public.couple_notifications to authenticated;

-- unlink_requests: read-only directly; state transitions happen via RPCs
revoke all on public.unlink_requests from anon, authenticated;
grant select on public.unlink_requests to authenticated;

drop policy if exists "couple_notifications_select_recipient" on public.couple_notifications;
create policy "couple_notifications_select_recipient"
  on public.couple_notifications
  for select
  to authenticated
  using (
    couple_id = (select public.current_user_couple_id())
    and recipient_id = (select auth.uid())
  );

drop policy if exists "couple_notifications_update_recipient_read" on public.couple_notifications;
create policy "couple_notifications_update_recipient_read"
  on public.couple_notifications
  for update
  to authenticated
  using (
    couple_id = (select public.current_user_couple_id())
    and recipient_id = (select auth.uid())
  )
  with check (
    couple_id = (select public.current_user_couple_id())
    and recipient_id = (select auth.uid())
  );

drop policy if exists "couple_notifications_insert_partner" on public.couple_notifications;
create policy "couple_notifications_insert_partner"
  on public.couple_notifications
  for insert
  to authenticated
  with check (
    couple_id = (select public.current_user_couple_id())
    and sender_id = (select auth.uid())
    and recipient_id <> (select auth.uid())
    and exists (
      select 1
      from public.couples c
      where c.id = couple_notifications.couple_id
        and (
          (c.partner_a_id = (select auth.uid()) and c.partner_b_id = couple_notifications.recipient_id)
          or (c.partner_b_id = (select auth.uid()) and c.partner_a_id = couple_notifications.recipient_id)
        )
    )
  );

drop policy if exists "unlink_requests_select_couple" on public.unlink_requests;
create policy "unlink_requests_select_couple"
  on public.unlink_requests
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

-- -----------------------------------------------------------------------------
-- 3. Atomic RPCs (SECURITY DEFINER, search_path = public)
-- -----------------------------------------------------------------------------

-- 1) Update couple_type and anniversary_date for the caller's couple space
create or replace function public.update_couple_details(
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

-- 2) Send a playful "boop" notification to the paired partner
create or replace function public.send_partner_boop(
  p_message text default null
)
returns public.couple_notifications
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
  v_notif public.couple_notifications;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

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

  return v_notif;
end;
$$;

-- 3) Request a gentle mutual unlink & notify the paired partner
create or replace function public.request_couple_unlink(
  p_reason_code text,
  p_closing_message text default null
)
returns public.unlink_requests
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
  v_request public.unlink_requests;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  if p_reason_code not in (
    'separate_ways',
    'need_space',
    'switching_accounts',
    'prefer_not_to_say'
  ) then
    raise exception 'INVALID_REASON_CODE';
  end if;

  v_clean_message := nullif(trim(coalesce(p_closing_message, '')), '');
  if v_clean_message is not null and char_length(v_clean_message) > 240 then
    raise exception 'INVALID_CLOSING_MESSAGE';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  select *
  into v_couple
  from public.couples
  where id = v_couple_id
    and (partner_a_id = v_uid or partner_b_id = v_uid)
  for update;

  if not found then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  if exists (
    select 1
    from public.unlink_requests
    where couple_id = v_couple_id
      and status = 'pending'
  ) then
    raise exception 'UNLINK_ALREADY_PENDING';
  end if;

  insert into public.unlink_requests (
    couple_id,
    requested_by,
    reason_code,
    closing_message,
    status
  )
  values (
    v_couple_id,
    v_uid,
    p_reason_code,
    v_clean_message,
    'pending'
  )
  returning * into v_request;

  v_partner_id := case
    when v_couple.partner_a_id = v_uid then v_couple.partner_b_id
    else v_couple.partner_a_id
  end;

  if v_partner_id is not null then
    select coalesce(nullif(trim(nickname), ''), 'Your partner')
    into v_sender_name
    from public.profiles
    where id = v_uid;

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
      'unlink_request',
      'A gentle check-in about your space',
      left(
        v_sender_name || ' asked to gently close this chapter together. Open Settings whenever you are ready.',
        240
      )
    );
  end if;

  return v_request;
end;
$$;

-- 4) Cancel or withdraw a pending unlink request & notify the other partner
create or replace function public.cancel_couple_unlink(
  p_request_id uuid
)
returns public.unlink_requests
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_couple public.couples;
  v_request public.unlink_requests;
  v_other_id uuid;
  v_actor_name text;
  v_body text;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  if p_request_id is null then
    raise exception 'UNLINK_REQUEST_NOT_FOUND';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  select *
  into v_couple
  from public.couples
  where id = v_couple_id
    and (partner_a_id = v_uid or partner_b_id = v_uid)
  for update;

  if not found then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  select *
  into v_request
  from public.unlink_requests
  where id = p_request_id
    and couple_id = v_couple_id
  for update;

  if not found then
    raise exception 'UNLINK_REQUEST_NOT_FOUND';
  end if;

  if v_request.status <> 'pending' then
    raise exception 'UNLINK_REQUEST_NOT_PENDING';
  end if;

  update public.unlink_requests
  set
    status = 'cancelled',
    partner_responded_at = case
      when v_uid <> v_request.requested_by then now()
      else v_request.partner_responded_at
    end,
    updated_at = now()
  where id = v_request.id
  returning * into v_request;

  v_other_id := case
    when v_couple.partner_a_id = v_uid then v_couple.partner_b_id
    else v_couple.partner_a_id
  end;

  if v_other_id is not null then
    select coalesce(nullif(trim(nickname), ''), 'Your partner')
    into v_actor_name
    from public.profiles
    where id = v_uid;

    v_body := case
      when v_uid = v_request.requested_by then
        v_actor_name || ' withdrew the unlink request. Your space remains open.'
      else
        v_actor_name || ' chose to pause and talk first. Your space remains open.'
    end;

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
      v_other_id,
      v_uid,
      'unlink_cancelled',
      'Unlink request paused',
      left(v_body, 240)
    );
  end if;

  return v_request;
end;
$$;

-- 5) Confirm a pending unlink request (partner immediately, or requester after 7 days)
create or replace function public.confirm_couple_unlink(
  p_request_id uuid
)
returns public.unlink_requests
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_couple public.couples;
  v_request public.unlink_requests;
  v_now timestamptz := now();
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  if p_request_id is null then
    raise exception 'UNLINK_REQUEST_NOT_FOUND';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  select *
  into v_couple
  from public.couples
  where id = v_couple_id
    and (partner_a_id = v_uid or partner_b_id = v_uid)
  for update;

  if not found then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  select *
  into v_request
  from public.unlink_requests
  where id = p_request_id
    and couple_id = v_couple_id
  for update;

  if not found then
    raise exception 'UNLINK_REQUEST_NOT_FOUND';
  end if;

  if v_request.status <> 'pending' then
    raise exception 'UNLINK_REQUEST_NOT_PENDING';
  end if;

  -- Partner can confirm immediately; requester can solo-confirm only after 7 days.
  if v_uid = v_request.requested_by
     and v_request.created_at > (v_now - interval '7 days') then
    raise exception 'PARTNER_CONFIRMATION_REQUIRED';
  end if;

  update public.unlink_requests
  set
    status = 'confirmed',
    partner_responded_at = v_now,
    updated_at = v_now
  where id = v_request.id
  returning * into v_request;

  -- Record closing notifications before clearing couple linkage.
  insert into public.couple_notifications (
    couple_id,
    recipient_id,
    sender_id,
    type,
    title,
    body
  )
  values (
    v_couple.id,
    v_couple.partner_a_id,
    v_uid,
    'unlink_completed',
    'This chapter has been gently closed',
    'Your couple space has been unlinked. Your account is still yours whenever you are ready.'
  );

  if v_couple.partner_b_id is not null then
    insert into public.couple_notifications (
      couple_id,
      recipient_id,
      sender_id,
      type,
      title,
      body
    )
    values (
      v_couple.id,
      v_couple.partner_b_id,
      v_uid,
      'unlink_completed',
      'This chapter has been gently closed',
      'Your couple space has been unlinked. Your account is still yours whenever you are ready.'
    );
  end if;

  -- Clear couple_id on both profiles cleanly while preserving both user accounts.
  update public.profiles
  set
    couple_id = null,
    updated_at = v_now
  where id = v_couple.partner_a_id
     or (v_couple.partner_b_id is not null and id = v_couple.partner_b_id);

  -- Delete the couples row cleanly (cascades couple-scoped data).
  delete from public.couples
  where id = v_couple.id;

  return v_request;
end;
$$;

-- Restrict RPC execute permissions to authenticated users only
revoke all on function public.update_couple_details(text, date) from public, anon;
grant execute on function public.update_couple_details(text, date) to authenticated;

revoke all on function public.send_partner_boop(text) from public, anon;
grant execute on function public.send_partner_boop(text) to authenticated;

revoke all on function public.request_couple_unlink(text, text) from public, anon;
grant execute on function public.request_couple_unlink(text, text) to authenticated;

revoke all on function public.cancel_couple_unlink(uuid) from public, anon;
grant execute on function public.cancel_couple_unlink(uuid) to authenticated;

revoke all on function public.confirm_couple_unlink(uuid) from public, anon;
grant execute on function public.confirm_couple_unlink(uuid) to authenticated;

-- -----------------------------------------------------------------------------
-- 4. Realtime Publication
-- -----------------------------------------------------------------------------

alter table public.couple_notifications replica identity full;
alter table public.unlink_requests replica identity full;

do $$
declare
  v_table text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    foreach v_table in array array[
      'couple_notifications',
      'unlink_requests'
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
