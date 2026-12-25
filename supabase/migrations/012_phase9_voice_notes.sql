-- =============================================================================
-- Peachytwo Dearly — Phase 9 (v0.10.0 Part 3):
--   1. Allow audio MIME types in `dearly-media` bucket
--   2. Couple-locked Storage RLS for `voice/{couple_id}/...`
--   3. Extend `couple_messages` with `audio_path` & `audio_duration_ms`
--   4. Update chat notification trigger for Voice Notes
-- Migration: 012_phase9_voice_notes.sql
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Bucket MIME Types (`dearly-media`: images + lightweight voice note audio)
-- -----------------------------------------------------------------------------

update storage.buckets
set allowed_mime_types = array[
  'image/jpeg',
  'image/png',
  'image/webp',
  'audio/mp4',
  'audio/m4a',
  'audio/aac',
  'audio/mpeg',
  'audio/webm'
]
where id = 'dearly-media';

-- -----------------------------------------------------------------------------
-- 2. Storage RLS Updates (`dearly-media`: + voice/{couple_id}/...)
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
          'voice',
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
          'voice',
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
          'voice',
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
          'voice',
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
          'voice',
          'goals',
          'capsules',
          'doodles'
        )
        and (storage.foldername(name))[2] = (select public.current_user_couple_id())::text
      )
    )
  );

-- -----------------------------------------------------------------------------
-- 3. Extend `couple_messages` with Voice Note Columns & Check Constraints
-- -----------------------------------------------------------------------------

alter table public.couple_messages
  add column if not exists audio_path text
    check (audio_path is null or char_length(audio_path) <= 500),
  add column if not exists audio_duration_ms integer
    check (
      audio_duration_ms is null
      or audio_duration_ms between 500 and 65000
    );

alter table public.couple_messages
  drop constraint if exists couple_messages_content_required;

alter table public.couple_messages
  add constraint couple_messages_content_required check (
    length(trim(body)) > 0
    or photo_path is not null
    or audio_path is not null
    or shared_post_id is not null
  );

-- -----------------------------------------------------------------------------
-- 4. Update Chat Notification Trigger for Voice Notes
-- -----------------------------------------------------------------------------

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
    when new.audio_path is not null then 'Sent you a voice note 🎙️'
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

revoke all on function public.notify_partner_on_chat_message() from public, anon, authenticated;
