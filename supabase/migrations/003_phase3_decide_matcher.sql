-- =============================================================================
-- Peachytwo Dearly — Phase 3: Date & Food Matcher (Decide Tab)
-- Migration: 003_phase3_decide_matcher.sql
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Tables
-- -----------------------------------------------------------------------------

-- a) Swipeable Idea Cards (Food, Movies/Shows, Date Nights)
create table if not exists public.decide_cards (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  category text not null
    check (category in ('food', 'movie', 'date')),
  title text not null
    check (char_length(trim(title)) between 1 and 80),
  subtitle text
    check (subtitle is null or char_length(subtitle) <= 140),
  emoji text not null default '✨'
    check (char_length(trim(emoji)) between 1 and 16),
  vibe_tag text
    check (vibe_tag is null or char_length(trim(vibe_tag)) <= 32),
  is_preset boolean not null default false,
  is_archived boolean not null default false,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

create index if not exists idx_decide_cards_couple_active
  on public.decide_cards (couple_id, is_archived, created_at desc);

create index if not exists idx_decide_cards_created_by
  on public.decide_cards (created_by)
  where created_by is not null;

-- b) Per-Partner Swipes (1 swipe per card per user)
create table if not exists public.decide_swipes (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  card_id uuid not null references public.decide_cards(id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  liked boolean not null,
  swiped_at timestamptz not null default now(),
  constraint decide_swipes_card_user_unique unique (card_id, user_id)
);

create index if not exists idx_decide_swipes_couple_user
  on public.decide_swipes (couple_id, user_id, swiped_at desc);

create index if not exists idx_decide_swipes_card_liked
  on public.decide_swipes (card_id, liked);

create index if not exists idx_decide_swipes_user_id
  on public.decide_swipes (user_id);

-- c) Mutual Matches (both partners swiped right)
create table if not exists public.decide_matches (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  card_id uuid not null references public.decide_cards(id) on delete cascade,
  matched_at timestamptz not null default now(),
  is_completed boolean not null default false,
  completed_at timestamptz,
  constraint decide_matches_couple_card_unique unique (couple_id, card_id)
);

create index if not exists idx_decide_matches_couple_state
  on public.decide_matches (couple_id, is_completed, matched_at desc);

create index if not exists idx_decide_matches_card_id
  on public.decide_matches (card_id);

-- -----------------------------------------------------------------------------
-- 2. Grants & Row-Level Security (Strict 1-Partner Couple Isolation)
-- -----------------------------------------------------------------------------

alter table public.decide_cards enable row level security;
alter table public.decide_swipes enable row level security;
alter table public.decide_matches enable row level security;

-- decide_cards grants
revoke all on public.decide_cards from anon, authenticated;
grant select, insert, delete on public.decide_cards to authenticated;
grant update (category, title, subtitle, emoji, vibe_tag, is_archived)
  on public.decide_cards to authenticated;

-- decide_swipes grants
revoke all on public.decide_swipes from anon, authenticated;
grant select, insert, update, delete on public.decide_swipes to authenticated;

-- decide_matches grants (inserts are performed atomically via record_decide_swipe)
revoke all on public.decide_matches from anon, authenticated;
grant select, delete on public.decide_matches to authenticated;
grant update (is_completed, completed_at)
  on public.decide_matches to authenticated;

-- decide_cards policies
drop policy if exists "decide_cards_select_couple" on public.decide_cards;
create policy "decide_cards_select_couple"
  on public.decide_cards
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

drop policy if exists "decide_cards_insert_couple" on public.decide_cards;
create policy "decide_cards_insert_couple"
  on public.decide_cards
  for insert
  to authenticated
  with check (
    couple_id = (select public.current_user_couple_id())
    and created_by = (select auth.uid())
    and is_preset = false
  );

drop policy if exists "decide_cards_update_couple" on public.decide_cards;
create policy "decide_cards_update_couple"
  on public.decide_cards
  for update
  to authenticated
  using (couple_id = (select public.current_user_couple_id()))
  with check (couple_id = (select public.current_user_couple_id()));

drop policy if exists "decide_cards_delete_couple" on public.decide_cards;
create policy "decide_cards_delete_couple"
  on public.decide_cards
  for delete
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

