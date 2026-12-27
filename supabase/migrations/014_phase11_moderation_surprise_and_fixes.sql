-- =============================================================================
-- Peachytwo Dearly — Phase 11 (v1.1.0 Part 1):
--   1. Developer-Only Community Moderation (`community_reports` + Mod Delete RPCs)
--   2. Hide Until Monthsary Day (`monthsary_items` server-enforced surprise masking)
--   3. 6-Theme DB Sync (`sky_blueberry`, `butter_honey` on `profiles.theme_id`)
--   4. Clean Account Deletion Helper (`delete_my_account_data`)
-- Migration: 014_phase11_moderation_surprise_and_fixes.sql
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Developer-Only Community Moderation (`community_reports` & Mod RPCs)
-- -----------------------------------------------------------------------------

-- Ensure `developer_admins` contains ONLY Yuri's verified user_id.
delete from public.developer_admins
where user_id <> '738ce63c-ef65-42ac-966f-7c4407408e84'::uuid;

insert into public.developer_admins (user_id)
select p.id
from public.profiles p
where p.id = '738ce63c-ef65-42ac-966f-7c4407408e84'::uuid
on conflict (user_id) do nothing;

create table if not exists public.community_reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null default auth.uid()
    references public.profiles(id) on delete cascade,
  target_type text not null
    check (target_type in ('post', 'comment')),
  post_id uuid
    references public.memory_posts(id) on delete cascade,
  comment_id uuid
    references public.memory_comments(id) on delete cascade,
  reason text not null
    check (reason in ('spam', 'inappropriate', 'harassment', 'other')),
  details text not null default ''
    check (char_length(details) <= 500),
  target_preview text not null default ''
    check (char_length(target_preview) <= 300),
  status text not null default 'open'
    check (status in ('open', 'reviewed', 'removed', 'dismissed')),
  created_at timestamptz not null default now(),
  constraint community_reports_target_consistency check (
    status = 'removed'
    or (target_type = 'post' and post_id is not null and comment_id is null)
    or (target_type = 'comment' and comment_id is not null)
  )
);

create index if not exists idx_community_reports_status_created
  on public.community_reports (status, created_at desc);

create index if not exists idx_community_reports_reporter_id
  on public.community_reports (reporter_id);

create index if not exists idx_community_reports_post_id
  on public.community_reports (post_id)
  where post_id is not null;

create index if not exists idx_community_reports_comment_id
  on public.community_reports (comment_id)
  where comment_id is not null;

alter table public.community_reports enable row level security;

revoke all on public.community_reports from anon, authenticated;
grant select, insert, update, delete on public.community_reports to authenticated;

drop policy if exists "community_reports_insert_public_only" on public.community_reports;
create policy "community_reports_insert_public_only"
  on public.community_reports
  for insert
  to authenticated
  with check (
    reporter_id = (select auth.uid())
    and status = 'open'
    and (
      (
        target_type = 'post'
        and post_id is not null
        and comment_id is null
        and exists (
          select 1
          from public.memory_posts mp
          where mp.id = community_reports.post_id
            and mp.visibility = 'public'
        )
      )
      or (
        target_type = 'comment'
        and comment_id is not null
        and exists (
          select 1
          from public.memory_comments mc
          join public.memory_posts mp on mp.id = mc.post_id
          where mc.id = community_reports.comment_id
            and mp.visibility = 'public'
            and (
              community_reports.post_id is null
              or community_reports.post_id = mp.id
            )
        )
      )
    )
  );

drop policy if exists "community_reports_select_developer_only" on public.community_reports;
create policy "community_reports_select_developer_only"
  on public.community_reports
  for select
  to authenticated
  using ((select public.is_app_developer()));

drop policy if exists "community_reports_update_developer_only" on public.community_reports;
create policy "community_reports_update_developer_only"
  on public.community_reports
  for update
  to authenticated
  using ((select public.is_app_developer()))
  with check ((select public.is_app_developer()));

drop policy if exists "community_reports_delete_developer_only" on public.community_reports;
create policy "community_reports_delete_developer_only"
  on public.community_reports
  for delete
  to authenticated
  using ((select public.is_app_developer()));

