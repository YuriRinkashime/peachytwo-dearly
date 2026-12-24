-- =============================================================================
-- Peachytwo Dearly — Phase 8 (v0.9.0 Part 2): Play Together Overhaul
--   1. This or That — 2-Hour Sync Drop (`this_or_that_bank`,
--      `couple_tot_sessions`, `couple_tot_answers`, RPCs + anti-peeking RLS)
--   2. Finish My Sentence — 2-Hour Co-op Drop (`sentence_prompt_bank`,
--      `couple_sentence_rounds`, `couple_sentence_answers`, RPCs + anti-peeking)
--   3. Most Likely Polish (`likely_prompt_bank` 65 prompts + 1-hour preset drop
--      cooldown after 3 preset rounds in an hour)
--   4. REPLICA IDENTITY FULL & supabase_realtime publication
-- Migration: 009_phase8_play_overhaul.sql
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Shared 2-Hour UTC Window Slot Key Helper
-- -----------------------------------------------------------------------------

create or replace function public.utc_two_hour_slot_key(
  p_ts timestamptz default now()
)
returns text
language sql
stable
set search_path = public
as $$
  select to_char(p_ts at time zone 'utc', 'YYYY-MM-DD')
    || '-H'
    || lpad(((extract(hour from (p_ts at time zone 'utc'))::integer / 2) * 2)::text, 2, '0');
$$;

revoke all on function public.utc_two_hour_slot_key(timestamptz) from public, anon;
grant execute on function public.utc_two_hour_slot_key(timestamptz) to authenticated;

-- -----------------------------------------------------------------------------
-- 2. This or That — 2-Hour Sync Drop
-- -----------------------------------------------------------------------------

create table if not exists public.this_or_that_bank (
  id uuid primary key default gen_random_uuid(),
  option_a text not null
    check (char_length(trim(option_a)) between 1 and 80),
  option_b text not null
    check (char_length(trim(option_b)) between 1 and 80),
  emoji_a text not null default '🍓'
    check (char_length(trim(emoji_a)) between 1 and 16),
  emoji_b text not null default '🍑'
    check (char_length(trim(emoji_b)) between 1 and 16),
  category text not null
    check (category in ('cozy', 'food', 'travel', 'chaotic', 'date_night')),
  created_at timestamptz not null default now(),
  constraint this_or_that_bank_pair_unique unique (option_a, option_b)
);

create index if not exists idx_this_or_that_bank_category
  on public.this_or_that_bank (category);

create table if not exists public.couple_tot_sessions (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  slot_key text not null
    check (char_length(trim(slot_key)) between 1 and 32),
  prompt_ids uuid[] not null
    check (cardinality(prompt_ids) = 5),
  partner_a_completed_at timestamptz,
  partner_b_completed_at timestamptz,
  both_completed_at timestamptz,
  created_at timestamptz not null default now(),
  constraint couple_tot_sessions_couple_slot_unique unique (couple_id, slot_key)
);

create index if not exists idx_couple_tot_sessions_couple_created
  on public.couple_tot_sessions (couple_id, created_at desc);

