-- =============================================================================
-- Peachytwo Dearly — Phase 8 (v0.9.0 Part 1):
--   1. Fix Chat (`couple_messages`) & Memory Comments (`memory_comments`)
--      42P17 RLS self-recursion bug via SECURITY DEFINER helpers
--   2. Community Separation, Categories, Realtime & Chat Sharing
--   3. Custom Moods & Partner Status Note Reactions (`couple_statuses`)
--   4. Flexible Monthsary Gifts (`monthsary_items`)
--   5. Notification Deep-Linking Payloads, Triggers & Clear Read
-- Migration: 008_phase8_fixes_community_and_play.sql
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Schema Extensions
-- -----------------------------------------------------------------------------

-- a) Community-only category column on `memory_posts`
alter table public.memory_posts
  add column if not exists category text not null default 'moments';

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'memory_posts_category_check'
      and conrelid = 'public.memory_posts'::regclass
  ) then
    alter table public.memory_posts
      add constraint memory_posts_category_check
      check (category in ('moments', 'dates', 'long_distance', 'milestones', 'funny'));
  end if;
end;
$$;

create index if not exists idx_memory_posts_public_category_created
  on public.memory_posts (category, created_at desc)
  where visibility = 'public';

-- b) Shared Community post card & quoted partner status note on `couple_messages`
alter table public.couple_messages
  add column if not exists shared_post_id uuid
    references public.memory_posts(id) on delete set null,
  add column if not exists quoted_note_text text;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'couple_messages_quoted_note_text_check'
      and conrelid = 'public.couple_messages'::regclass
  ) then
    alter table public.couple_messages
      add constraint couple_messages_quoted_note_text_check
      check (quoted_note_text is null or char_length(quoted_note_text) <= 200);
  end if;
end;
$$;

-- Allow chat messages that share a Community post without requiring text body
alter table public.couple_messages
  drop constraint if exists couple_messages_content_required;

alter table public.couple_messages
  add constraint couple_messages_content_required check (
    length(trim(body)) > 0
    or photo_path is not null
    or shared_post_id is not null
  );

create index if not exists idx_couple_messages_shared_post_id
  on public.couple_messages (shared_post_id)
  where shared_post_id is not null;

-- c) Custom mood (already supported up to 40 chars on mood_label) & partner reaction on `couple_statuses`
alter table public.couple_statuses
  add column if not exists partner_reaction text;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'couple_statuses_partner_reaction_check'
      and conrelid = 'public.couple_statuses'::regclass
  ) then
    alter table public.couple_statuses
      add constraint couple_statuses_partner_reaction_check
      check (
        partner_reaction is null
        or char_length(trim(partner_reaction)) between 1 and 16
      );
  end if;
end;
$$;

-- d) Flexible Monthsary gifts on `monthsary_items`
alter table public.monthsary_items
  drop constraint if exists monthsary_items_item_type_check;

alter table public.monthsary_items
  add constraint monthsary_items_item_type_check check (
    item_type in (
      'gift_link',
      'gift_card',
      'gift_photo',
      'gift_note',
      'proof_photo',
      'todo',
      'idea'
    )
  );

-- e) Deep-link payload & expanded types on `couple_notifications`
alter table public.couple_notifications
  add column if not exists payload jsonb not null default '{}'::jsonb;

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
      'unlink_request',
      'unlink_cancelled',
      'unlink_completed',
      'system'
    )
  );

-- -----------------------------------------------------------------------------
-- 2. Fix 42P17 Infinite RLS Recursion on `couple_messages` & `memory_comments`
-- -----------------------------------------------------------------------------