-- Allow the verified app developer to clean up Storage photos of mod-deleted
-- Community posts in `dearly-media/memories/...` while keeping all other
-- folders strictly locked to each couple/user.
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
        (storage.foldername(name))[1] = any (
          array[
            'monthsary',
            'memories',
            'chat',
            'voice',
            'goals',
            'capsules',
            'doodles'
          ]
        )
        and (storage.foldername(name))[2] = (select public.current_user_couple_id())::text
      )
      or (
        (storage.foldername(name))[1] = 'memories'
        and (select public.is_app_developer())
      )
    )
  );

-- RPC 1: Developer-only Mod Delete for public Community posts
create or replace function public.developer_delete_community_post(
  p_post_id uuid
)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_post public.memory_posts;
  v_preview text;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  if not public.is_app_developer() then
    raise exception 'FORBIDDEN';
  end if;

  select *
  into v_post
  from public.memory_posts
  where id = p_post_id
    and visibility = 'public'
  for update;

  if not found then
    raise exception 'POST_NOT_FOUND';
  end if;

  v_preview := left(
    coalesce(nullif(trim(v_post.caption), ''), '[Photo post]'),
    300
  );

  -- Mark linked reports (post reports + reports on its comments) as removed
  -- and detach FKs so the moderation audit trail survives the post cascade.
  update public.community_reports r
  set
    status = 'removed',
    target_preview = case
      when char_length(trim(coalesce(r.target_preview, ''))) > 0
        then r.target_preview
      else v_preview
    end,
    post_id = null,
    comment_id = null
  where r.post_id = v_post.id
     or r.comment_id in (
       select mc.id
       from public.memory_comments mc
       where mc.post_id = v_post.id
     );

  delete from public.memory_posts
  where id = v_post.id;

  return v_post.photo_path;
end;
$$;

revoke all on function public.developer_delete_community_post(uuid) from public, anon;
grant execute on function public.developer_delete_community_post(uuid) to authenticated;