create table if not exists public.couple_tot_answers (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.couple_tot_sessions(id) on delete cascade,
  couple_id uuid not null references public.couples(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  answers jsonb not null
    check (jsonb_typeof(answers) = 'object'),
  created_at timestamptz not null default now(),
  constraint couple_tot_answers_session_user_unique unique (session_id, user_id)
);

create index if not exists idx_couple_tot_answers_couple_created
  on public.couple_tot_answers (couple_id, created_at desc);

create index if not exists idx_couple_tot_answers_user_id
  on public.couple_tot_answers (user_id);

-- Seed 65 lively, funny, romantic & cozy This or That pairs (13 per category)
insert into public.this_or_that_bank (option_a, option_b, emoji_a, emoji_b, category)
values
  -- Cozy (13)
  ('Rainy day blanket fort', 'Sunny park picnic', '🌧️', '☀️', 'cozy'),
  ('Early bird cuddles', 'Late-night deep talks', '🌅', '🌙', 'cozy'),
  ('Matching oversized hoodies', 'Matching fuzzy socks', '🧥', '🧦', 'cozy'),
  ('Warm fairy lights', 'Scented candle glow', '✨', '🕯️', 'cozy'),
  ('Reading side by side', 'Napping side by side', '📖', '😴', 'cozy'),
  ('Adopt a sleepy cat', 'Adopt a goofy puppy', '🐱', '🐶', 'cozy'),
  ('Hot cocoa with marshmallows', 'Warm honey chamomile tea', '☕', '🍵', 'cozy'),
  ('Slow Sunday pancakes', 'Lazy Sunday brunch in bed', '🥞', '🛏️', 'cozy'),
  ('Handwritten love letters', 'Surprise sweet voice notes', '💌', '🎙️', 'cozy'),
  ('Cozy cabin fireplace', 'Ocean-view balcony breeze', '🪵', '🌊', 'cozy'),
  ('Lo-fi beats while cooking', 'Throwback sing-along playlist', '🎧', '🎤', 'cozy'),
  ('Stargazing on a rooftop', 'Watching rain hit the window', '🌠', '☔', 'cozy'),
  ('Forehead kisses', 'Bear hugs from behind', '💋', '🧸', 'cozy'),

  -- Food (13)
  ('Midnight ramen run', 'Midnight ice cream run', '🍜', '🍦', 'food'),
  ('Iced matcha latte', 'Brown sugar boba tea', '🍵', '🧋', 'food'),
  ('Sweet strawberry waffles', 'Savory crispy hashbrowns', '🧇', '🥔', 'food'),
  ('Korean BBQ feast', 'All-you-can-eat sushi boat', '🥩', '🍣', 'food'),
  ('Extra spicy noodles', 'Cheesy creamy pasta', '🌶️', '🍝', 'food'),
  ('Crispy fries with dips', 'Garlic cheesy breadsticks', '🍟', '🥖', 'food'),
  ('Bake cookies from scratch', 'Order a fancy pastry box', '🍪', '🥐', 'food'),
  ('Fresh mango sticky rice', 'Warm molten lava cake', '🥭', '🍫', 'food'),
  ('Street food night market', 'Hidden cozy café', '🍢', '☕', 'food'),
  ('Dim sum basket marathon', 'Taco truck taste test', '🥟', '🌮', 'food'),
  ('Share one giant dessert', 'Order two and swap bites', '🍰', '🥄', 'food'),
  ('Homemade hotpot night', 'DIY pizza night', '🍲', '🍕', 'food'),
  ('Iced coffee all year round', 'Steaming hot coffee only', '🧊', '♨️', 'food'),

  -- Travel (13)
  ('Window seat cloud-watching', 'Aisle seat snack-runner', '🪟', '🛫', 'travel'),
  ('Spontaneous road trip', 'Carefully planned itinerary', '🚗', '🗺️', 'travel'),
  ('Tokyo neon alleyways', 'Swiss snowy mountain train', '🗼', '🏔️', 'travel'),
  ('Beach sunset hammocks', 'Autumn forest hiking trail', '🏖️', '🍁', 'travel'),
  ('Boutique ryokan stay', 'Treehouse glass cabin', '🏯', '🌲', 'travel'),
  ('Carry-on minimalist', 'Three outfits per day packer', '🎒', '🧳', 'travel'),
  ('Explore hidden cafés', 'Hit every iconic landmark', '🥐', '📸', 'travel'),
  ('Scenic coastal train ride', 'Island-hopping ferry boat', '🚂', '⛴️', 'travel'),
  ('Sunrise hot air balloon', 'Midnight city skyline view', '🎈', '🌃', 'travel'),
  ('Theme park rollercoasters', 'Botanical garden & aquarium', '🎢', '🐠', 'travel'),
  ('Get lost without a map', 'Color-coded spreadsheet trip', '🧭', '📋', 'travel'),
  ('Collect fridge magnets', 'Collect instant film photos', '🧲', '🎞️', 'travel'),
  ('Tropical island escape', 'Winter wonderland getaway', '🌴', '❄️', 'travel'),

  -- Chaotic (13)
  ('Start a 2 AM kitchen concert', 'Start a 2 AM room makeover', '🎤', '🛋️', 'chaotic'),
  ('Fight 100 duck-sized horses', 'Fight 1 horse-sized duck', '🦆', '🐴', 'chaotic'),
  ('Speak only in movie quotes', 'Speak only in song lyrics', '🎬', '🎵', 'chaotic'),
  ('Survive a zombie apocalypse', 'Survive a deserted island', '🧟', '🏝️', 'chaotic'),
  ('Have telepathy with each other', 'Have teleportation together', '🧠', '⚡', 'chaotic'),
  ('Always arrive 30 mins early', 'Always sprint at the last second', '⏰', '🏃', 'chaotic'),
  ('Accidentally adopt 5 ducks', 'Accidentally start a sourdough cult', '🐥', '🍞', 'chaotic'),
  ('Win a chaotic Mario Kart cup', 'Win a ruthless Monopoly night', '🏎️', '🎲', 'chaotic'),
  ('Only whisper for 24 hours', 'Only talk like pirates for 24h', '🤫', '🏴‍☠️', 'chaotic'),
  ('Swap phones for an hour', 'Swap wardrobes for a day', '📱', '👗', 'chaotic'),
  ('Mystery vending machine dinner', 'Blindfolded grocery challenge', '🎰', '🛒', 'chaotic'),
  ('Time travel to the dinosaurs', 'Rocket trip to the moon', '🦖', '🚀', 'chaotic'),
  ('Never lose your keys again', 'Never forget a name again', '🔑', '🏷️', 'chaotic'),

  -- Date Night (13)
  ('Arcade claw machine duel', 'Mini golf showdown', '🕹️', '⛳', 'date_night'),
  ('Candlelit home-cooked dinner', 'Dress-up rooftop restaurant', '🕯️', '🥂', 'date_night'),
  ('Studio Ghibli movie marathon', 'Cozy mystery thriller binge', '🎥', '🕵️', 'date_night'),
  ('Pottery wheel clay date', 'Paint-each-other portrait date', '🏺', '🎨', 'date_night'),
  ('Drive-in cinema under stars', 'Live acoustic music lounge', '🚗', '🎸', 'date_night'),
  ('Bookstore pick-for-each-other', 'Thrift store outfit challenge', '📚', '🛍️', 'date_night'),
  ('Late-night bowling alley', 'Roller skating rink date', '🎳', '🛼', 'date_night'),
  ('Sunset ferry & gelato', 'Night museum & espresso', '🍨', '🏛️', 'date_night'),
  ('Board game café tournament', 'Escape room duo mission', '♟️', '🔐', 'date_night'),
  ('DIY sushi rolling night', 'Fondue & strawberries night', '🍣', '🍓', 'date_night'),
  ('Karaoke private booth duet', 'Comedy club front row', '🎤', '😂', 'date_night'),
  ('Golden hour photo walk', 'Starlight bonfire & s''mores', '📷', '🔥', 'date_night'),
  ('Spa face masks & foot rubs', 'Slow dancing in the kitchen', '🧖', '💃', 'date_night')
on conflict (option_a, option_b) do nothing;

-- RLS & Grants for This or That
alter table public.this_or_that_bank enable row level security;
alter table public.couple_tot_sessions enable row level security;
alter table public.couple_tot_answers enable row level security;

revoke all on public.this_or_that_bank from anon, authenticated;
grant select on public.this_or_that_bank to authenticated;

revoke all on public.couple_tot_sessions from anon, authenticated;
grant select on public.couple_tot_sessions to authenticated;

revoke all on public.couple_tot_answers from anon, authenticated;
grant select on public.couple_tot_answers to authenticated;

drop policy if exists "this_or_that_bank_select_authenticated" on public.this_or_that_bank;
create policy "this_or_that_bank_select_authenticated"
  on public.this_or_that_bank
  for select
  to authenticated
  using ((select auth.uid()) is not null);

drop policy if exists "couple_tot_sessions_select_couple" on public.couple_tot_sessions;
create policy "couple_tot_sessions_select_couple"
  on public.couple_tot_sessions
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

drop policy if exists "couple_tot_answers_select_anti_peek" on public.couple_tot_answers;
create policy "couple_tot_answers_select_anti_peek"
  on public.couple_tot_answers
  for select
  to authenticated
  using (
    couple_id = (select public.current_user_couple_id())
    and (
      user_id = (select auth.uid())
      or exists (
        select 1
        from public.couple_tot_sessions s
        where s.id = couple_tot_answers.session_id
          and s.couple_id = couple_tot_answers.couple_id
          and s.both_completed_at is not null
      )
    )
  );

-- RPC: Get or create current 2-hour This or That session (5 fresh prompts)
create or replace function public.get_or_create_tot_session()
returns public.couple_tot_sessions
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_slot_key text := public.utc_two_hour_slot_key(now());
  v_existing public.couple_tot_sessions;
  v_prompt_ids uuid[];
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  -- Serialize concurrent first-open calls from both partners in the same 2h window.
  perform 1
  from public.couples
  where id = v_couple_id
  for update;

  select *
  into v_existing
  from public.couple_tot_sessions
  where couple_id = v_couple_id
    and slot_key = v_slot_key;

  if found then
    return v_existing;
  end if;

  select array_agg(picked.id)
  into v_prompt_ids
  from (
    select b.id
    from public.this_or_that_bank b
    order by
      (
        select max(s.created_at)
        from public.couple_tot_sessions s
        where s.couple_id = v_couple_id
          and b.id = any(s.prompt_ids)
      ) asc nulls first,
      random()
    limit 5
  ) picked;

  if v_prompt_ids is null or cardinality(v_prompt_ids) <> 5 then
    raise exception 'NOT_ENOUGH_TOT_PROMPTS';
  end if;

  insert into public.couple_tot_sessions (
    couple_id,
    slot_key,
    prompt_ids
  )
  values (
    v_couple_id,
    v_slot_key,
    v_prompt_ids
  )
  on conflict (couple_id, slot_key) do nothing;

  select *
  into v_existing
  from public.couple_tot_sessions
  where couple_id = v_couple_id
    and slot_key = v_slot_key;

  return v_existing;
end;
$$;

revoke all on function public.get_or_create_tot_session() from public, anon;
grant execute on function public.get_or_create_tot_session() to authenticated;

-- RPC: Submit all 5 This or That answers; unlock when both complete & award +1 Peach Treat
create or replace function public.submit_tot_answers(
  p_session_id uuid,
  p_answers jsonb
)
returns public.couple_tot_sessions
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_session public.couple_tot_sessions;
  v_partner_a_id uuid;
  v_partner_b_id uuid;
  v_pid uuid;
  v_choice text;
  v_clean_answers jsonb := '{}'::jsonb;
  v_was_both boolean;
  v_answer_count integer;
  v_now timestamptz := now();
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  if p_session_id is null or p_answers is null or jsonb_typeof(p_answers) <> 'object' then
    raise exception 'INVALID_TOT_ANSWERS';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  select *
  into v_session
  from public.couple_tot_sessions
  where id = p_session_id
  for update;

  if not found or v_session.couple_id <> v_couple_id then
    raise exception 'TOT_SESSION_NOT_FOUND';
  end if;

  select partner_a_id, partner_b_id
  into v_partner_a_id, v_partner_b_id
  from public.couples
  where id = v_couple_id;

  if v_uid <> v_partner_a_id and v_uid <> v_partner_b_id then
    raise exception 'NOT_COUPLE_MEMBER';
  end if;

  -- Validate every session prompt has a clean 'a' or 'b' pick.
  foreach v_pid in array v_session.prompt_ids loop
    v_choice := lower(trim(coalesce(p_answers ->> v_pid::text, '')));
    if v_choice not in ('a', 'b') then
      raise exception 'INVALID_TOT_ANSWERS';
    end if;
    v_clean_answers := v_clean_answers || jsonb_build_object(v_pid::text, v_choice);
  end loop;

  v_was_both := v_session.both_completed_at is not null;

  insert into public.couple_tot_answers (
    session_id,
    couple_id,
    user_id,
    answers
  )
  values (
    p_session_id,
    v_couple_id,
    v_uid,
    v_clean_answers
  )
  on conflict (session_id, user_id)
  do update set
    answers = excluded.answers;

  if v_uid = v_partner_a_id then
    v_session.partner_a_completed_at := coalesce(v_session.partner_a_completed_at, v_now);
  else
    v_session.partner_b_completed_at := coalesce(v_session.partner_b_completed_at, v_now);
  end if;

  select count(distinct user_id)
  into v_answer_count
  from public.couple_tot_answers
  where session_id = p_session_id
    and couple_id = v_couple_id;

  if v_answer_count >= 2 and v_session.both_completed_at is null then
    v_session.both_completed_at := v_now;
  end if;

  update public.couple_tot_sessions
  set
    partner_a_completed_at = v_session.partner_a_completed_at,
    partner_b_completed_at = v_session.partner_b_completed_at,
    both_completed_at = v_session.both_completed_at
  where id = v_session.id
  returning * into v_session;

  if not v_was_both and v_session.both_completed_at is not null then
    begin
      perform public.award_couple_treats(1, 'this_or_that');
    exception when others then
      null;
    end;
  end if;

  return v_session;
end;
$$;

revoke all on function public.submit_tot_answers(uuid, jsonb) from public, anon;
grant execute on function public.submit_tot_answers(uuid, jsonb) to authenticated;

-- -----------------------------------------------------------------------------
-- 3. Finish My Sentence — 2-Hour Co-op Drop
-- -----------------------------------------------------------------------------

create table if not exists public.sentence_prompt_bank (
  id uuid primary key default gen_random_uuid(),
  prompt_text text not null
    check (char_length(trim(prompt_text)) between 1 and 240),
  category text not null
    check (category in ('funny', 'sweet', 'adventure', 'cozy', 'future')),
  created_at timestamptz not null default now(),
  constraint sentence_prompt_bank_text_unique unique (prompt_text)
);

create index if not exists idx_sentence_prompt_bank_category
  on public.sentence_prompt_bank (category);

create table if not exists public.couple_sentence_rounds (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  slot_key text not null
    check (char_length(trim(slot_key)) between 1 and 32),
  prompt_id uuid not null references public.sentence_prompt_bank(id),
  partner_a_answered_at timestamptz,
  partner_b_answered_at timestamptz,
  both_answered_at timestamptz,
  created_at timestamptz not null default now(),
  constraint couple_sentence_rounds_couple_slot_unique unique (couple_id, slot_key)
);

create index if not exists idx_couple_sentence_rounds_couple_created
  on public.couple_sentence_rounds (couple_id, created_at desc);

create index if not exists idx_couple_sentence_rounds_prompt_id
  on public.couple_sentence_rounds (prompt_id);

create table if not exists public.couple_sentence_answers (
  id uuid primary key default gen_random_uuid(),
  round_id uuid not null references public.couple_sentence_rounds(id) on delete cascade,
  couple_id uuid not null references public.couples(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  answer_text text not null
    check (char_length(trim(answer_text)) between 1 and 280),
  created_at timestamptz not null default now(),
  constraint couple_sentence_answers_round_user_unique unique (round_id, user_id)
);

create index if not exists idx_couple_sentence_answers_couple_created
  on public.couple_sentence_answers (couple_id, created_at desc);

create index if not exists idx_couple_sentence_answers_user_id
  on public.couple_sentence_answers (user_id);

-- Seed 45 playful, sweet, cozy & adventurous incomplete sentences
insert into public.sentence_prompt_bank (prompt_text, category)
values
  -- Funny (9)
  ('The funniest thing we''ve ever done together is...', 'funny'),
  ('If our relationship had a chaotic warning label, it would say...', 'funny'),
  ('The one snack neither of us can ever share fairly is...', 'funny'),
  ('Our shared brain cell works hardest when we''re trying to...', 'funny'),
  ('If we were contestants on a cooking show, we''d immediately...', 'funny'),
  ('The pettiest debate we will playfully argue about forever is...', 'funny'),
  ('You can always tell I''m hungry because I start to...', 'funny'),
  ('If a movie were made about our last weekend, the title would be...', 'funny'),
  ('The silliest habit we''ve accidentally copied from each other is...', 'funny'),

  -- Sweet (9)
  ('My favorite tiny thing about the way you smile is...', 'sweet'),
  ('I always feel extra loved whenever you...', 'sweet'),
  ('If I could replay one ordinary moment with you forever, it would be...', 'sweet'),
  ('Something you do without realizing how cute it is...', 'sweet'),
  ('The compliment I never get tired of giving you is...', 'sweet'),
  ('Whenever I think about how lucky I am to have you, I remember...', 'sweet'),
  ('My favorite way to cheer you up after a long day is...', 'sweet'),
  ('If I could write you a tiny sticky note for tomorrow morning, it''d say...', 'sweet'),
  ('The moment I knew we were something truly special was...', 'sweet'),

  -- Adventure (9)
  ('If we had a free plane ticket tomorrow, we''d...', 'adventure'),
  ('Our ultimate dream road trip must include a stop for...', 'adventure'),
  ('If we won a surprise weekend with zero chores, we''d spend it...', 'adventure'),
  ('One slightly wild bucket-list thing I want to try with you is...', 'adventure'),
  ('If we got snowed in together in a cozy mountain cabin, we''d...', 'adventure'),
  ('The very first street food we''d hunt down in a new city is...', 'adventure'),
  ('If we had a time machine for one date night, we''d visit...', 'adventure'),
  ('The spontaneous midnight outing I''d never say no to with you is...', 'adventure'),
  ('If we rented a tiny cottage by the sea for a week, our daily ritual would be...', 'adventure'),

  -- Cozy (9)
  ('Our ideal rainy Sunday afternoon looks like...', 'cozy'),
  ('The comfort meal that instantly tastes like a hug to us is...', 'cozy'),
  ('Nothing beats the feeling of curling up together while...', 'cozy'),
  ('If we opened a cozy little bakery together, our bestseller would be...', 'cozy'),
  ('My favorite sound when we''re just hanging out together is...', 'cozy'),
  ('The coziest gift we could ever give each other is...', 'cozy'),
  ('On nights when we''re both exhausted, my favorite thing to do with you is...', 'cozy'),
  ('If we built the ultimate blanket fort, the #1 house rule would be...', 'cozy'),
  ('Our signature cozy tradition every winter should be...', 'cozy'),

  -- Future (9)
  ('Five years from now, I hope we''re still laughing about...', 'future'),
  ('One little thing I cannot wait to celebrate with you someday is...', 'future'),
  ('In our dream home, the very first corner we''ll decorate is...', 'future'),
  ('When we''re cute and grey-haired on a porch, we''ll probably be...', 'future'),
  ('A new skill or hobby I''d love for us to be hilariously bad at together is...', 'future'),
  ('The next big milestone I''m secretly excited to hit with you is...', 'future'),
  ('If we adopted a pet tomorrow, we''d definitely name them...', 'future'),
  ('One promise I want to keep for us every single year is...', 'future'),
  ('Our future anniversary trip of a lifetime will take us to...', 'future')
on conflict (prompt_text) do nothing;

-- RLS & Grants for Finish My Sentence
alter table public.sentence_prompt_bank enable row level security;
alter table public.couple_sentence_rounds enable row level security;
alter table public.couple_sentence_answers enable row level security;

revoke all on public.sentence_prompt_bank from anon, authenticated;
grant select on public.sentence_prompt_bank to authenticated;

revoke all on public.couple_sentence_rounds from anon, authenticated;
grant select on public.couple_sentence_rounds to authenticated;

revoke all on public.couple_sentence_answers from anon, authenticated;
grant select on public.couple_sentence_answers to authenticated;

drop policy if exists "sentence_prompt_bank_select_authenticated" on public.sentence_prompt_bank;
create policy "sentence_prompt_bank_select_authenticated"
  on public.sentence_prompt_bank
  for select
  to authenticated
  using ((select auth.uid()) is not null);

drop policy if exists "couple_sentence_rounds_select_couple" on public.couple_sentence_rounds;
create policy "couple_sentence_rounds_select_couple"
  on public.couple_sentence_rounds
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

drop policy if exists "couple_sentence_answers_select_anti_peek" on public.couple_sentence_answers;
create policy "couple_sentence_answers_select_anti_peek"
  on public.couple_sentence_answers
  for select
  to authenticated
  using (
    couple_id = (select public.current_user_couple_id())
    and (
      user_id = (select auth.uid())
      or exists (
        select 1
        from public.couple_sentence_rounds r
        where r.id = couple_sentence_answers.round_id
          and r.couple_id = couple_sentence_answers.couple_id
          and r.both_answered_at is not null
      )
    )
  );

-- RPC: Get or create current 2-hour Finish My Sentence round
create or replace function public.get_or_create_sentence_round()
returns public.couple_sentence_rounds
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_slot_key text := public.utc_two_hour_slot_key(now());
  v_existing public.couple_sentence_rounds;
  v_prompt_id uuid;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  perform 1
  from public.couples
  where id = v_couple_id
  for update;

  select *
  into v_existing
  from public.couple_sentence_rounds
  where couple_id = v_couple_id
    and slot_key = v_slot_key;

  if found then
    return v_existing;
  end if;

  select b.id
  into v_prompt_id
  from public.sentence_prompt_bank b
  order by
    (
      select max(r.created_at)
      from public.couple_sentence_rounds r
      where r.couple_id = v_couple_id
        and r.prompt_id = b.id
    ) asc nulls first,
    random()
  limit 1;

  if v_prompt_id is null then
    raise exception 'NO_SENTENCE_PROMPTS_AVAILABLE';
  end if;

  insert into public.couple_sentence_rounds (
    couple_id,
    slot_key,
    prompt_id
  )
  values (
    v_couple_id,
    v_slot_key,
    v_prompt_id
  )
  on conflict (couple_id, slot_key) do nothing;

  select *
  into v_existing
  from public.couple_sentence_rounds
  where couple_id = v_couple_id
    and slot_key = v_slot_key;

  return v_existing;
end;
$$;

revoke all on function public.get_or_create_sentence_round() from public, anon;
grant execute on function public.get_or_create_sentence_round() to authenticated;

-- RPC: Submit Finish My Sentence answer; unlock & award +1 Peach Treat when both reply
create or replace function public.submit_sentence_answer(
  p_round_id uuid,
  p_answer text
)
returns public.couple_sentence_rounds
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_clean_answer text;
  v_round public.couple_sentence_rounds;
  v_partner_a_id uuid;
  v_partner_b_id uuid;
  v_was_both boolean;
  v_answer_count integer;
  v_now timestamptz := now();
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  v_clean_answer := trim(coalesce(p_answer, ''));
  if char_length(v_clean_answer) < 1 or char_length(v_clean_answer) > 280 then
    raise exception 'INVALID_SENTENCE_ANSWER';
  end if;

  select *
  into v_round
  from public.couple_sentence_rounds
  where id = p_round_id
  for update;

  if not found or v_round.couple_id <> v_couple_id then
    raise exception 'SENTENCE_ROUND_NOT_FOUND';
  end if;

  select partner_a_id, partner_b_id
  into v_partner_a_id, v_partner_b_id
  from public.couples
  where id = v_couple_id;

  if v_uid <> v_partner_a_id and v_uid <> v_partner_b_id then
    raise exception 'NOT_COUPLE_MEMBER';
  end if;

  v_was_both := v_round.both_answered_at is not null;

  insert into public.couple_sentence_answers (
    round_id,
    couple_id,
    user_id,
    answer_text
  )
  values (
    p_round_id,
    v_couple_id,
    v_uid,
    v_clean_answer
  )
  on conflict (round_id, user_id)
  do update set
    answer_text = excluded.answer_text;

  if v_uid = v_partner_a_id then
    v_round.partner_a_answered_at := coalesce(v_round.partner_a_answered_at, v_now);
  else
    v_round.partner_b_answered_at := coalesce(v_round.partner_b_answered_at, v_now);
  end if;

  select count(distinct user_id)
  into v_answer_count
  from public.couple_sentence_answers
  where round_id = p_round_id
    and couple_id = v_couple_id;

  if v_answer_count >= 2 and v_round.both_answered_at is null then
    v_round.both_answered_at := v_now;
  end if;

  update public.couple_sentence_rounds
  set
    partner_a_answered_at = v_round.partner_a_answered_at,
    partner_b_answered_at = v_round.partner_b_answered_at,
    both_answered_at = v_round.both_answered_at
  where id = v_round.id
  returning * into v_round;

  if not v_was_both and v_round.both_answered_at is not null then
    begin
      perform public.award_couple_treats(1, 'finish_sentence');
    exception when others then
      null;
    end;
  end if;

  return v_round;
end;
$$;

revoke all on function public.submit_sentence_answer(uuid, text) from public, anon;
grant execute on function public.submit_sentence_answer(uuid, text) to authenticated;

-- -----------------------------------------------------------------------------
-- 4. Most Likely Polish: `likely_prompt_bank` (65 Prompts) & 1-Hour Cooldown
-- -----------------------------------------------------------------------------

create table if not exists public.likely_prompt_bank (
  id uuid primary key default gen_random_uuid(),
  prompt_text text not null
    check (char_length(trim(prompt_text)) between 1 and 160),
  category text not null default 'funny'
    check (category in ('cozy', 'funny', 'chaotic', 'sweet', 'date_night')),
  created_at timestamptz not null default now(),
  constraint likely_prompt_bank_text_unique unique (prompt_text)
);

alter table public.likely_prompt_bank enable row level security;

revoke all on public.likely_prompt_bank from anon, authenticated;
grant select on public.likely_prompt_bank to authenticated;

drop policy if exists "likely_prompt_bank_select_authenticated" on public.likely_prompt_bank;
create policy "likely_prompt_bank_select_authenticated"
  on public.likely_prompt_bank
  for select
  to authenticated
  using ((select auth.uid()) is not null);

-- Seed original 38 prompts + 27 fresh funnier prompts (65 total)
insert into public.likely_prompt_bank (prompt_text, category)
values
  -- Original 38 classics
  ('Who''s more likely to fall asleep 15 minutes into movie night?', 'cozy'),
  ('Who''s more likely to say "I''m not hungry" and then eat half the fries?', 'funny'),
  ('Who''s more likely to adopt a stray cat on a random Tuesday?', 'chaotic'),
  ('Who''s more likely to plan a whole trip down to the snack stops?', 'date_night'),
  ('Who''s more likely to cry first during a sweet Pixar movie?', 'sweet'),
  ('Who''s more likely to spend 20 minutes taking the "perfect" food photo?', 'funny'),
  ('Who''s more likely to forget where they put their phone while holding it?', 'chaotic'),
  ('Who''s more likely to start singing loudly in the car at a red light?', 'funny'),
  ('Who''s more likely to suggest midnight dessert out of nowhere?', 'cozy'),
  ('Who''s more likely to overpack for a two-day weekend getaway?', 'funny'),
  ('Who''s more likely to win a chaotic board game night?', 'chaotic'),
  ('Who''s more likely to say "just one more episode" at 1 AM?', 'cozy'),
  ('Who''s more likely to steal all the blankets before sunrise?', 'funny'),
  ('Who''s more likely to befriend the neighborhood dog on a walk?', 'sweet'),
  ('Who''s more likely to spontaneously buy matching cozy hoodies?', 'sweet'),
  ('Who''s more likely to burn toast while trying to make a fancy brunch?', 'chaotic'),
  ('Who''s more likely to remember the exact date of a tiny random memory?', 'sweet'),
  ('Who''s more likely to turn a quick grocery run into a two-hour adventure?', 'funny'),
  ('Who''s more likely to send five voice notes in a row when excited?', 'funny'),
  ('Who''s more likely to leave cute surprise notes in unexpected places?', 'sweet'),
  ('Who''s more likely to get lost even with GPS on full volume?', 'chaotic'),
  ('Who''s more likely to pick the spiciest dish on the menu and regret it?', 'chaotic'),
  ('Who''s more likely to start laughing at the worst possible serious moment?', 'funny'),
  ('Who''s more likely to wake up early just to make coffee for the other?', 'sweet'),
  ('Who''s more likely to spend an hour choosing what to watch and pick an old favorite?', 'cozy'),
  ('Who''s more likely to come home with a new houseplant nobody planned for?', 'cozy'),
  ('Who''s more likely to survive longer in a cozy zombie apocalypse?', 'chaotic'),
  ('Who''s more likely to accidentally spoil a surprise gift because they''re too excited?', 'sweet'),
  ('Who''s more likely to order iced coffee even when it''s pouring rain outside?', 'funny'),
  ('Who''s more likely to insist on taking the scenic route just for the view?', 'date_night'),
  ('Who''s more likely to hoard cute mugs and stationery we definitely don''t need?', 'cozy'),
  ('Who''s more likely to hit snooze four times before finally rolling out of bed?', 'funny'),
  ('Who''s more likely to turn a random weekday dinner into a candlelit date?', 'date_night'),
  ('Who''s more likely to memorize every lyric to a goofy throwback song?', 'funny'),
  ('Who''s more likely to talk to animals in a tiny baby voice in public?', 'sweet'),
  ('Who''s more likely to suggest redecorating the whole room at midnight?', 'chaotic'),
  ('Who''s more likely to keep every movie ticket and tiny souvenir in a secret box?', 'sweet'),
  ('Who''s more likely to win an impromptu kitchen dance-off?', 'date_night'),

  -- 27 Fresh, funnier & relatable additions
  ('Who''s more likely to wave back enthusiastically at someone waving behind them?', 'funny'),
  ('Who''s more likely to open the fridge three times hoping new snacks spawned?', 'funny'),
  ('Who''s more likely to accidentally put their shirt on inside out and rock it all day?', 'chaotic'),
  ('Who''s more likely to say "I''ll be ready in 5 minutes" when they haven''t picked shoes yet?', 'funny'),
  ('Who''s more likely to narrate what a passing dog is probably thinking?', 'sweet'),
  ('Who''s more likely to turn a 10-minute nap into a 3-hour time jump?', 'cozy'),
  ('Who''s more likely to check the restaurant menu online three days before the date?', 'date_night'),
  ('Who''s more likely to buy a ridiculous novelty gadget from a late-night scroll?', 'chaotic'),
  ('Who''s more likely to apologize to a piece of furniture after bumping into it?', 'funny'),
  ('Who''s more likely to dramatically gasp over a tiny plot twist in a rom-com?', 'cozy'),
  ('Who''s more likely to insist on tasting every single flavor at an ice cream shop?', 'date_night'),
  ('Who''s more likely to lose an argument with a self-checkout machine?', 'chaotic'),
  ('Who''s more likely to sneak extra snacks into the movie theater like a secret agent?', 'funny'),
  ('Who''s more likely to take 47 slightly different photos of the same sunset?', 'sweet'),
  ('Who''s more likely to fall down a 2 AM rabbit hole learning how pencils are made?', 'chaotic'),
  ('Who''s more likely to invent a whole theme song for making breakfast?', 'cozy'),
  ('Who''s more likely to bring a jacket "just in case" and end up lending it immediately?', 'sweet'),
  ('Who''s more likely to get way too competitive at mini golf?', 'date_night'),
  ('Who''s more likely to drop a crumb and dramatically declare "five-second rule!"?', 'funny'),
  ('Who''s more likely to forget the word for a normal object and call it "the spinny thing"?', 'funny'),
  ('Who''s more likely to book a spontaneous weekend getaway because flights looked cute?', 'date_night'),
  ('Who''s more likely to have 93 browser tabs open at all times?', 'chaotic'),
  ('Who''s more likely to tear up over a wholesome commercial about puppies?', 'sweet'),
  ('Who''s more likely to order dessert BEFORE deciding on the main course?', 'date_night'),
  ('Who''s more likely to try a TikTok recipe and turn the kitchen into a flour snowstorm?', 'chaotic'),
  ('Who''s more likely to give the waiter a full five-star pep talk?', 'sweet'),
  ('Who''s more likely to pretend they aren''t cold while visibly shivering in shorts?', 'funny')
on conflict (prompt_text) do nothing;

-- Update create_likely_round:
--   - Keeps the 3-open-round cap
--   - Adds gentle 1-hour preset drop cooldown once 3 preset rounds have been
--     created/played in the current hour
--   - Draws presets from `public.likely_prompt_bank` (least-recently-used first)
create or replace function public.create_likely_round(
  p_prompt_text text default null
)
returns public.likely_rounds
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_open_count integer := 0;
  v_recent_preset_times timestamptz[];
  v_retry_seconds integer := 0;
  v_now timestamptz := now();
  v_clean text;
  v_is_preset boolean := false;
  v_chosen_prompt text;
  v_round public.likely_rounds;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  -- Serialize concurrent round creation so caps and cooldowns are atomic.
  perform 1
  from public.couples
  where id = v_couple_id
  for update;

  select count(*)
  into v_open_count
  from public.likely_rounds
  where couple_id = v_couple_id
    and both_voted_at is null;

  if v_open_count >= 3 then
    raise exception 'TOO_MANY_OPEN_ROUNDS: Finish your open rounds first before starting a new one!';
  end if;

  v_clean := trim(coalesce(p_prompt_text, ''));
  if char_length(v_clean) > 0 then
    if char_length(v_clean) > 160 then
      raise exception 'INVALID_PROMPT_TEXT';
    end if;
    v_chosen_prompt := v_clean;
    v_is_preset := false;
  else
    v_is_preset := true;

    -- Gentle 1-hour pacing: up to 3 fresh preset rounds per rolling hour.
    select array_agg(sub.created_at order by sub.created_at desc)
    into v_recent_preset_times
    from (
      select lr.created_at
      from public.likely_rounds lr
      where lr.couple_id = v_couple_id
        and lr.is_preset = true
        and lr.created_at > (v_now - interval '1 hour')
      order by lr.created_at desc
      limit 3
    ) sub;

    if coalesce(cardinality(v_recent_preset_times), 0) >= 3 then
      v_retry_seconds := greatest(
        1,
        ceil(
          extract(epoch from ((v_recent_preset_times[3] + interval '1 hour') - v_now))
        )::integer
      );
      raise exception 'PRESET_HOURLY_COOLDOWN:%', v_retry_seconds;
    end if;

    select b.prompt_text
    into v_chosen_prompt
    from public.likely_prompt_bank b
    order by
      (
        select max(lr.created_at)
        from public.likely_rounds lr
        where lr.couple_id = v_couple_id
          and lr.prompt_text = b.prompt_text
      ) asc nulls first,
      random()
    limit 1;

    if v_chosen_prompt is null then
      raise exception 'NO_LIKELY_PROMPTS_AVAILABLE';
    end if;
  end if;

  insert into public.likely_rounds (
    couple_id,
    prompt_text,
    is_preset,
    created_by
  )
  values (
    v_couple_id,
    v_chosen_prompt,
    v_is_preset,
    v_uid
  )
  returning * into v_round;

  return v_round;
end;
$$;

revoke all on function public.create_likely_round(text) from public, anon;
grant execute on function public.create_likely_round(text) to authenticated;

-- -----------------------------------------------------------------------------
-- 5. Realtime Publication & REPLICA IDENTITY FULL for New Couple-Scoped Tables
-- -----------------------------------------------------------------------------

alter table public.couple_tot_sessions replica identity full;
alter table public.couple_tot_answers replica identity full;
alter table public.couple_sentence_rounds replica identity full;
alter table public.couple_sentence_answers replica identity full;

do $$
declare
  v_table text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    foreach v_table in array array[
      'couple_tot_sessions',
      'couple_tot_answers',
      'couple_sentence_rounds',
      'couple_sentence_answers'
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