-- decide_swipes policies (read within couple; write strictly own swipes)
drop policy if exists "decide_swipes_select_couple" on public.decide_swipes;
create policy "decide_swipes_select_couple"
  on public.decide_swipes
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

drop policy if exists "decide_swipes_insert_own" on public.decide_swipes;
create policy "decide_swipes_insert_own"
  on public.decide_swipes
  for insert
  to authenticated
  with check (
    couple_id = (select public.current_user_couple_id())
    and user_id = (select auth.uid())
  );

drop policy if exists "decide_swipes_update_own" on public.decide_swipes;
create policy "decide_swipes_update_own"
  on public.decide_swipes
  for update
  to authenticated
  using (
    couple_id = (select public.current_user_couple_id())
    and user_id = (select auth.uid())
  )
  with check (
    couple_id = (select public.current_user_couple_id())
    and user_id = (select auth.uid())
  );

drop policy if exists "decide_swipes_delete_own" on public.decide_swipes;
create policy "decide_swipes_delete_own"
  on public.decide_swipes
  for delete
  to authenticated
  using (
    couple_id = (select public.current_user_couple_id())
    and user_id = (select auth.uid())
  );

-- decide_matches policies
drop policy if exists "decide_matches_select_couple" on public.decide_matches;
create policy "decide_matches_select_couple"
  on public.decide_matches
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

drop policy if exists "decide_matches_update_couple" on public.decide_matches;
create policy "decide_matches_update_couple"
  on public.decide_matches
  for update
  to authenticated
  using (couple_id = (select public.current_user_couple_id()))
  with check (couple_id = (select public.current_user_couple_id()));

drop policy if exists "decide_matches_delete_couple" on public.decide_matches;
create policy "decide_matches_delete_couple"
  on public.decide_matches
  for delete
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

-- -----------------------------------------------------------------------------
-- 3. Atomic RPCs (SECURITY DEFINER)
-- -----------------------------------------------------------------------------

-- 1) Idempotent starter pack seeder (18 cards: 6 Food, 6 Movies/Shows, 6 Date Nights)
create or replace function public.seed_decide_starter_pack()
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_inserted integer := 0;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  -- Serialize concurrent first-visit seeds from both partners.
  perform 1
  from public.couples
  where id = v_couple_id
  for update;

  if exists (
    select 1
    from public.decide_cards
    where couple_id = v_couple_id
  ) then
    return 0;
  end if;

  insert into public.decide_cards (
    couple_id,
    category,
    title,
    subtitle,
    emoji,
    vibe_tag,
    is_preset,
    created_by
  )
  values
    -- Food (6)
    (v_couple_id, 'food', 'Ramen & Gyoza Night', 'Rich warm broth and crispy pan-fried dumplings', '🍜', 'Cozy', true, null),
    (v_couple_id, 'food', 'Homemade Pizza Party', 'Roll out dough, load favorite toppings, and bake together', '🍕', 'Budget', true, null),
    (v_couple_id, 'food', 'Sushi & Mochi Treat', 'Fresh salmon rolls finished with strawberry mochi', '🍣', 'Fancy', true, null),
    (v_couple_id, 'food', 'Taco & Nacho Fiesta', 'Crunchy street tacos with extra guac and lime', '🌮', 'Quick', true, null),
    (v_couple_id, 'food', 'Boba & Pastry Café Hop', 'Iced brown sugar milk tea and flaky croissants', '🧋', 'Sweet', true, null),
    (v_couple_id, 'food', 'Late-Night Pancakes', 'Breakfast for dinner with berries and warm maple syrup', '🥞', 'Cozy', true, null),

    -- Movies & Shows (6)
    (v_couple_id, 'movie', 'Studio Ghibli Marathon', 'Soft blankets, warm tea, and hand-drawn magic', '✨', 'Cozy', true, null),
    (v_couple_id, 'movie', 'Rom-Com Throwback', 'A feel-good classic with extra buttery popcorn', '🍿', 'Sweet', true, null),
    (v_couple_id, 'movie', 'Whodunit Mystery Night', 'Pause halfway to lock in our suspect theories', '🕵️', 'Cozy', true, null),
    (v_couple_id, 'movie', 'Comfort Sitcom Binge', 'Three easy episodes of our favorite laughs', '📺', 'Quick', true, null),
    (v_couple_id, 'movie', 'Animated Feel-Good Feature', 'Guaranteed smiles and maybe a happy tear or two', '🎬', 'Sweet', true, null),
    (v_couple_id, 'movie', 'Mind-Bending Sci-Fi', 'A twisty thriller we can debrief for an hour after', '🌌', 'Adventure', true, null),

    -- Date Nights (6)
    (v_couple_id, 'date', 'Sunset Picnic in the Park', 'A cozy blanket, favorite snacks, and golden hour skies', '🧺', 'Budget', true, null),
    (v_couple_id, 'date', 'Arcade & Claw Machine Duel', 'Winner chooses dessert on the walk back', '🕹️', 'Adventure', true, null),
    (v_couple_id, 'date', 'Bookstore & Coffee Stroll', 'Pick out a surprise book recommendation for each other', '📚', 'Cozy', true, null),
    (v_couple_id, 'date', 'Stargazing & Playlist Drive', 'Take turns queuing nostalgic songs under the stars', '🌙', 'Sweet', true, null),
    (v_couple_id, 'date', 'Dress-Up Dinner Out', 'Fancy outfits, candlelit table, and a mini toast', '🕯️', 'Fancy', true, null),
    (v_couple_id, 'date', 'DIY Paint & Sip at Home', 'Swap canvases every ten minutes for chaotic art', '🎨', 'Budget', true, null);

  get diagnostics v_inserted = row_count;
  return v_inserted;