-- RPC 2: Developer-only Mod Delete for comments on public Community posts
create or replace function public.developer_delete_community_comment(
  p_comment_id uuid
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_comment public.memory_comments;
  v_preview text;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  if not public.is_app_developer() then
    raise exception 'FORBIDDEN';
  end if;

  select mc.*
  into v_comment
  from public.memory_comments mc
  join public.memory_posts mp on mp.id = mc.post_id
  where mc.id = p_comment_id
    and mp.visibility = 'public'
  for update of mc;

  if not found then
    raise exception 'COMMENT_NOT_FOUND';
  end if;

  v_preview := left(trim(coalesce(v_comment.body, '')), 300);

  update public.community_reports r
  set
    status = 'removed',
    target_preview = case
      when char_length(trim(coalesce(r.target_preview, ''))) > 0
        then r.target_preview
      else v_preview
    end,
    comment_id = null
  where r.comment_id = v_comment.id
     or r.comment_id in (
       select child.id
       from public.memory_comments child
       where child.parent_comment_id = v_comment.id
     );

  delete from public.memory_comments
  where id = v_comment.id;

  return true;
end;
$$;

revoke all on function public.developer_delete_community_comment(uuid) from public, anon;
grant execute on function public.developer_delete_community_comment(uuid) to authenticated;

-- RPC 3: Developer-only listing of Community reports with reporter + preview
create or replace function public.list_developer_community_reports(
  p_status text default null
)
returns table (
  id uuid,
  reporter_id uuid,
  reporter_nickname text,
  reporter_avatar_url text,
  target_type text,
  post_id uuid,
  comment_id uuid,
  reason text,
  details text,
  status text,
  created_at timestamptz,
  target_preview text,
  target_author_id uuid,
  target_author_nickname text,
  target_exists boolean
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
    r.id,
    r.reporter_id,
    rp.nickname as reporter_nickname,
    rp.avatar_url as reporter_avatar_url,
    r.target_type,
    coalesce(r.post_id, mc.post_id) as post_id,
    r.comment_id,
    r.reason,
    r.details,
    r.status,
    r.created_at,
    left(
      coalesce(
        case
          when r.target_type = 'comment' then nullif(trim(mc.body), '')
          else nullif(trim(mp.caption), '')
        end,
        nullif(trim(r.target_preview), ''),
        case
          when r.target_type = 'post' and mp.id is not null then '[Photo post]'
          else '[Removed content]'
        end
      ),
      300
    ) as target_preview,
    case
      when r.target_type = 'comment' then mc.author_id
      else mp.author_id
    end as target_author_id,
    ap.nickname as target_author_nickname,
    case
      when r.target_type = 'comment' then (mc.id is not null)
      else (mp.id is not null)
    end as target_exists
  from public.community_reports r
  left join public.profiles rp on rp.id = r.reporter_id
  left join public.memory_comments mc on mc.id = r.comment_id
  left join public.memory_posts mp on mp.id = coalesce(r.post_id, mc.post_id)
  left join public.profiles ap
    on ap.id = case
      when r.target_type = 'comment' then mc.author_id
      else mp.author_id
    end
  where p_status is null or r.status = p_status
  order by r.created_at desc
  limit 200;
end;
$$;

revoke all on function public.list_developer_community_reports(text) from public, anon;
grant execute on function public.list_developer_community_reports(text) to authenticated;

-- -----------------------------------------------------------------------------
-- 2. Hide Until Monthsary Day (`monthsary_items` Server-Enforced Masking)
-- -----------------------------------------------------------------------------

alter table public.monthsary_items
  add column if not exists is_hidden_until_day boolean not null default false,
  add column if not exists revealed_early_at timestamptz;

-- Tighten direct RLS on `monthsary_items` so locked partner surprises can never
-- leak through direct PostgREST queries or Realtime row broadcasts.
drop policy if exists "monthsary_items_select_couple" on public.monthsary_items;
create policy "monthsary_items_select_couple"
  on public.monthsary_items
  for select
  to authenticated
  using (
    couple_id = (select public.current_user_couple_id())
    and (
      is_hidden_until_day = false
      or revealed_early_at is not null
      or created_by = (select auth.uid())
      or exists (
        select 1
        from public.monthsary_entries e
        where e.id = monthsary_items.entry_id
          and current_date >= e.target_date
      )
    )
  );

drop policy if exists "monthsary_items_update_couple" on public.monthsary_items;
create policy "monthsary_items_update_couple"
  on public.monthsary_items
  for update
  to authenticated
  using (
    couple_id = (select public.current_user_couple_id())
    and (
      is_hidden_until_day = false
      or revealed_early_at is not null
      or created_by = (select auth.uid())
      or exists (
        select 1
        from public.monthsary_entries e
        where e.id = monthsary_items.entry_id
          and current_date >= e.target_date
      )
    )
  )
  with check (
    couple_id = (select public.current_user_couple_id())
  );

drop policy if exists "monthsary_items_delete_couple" on public.monthsary_items;
create policy "monthsary_items_delete_couple"
  on public.monthsary_items
  for delete
  to authenticated
  using (
    couple_id = (select public.current_user_couple_id())
    and (
      is_hidden_until_day = false
      or revealed_early_at is not null
      or created_by = (select auth.uid())
      or exists (
        select 1
        from public.monthsary_entries e
        where e.id = monthsary_items.entry_id
          and current_date >= e.target_date
      )
    )
  );

-- RPC: Server-enforced item listing that masks locked partner surprises.
-- Pass a specific `p_entry_id` for one Monthsary entry, or NULL for all entries
-- belonging to the caller's active couple.
create or replace function public.get_monthsary_items_for_entry(
  p_entry_id uuid default null
)
returns table (
  id uuid,
  entry_id uuid,
  couple_id uuid,
  item_type text,
  title text,
  url text,
  storage_path text,
  note text,
  is_done boolean,
  created_by uuid,
  created_at timestamptz,
  is_hidden_until_day boolean,
  revealed_early_at timestamptz,
  is_locked_surprise boolean,
  unlock_date date,
  creator_nickname text
)
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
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
    mi.id,
    mi.entry_id,
    mi.couple_id,
    mi.item_type,
    case
      when (
        mi.is_hidden_until_day = true
        and mi.revealed_early_at is null
        and mi.created_by <> v_uid
        and (current_date < me.target_date)
      ) then 'Surprise Gift 🎁'
      else mi.title
    end as title,
    case
      when (
        mi.is_hidden_until_day = true
        and mi.revealed_early_at is null
        and mi.created_by <> v_uid
        and (current_date < me.target_date)
      ) then null
      else mi.url
    end as url,
    case
      when (
        mi.is_hidden_until_day = true
        and mi.revealed_early_at is null
        and mi.created_by <> v_uid
        and (current_date < me.target_date)
      ) then null
      else mi.storage_path
    end as storage_path,
    case
      when (
        mi.is_hidden_until_day = true
        and mi.revealed_early_at is null
        and mi.created_by <> v_uid
        and (current_date < me.target_date)
      ) then null
      else mi.note
    end as note,
    mi.is_done,
    mi.created_by,
    mi.created_at,
    mi.is_hidden_until_day,
    mi.revealed_early_at,
    (
      mi.is_hidden_until_day = true
      and mi.revealed_early_at is null
      and mi.created_by <> v_uid
      and (current_date < me.target_date)
    ) as is_locked_surprise,
    me.target_date as unlock_date,
    coalesce(nullif(trim(p.nickname), ''), 'Your partner') as creator_nickname
  from public.monthsary_items mi
  join public.monthsary_entries me on me.id = mi.entry_id
  left join public.profiles p on p.id = mi.created_by
  where mi.couple_id = v_couple_id
    and me.couple_id = v_couple_id
    and (p_entry_id is null or mi.entry_id = p_entry_id)
  order by mi.created_at desc;
end;
$$;

revoke all on function public.get_monthsary_items_for_entry(uuid) from public, anon;
grant execute on function public.get_monthsary_items_for_entry(uuid) to authenticated;

-- RPC: Reveal a hidden Monthsary surprise early (strictly item creator only)
create or replace function public.reveal_monthsary_item_early(
  p_item_id uuid
)
returns public.monthsary_items
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_item public.monthsary_items;
  v_updated public.monthsary_items;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  select *
  into v_item
  from public.monthsary_items
  where id = p_item_id
    and couple_id = v_couple_id
  for update;

  if not found then
    raise exception 'ITEM_NOT_FOUND';
  end if;

  if v_item.created_by <> v_uid then
    raise exception 'FORBIDDEN';
  end if;

  update public.monthsary_items
  set revealed_early_at = coalesce(revealed_early_at, now())
  where id = v_item.id
  returning * into v_updated;

  return v_updated;
end;
$$;

revoke all on function public.reveal_monthsary_item_early(uuid) from public, anon;
grant execute on function public.reveal_monthsary_item_early(uuid) to authenticated;

-- -----------------------------------------------------------------------------
-- 3. 6-Theme DB Sync (`profiles.theme_id`)
-- -----------------------------------------------------------------------------

alter table public.profiles
  drop constraint if exists profiles_theme_id_check;

alter table public.profiles
  add constraint profiles_theme_id_check
  check (
    theme_id in (
      'strawberry_milk',
      'matcha_cream',
      'midnight_lavender',
      'warm_peach',
      'sky_blueberry',
      'butter_honey'
    )
  );

-- -----------------------------------------------------------------------------
-- 4. Clean Account Deletion Helper (`delete_my_account_data`)
-- -----------------------------------------------------------------------------

create or replace function public.delete_my_account_data()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple public.couples;
  v_had_couple boolean := false;
  v_auth_deleted boolean := false;
  v_now timestamptz := now();
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  -- Lock caller's profile row if present.
  perform 1
  from public.profiles
  where id = v_uid
  for update;

  -- Safely unlink and clean up any active couple space so the partner's
  -- profile is left cleanly unpaired (couple_id = null, no dangling couple row).
  select *
  into v_couple
  from public.couples
  where partner_a_id = v_uid or partner_b_id = v_uid
  for update;

  if found then
    v_had_couple := true;

    update public.profiles
    set
      couple_id = null,
      updated_at = v_now
    where id = v_couple.partner_a_id
       or (v_couple.partner_b_id is not null and id = v_couple.partner_b_id);

    delete from public.couples
    where id = v_couple.id;
  end if;

  -- Delete caller's profile row (cascades remaining user-linked private rows
  -- such as feedback, reports, comments, and reactions).
  delete from public.profiles
  where id = v_uid;

  -- Remove the auth.users record too when privileges permit so the account
  -- is fully self-deleted without leaving an orphaned login.
  begin
    delete from auth.users
    where id = v_uid;
    v_auth_deleted := true;
  exception when insufficient_privilege then
    v_auth_deleted := false;
  end;

  return jsonb_build_object(
    'ok', true,
    'unlinked_couple', v_had_couple,
    'auth_deleted', v_auth_deleted
  );
end;
$$;

revoke all on function public.delete_my_account_data() from public, anon;
grant execute on function public.delete_my_account_data() to authenticated;

-- -----------------------------------------------------------------------------
-- 5. Realtime Publication & REPLICA IDENTITY FULL
-- -----------------------------------------------------------------------------

alter table public.community_reports replica identity full;

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    if not exists (
      select 1
      from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'community_reports'
    ) then
      alter publication supabase_realtime add table public.community_reports;
    end if;
  end if;
end;
$$;