-- Helper: validates reply_to_id belongs to the same couple without triggering
-- self-referential RLS recursion on `couple_messages`.
create or replace function public.can_reply_to_couple_message(
  p_reply_to_id uuid,
  p_couple_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select
    p_reply_to_id is null
    or exists (
      select 1
      from public.couple_messages m
      where m.id = p_reply_to_id
        and m.couple_id = p_couple_id
    );
$$;

revoke all on function public.can_reply_to_couple_message(uuid, uuid) from public, anon;
grant execute on function public.can_reply_to_couple_message(uuid, uuid) to authenticated;

-- Helper: validates shared_post_id is either public or belongs to the couple.
create or replace function public.can_share_memory_post(
  p_post_id uuid,
  p_couple_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select
    p_post_id is null
    or exists (
      select 1
      from public.memory_posts mp
      where mp.id = p_post_id
        and (mp.visibility = 'public' or mp.couple_id = p_couple_id)
    );
$$;

revoke all on function public.can_share_memory_post(uuid, uuid) from public, anon;
grant execute on function public.can_share_memory_post(uuid, uuid) to authenticated;

-- Helper: validates parent_comment_id belongs to the same post without
-- triggering self-referential RLS recursion on `memory_comments`.
create or replace function public.can_reply_to_memory_comment(
  p_parent_comment_id uuid,
  p_post_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select
    p_parent_comment_id is null
    or exists (
      select 1
      from public.memory_comments pc
      where pc.id = p_parent_comment_id
        and pc.post_id = p_post_id
    );
$$;

revoke all on function public.can_reply_to_memory_comment(uuid, uuid) from public, anon;
grant execute on function public.can_reply_to_memory_comment(uuid, uuid) to authenticated;

-- Replace recursive INSERT policy on `couple_messages`
drop policy if exists "couple_messages_insert_sender" on public.couple_messages;
create policy "couple_messages_insert_sender"
  on public.couple_messages
  for insert
  to authenticated
  with check (
    couple_id = (select public.current_user_couple_id())
    and sender_id = (select auth.uid())
    and public.can_reply_to_couple_message(reply_to_id, couple_id)
    and public.can_share_memory_post(shared_post_id, couple_id)
  );

-- Replace recursive INSERT policy on `memory_comments`
drop policy if exists "memory_comments_insert_visible" on public.memory_comments;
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
    and public.can_reply_to_memory_comment(parent_comment_id, post_id)
  );

-- Full CRUD grants consistent with RLS on memories tables
grant select, insert, update, delete on public.memory_posts to authenticated;
grant select, insert, update, delete on public.memory_comments to authenticated;
grant select, insert, update, delete on public.memory_reactions to authenticated;

drop policy if exists "memory_comments_update_author" on public.memory_comments;
create policy "memory_comments_update_author"
  on public.memory_comments
  for update
  to authenticated
  using (author_id = (select auth.uid()))
  with check (author_id = (select auth.uid()));

-- -----------------------------------------------------------------------------
-- 3. Partner Status Note Reaction RPC (safely updates only `partner_reaction`)
-- -----------------------------------------------------------------------------

create or replace function public.react_to_partner_status(
  p_target_user_id uuid,
  p_reaction text default null
)
returns public.couple_statuses
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_clean text;
  v_updated public.couple_statuses;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  if p_target_user_id is null or p_target_user_id = v_uid then
    raise exception 'INVALID_TARGET_PARTNER';
  end if;

  v_clean := nullif(trim(coalesce(p_reaction, '')), '');
  if v_clean is not null and char_length(v_clean) > 16 then
    raise exception 'INVALID_REACTION';
  end if;

  update public.couple_statuses
  set partner_reaction = v_clean
  where user_id = p_target_user_id
    and couple_id = v_couple_id
  returning * into v_updated;

  if not found then
    raise exception 'STATUS_NOT_FOUND';
  end if;

  return v_updated;
end;
$$;

revoke all on function public.react_to_partner_status(uuid, text) from public, anon;
grant execute on function public.react_to_partner_status(uuid, text) to authenticated;

-- -----------------------------------------------------------------------------
-- 4. Notifications: Delete Read Policy, Clear Read RPC & Rich Deep-Link Triggers
-- -----------------------------------------------------------------------------

grant delete on public.couple_notifications to authenticated;

drop policy if exists "couple_notifications_delete_recipient_read" on public.couple_notifications;
create policy "couple_notifications_delete_recipient_read"
  on public.couple_notifications
  for delete
  to authenticated
  using (
    couple_id = (select public.current_user_couple_id())
    and recipient_id = (select auth.uid())
    and is_read = true
  );

create or replace function public.clear_read_notifications()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_deleted integer := 0;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    return 0;
  end if;

  delete from public.couple_notifications
  where couple_id = v_couple_id
    and recipient_id = v_uid
    and is_read = true;

  get diagnostics v_deleted = row_count;
  return v_deleted;
end;
$$;

revoke all on function public.clear_read_notifications() from public, anon;
grant execute on function public.clear_read_notifications() to authenticated;

-- Update `send_partner_boop` to populate deep-link payload (`/boop`)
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
    body,
    payload
  )
  values (
    v_couple_id,
    v_partner_id,
    v_uid,
    'boop',
    v_title,
    v_body,
    jsonb_build_object(
      'route', '/boop',
      'sender_id', v_uid,
      'sender_name', v_sender_name,
      'message', v_body,
      'sent_at', v_now
    )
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

-- Trigger 1: Notify partner when a new chat message is sent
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
  -- Never block message delivery if notification insertion fails.
  return new;
end;
$$;

drop trigger if exists trg_couple_messages_notify_partner on public.couple_messages;
create trigger trg_couple_messages_notify_partner
  after insert on public.couple_messages
  for each row
  execute function public.notify_partner_on_chat_message();

revoke all on function public.notify_partner_on_chat_message() from public, anon, authenticated;

-- Trigger 2: Notify post author (and parent commenter if different) on new comment
create or replace function public.notify_on_memory_comment()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_post public.memory_posts;
  v_sender_name text;
  v_route text;
  v_parent_author_id uuid;
  v_parent_couple_id uuid;
  v_payload jsonb;
begin
  select *
  into v_post
  from public.memory_posts
  where id = new.post_id;

  if not found then
    return new;
  end if;

  select coalesce(nullif(trim(nickname), ''), 'Someone')
  into v_sender_name
  from public.profiles
  where id = new.author_id;

  v_route := case
    when v_post.visibility = 'public' then '/community'
    else '/memories'
  end;

  v_payload := jsonb_build_object(
    'route', v_route,
    'post_id', new.post_id,
    'comment_id', new.id,
    'visibility', v_post.visibility,
    'sender_id', new.author_id,
    'sender_name', v_sender_name
  );

  -- Notify post author when someone else comments
  if v_post.author_id <> new.author_id then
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
      v_post.couple_id,
      v_post.author_id,
      new.author_id,
      'comment',
      left(
        v_sender_name || case
          when v_post.visibility = 'public' then ' commented on your Community post 💬'
          else ' commented on your memory 💬'
        end,
        100
      ),
      left(trim(new.body), 240),
      v_payload
    );
  end if;

  -- If this is a reply, also notify the parent comment author if distinct
  if new.parent_comment_id is not null then
    select pc.author_id
    into v_parent_author_id
    from public.memory_comments pc
    where pc.id = new.parent_comment_id;

    if v_parent_author_id is not null
       and v_parent_author_id <> new.author_id
       and v_parent_author_id <> v_post.author_id then
      select p.couple_id
      into v_parent_couple_id
      from public.profiles p
      where p.id = v_parent_author_id;

      if v_parent_couple_id is not null then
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
          v_parent_couple_id,
          v_parent_author_id,
          new.author_id,
          'comment',
          left(v_sender_name || ' replied to your comment 💬', 100),
          left(trim(new.body), 240),
          v_payload
        );
      end if;
    end if;
  end if;

  return new;
exception when others then
  -- Never block comment creation if notification insertion fails.
  return new;
end;
$$;

drop trigger if exists trg_memory_comments_notify_owner on public.memory_comments;
create trigger trg_memory_comments_notify_owner
  after insert on public.memory_comments
  for each row
  execute function public.notify_on_memory_comment();

revoke all on function public.notify_on_memory_comment() from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- 5. Realtime Publication & REPLICA IDENTITY FULL Verification
-- -----------------------------------------------------------------------------

alter table public.memory_posts replica identity full;
alter table public.memory_comments replica identity full;
alter table public.memory_reactions replica identity full;
alter table public.couple_messages replica identity full;
alter table public.couple_statuses replica identity full;
alter table public.couple_notifications replica identity full;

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
      'couple_statuses',
      'couple_notifications'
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