end;
$$;

-- 2) Atomic swipe recorder & mutual match detector
create or replace function public.record_decide_swipe(
  p_card_id uuid,
  p_liked boolean
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_card_couple_id uuid;
  v_partner_liked boolean := false;
  v_match_id uuid;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  if p_card_id is null or p_liked is null then
    raise exception 'INVALID_SWIPE_INPUT';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  -- Lock the card row to serialize concurrent partner swipes on the same card.
  select couple_id
  into v_card_couple_id
  from public.decide_cards
  where id = p_card_id
  for update;

  if not found or v_card_couple_id <> v_couple_id then
    raise exception 'CARD_NOT_FOUND';
  end if;

  insert into public.decide_swipes (
    couple_id,
    card_id,
    user_id,
    liked,
    swiped_at
  )
  values (
    v_couple_id,
    p_card_id,
    v_uid,
    p_liked,
    now()
  )
  on conflict (card_id, user_id)
  do update set
    liked = excluded.liked,
    swiped_at = now();

  if p_liked then
    select exists (
      select 1
      from public.decide_swipes s
      where s.couple_id = v_couple_id
        and s.card_id = p_card_id
        and s.user_id <> v_uid
        and s.liked = true
    )
    into v_partner_liked;

    if v_partner_liked then
      insert into public.decide_matches (
        couple_id,
        card_id,
        matched_at
      )
      values (
        v_couple_id,
        p_card_id,
        now()
      )
      on conflict (couple_id, card_id) do nothing
      returning id into v_match_id;

      if v_match_id is null then
        select m.id
        into v_match_id
        from public.decide_matches m
        where m.couple_id = v_couple_id
          and m.card_id = p_card_id;
      end if;

      return jsonb_build_object(
        'matched', true,
        'match_id', v_match_id
      );
    end if;
  end if;

  return jsonb_build_object(
    'matched', false,
    'match_id', null
  );
end;
$$;

revoke all on function public.seed_decide_starter_pack() from public, anon;
grant execute on function public.seed_decide_starter_pack() to authenticated;

revoke all on function public.record_decide_swipe(uuid, boolean) from public, anon;
grant execute on function public.record_decide_swipe(uuid, boolean) to authenticated;

-- -----------------------------------------------------------------------------
-- 4. Realtime Publication & Replica Identity
-- -----------------------------------------------------------------------------

alter table public.decide_cards replica identity full;
alter table public.decide_swipes replica identity full;
alter table public.decide_matches replica identity full;

do $$
declare
  v_table text;
begin
  if exists (
    select 1 from pg_publication where pubname = 'supabase_realtime'
  ) then
    foreach v_table in array array[
      'decide_cards',
      'decide_swipes',
      'decide_matches'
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
