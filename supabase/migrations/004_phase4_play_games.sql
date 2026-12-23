-- =============================================================================
-- Peachytwo Dearly — Phase 4: Daily Question & Mini-Games (Play Tab)
-- Migration: 004_phase4_play_games.sql
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Tables
-- -----------------------------------------------------------------------------

-- a) Daily Prompt Bank (global curated prompts readable by authenticated users)
create table if not exists public.daily_prompt_bank (
  id serial primary key,
  prompt_text text not null
    check (char_length(trim(prompt_text)) between 1 and 280),
  category text not null
    check (category in ('sweet', 'deep', 'playful', 'future')),
  couple_type_filter text not null default 'all'
    check (couple_type_filter in (
      'all',
      'long_distance',
      'dating',
      'living_together',
      'engaged_married'
    )),
  constraint daily_prompt_bank_prompt_text_unique unique (prompt_text)
);

create index if not exists idx_daily_prompt_bank_filter
  on public.daily_prompt_bank (couple_type_filter, category);

-- b) Couple Daily Prompts (1 prompt per couple per local calendar day)
create table if not exists public.couple_daily_prompts (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  prompt_date date not null,
  prompt_id integer not null references public.daily_prompt_bank(id),
  partner_a_answered_at timestamptz,
  partner_b_answered_at timestamptz,
  both_answered_at timestamptz,
  created_at timestamptz not null default now(),
  constraint couple_daily_prompts_couple_date_unique unique (couple_id, prompt_date)
);

create index if not exists idx_couple_daily_prompts_couple_date_desc
  on public.couple_daily_prompts (couple_id, prompt_date desc);

create index if not exists idx_couple_daily_prompts_prompt_id
  on public.couple_daily_prompts (prompt_id);

-- c) Daily Question Answers (anti-peeking: partner answer hidden until both answer)
create table if not exists public.daily_question_answers (
  id uuid primary key default gen_random_uuid(),
  couple_prompt_id uuid not null references public.couple_daily_prompts(id) on delete cascade,
  couple_id uuid not null references public.couples(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  answer_text text not null
    check (char_length(trim(answer_text)) between 1 and 500),
  created_at timestamptz not null default now(),
  constraint daily_question_answers_prompt_user_unique unique (couple_prompt_id, user_id)
);

create index if not exists idx_daily_question_answers_couple_created
  on public.daily_question_answers (couple_id, created_at desc);

create index if not exists idx_daily_question_answers_user_id
  on public.daily_question_answers (user_id);

-- d) Couple Streaks (1 row per couple, updated atomically when both answer)
create table if not exists public.couple_streaks (
  couple_id uuid primary key references public.couples(id) on delete cascade,
  current_streak integer not null default 0
    check (current_streak >= 0),
  longest_streak integer not null default 0
    check (longest_streak >= 0),
  last_completed_date date,
  updated_at timestamptz not null default now()
);

drop trigger if exists trg_couple_streaks_set_updated_at on public.couple_streaks;
create trigger trg_couple_streaks_set_updated_at
  before update on public.couple_streaks
  for each row
  execute function public.set_updated_at();

-- e) "Who's More Likely To?" Rounds & Votes
create table if not exists public.likely_rounds (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  prompt_text text not null
    check (char_length(trim(prompt_text)) between 1 and 160),
  is_preset boolean not null default true,
  created_by uuid references public.profiles(id) on delete set null,
  both_voted_at timestamptz,
  created_at timestamptz not null default now()
);

create index if not exists idx_likely_rounds_couple_created
  on public.likely_rounds (couple_id, created_at desc);

create index if not exists idx_likely_rounds_created_by
  on public.likely_rounds (created_by)
  where created_by is not null;

create table if not exists public.likely_votes (
  id uuid primary key default gen_random_uuid(),
  round_id uuid not null references public.likely_rounds(id) on delete cascade,
  couple_id uuid not null references public.couples(id) on delete cascade,
  voter_id uuid not null references public.profiles(id) on delete cascade,
  picked_user_id uuid not null references public.profiles(id) on delete cascade,
  voted_at timestamptz not null default now(),
  constraint likely_votes_round_voter_unique unique (round_id, voter_id)
);

create index if not exists idx_likely_votes_couple_voted
  on public.likely_votes (couple_id, voted_at desc);

create index if not exists idx_likely_votes_voter_id
  on public.likely_votes (voter_id);

create index if not exists idx_likely_votes_picked_user_id
  on public.likely_votes (picked_user_id);

-- f) "Know Me Trivia" Questions & Guesses
create table if not exists public.couple_trivia (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples(id) on delete cascade,
  author_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  question_text text not null
    check (char_length(trim(question_text)) between 1 and 160),
  options jsonb not null
    check (
      jsonb_typeof(options) = 'array'
      and jsonb_array_length(options) = 3
      and jsonb_typeof(options -> 0) = 'string'
      and jsonb_typeof(options -> 1) = 'string'
      and jsonb_typeof(options -> 2) = 'string'
      and char_length(trim(options ->> 0)) between 1 and 80
      and char_length(trim(options ->> 1)) between 1 and 80
      and char_length(trim(options ->> 2)) between 1 and 80
    ),
  correct_index smallint not null
    check (correct_index between 0 and 2),
  guessed_by uuid references public.profiles(id) on delete set null,
  guessed_index smallint
    check (guessed_index is null or guessed_index between 0 and 2),
  is_correct boolean,
  answered_at timestamptz,
  created_at timestamptz not null default now()
);

create index if not exists idx_couple_trivia_couple_created
  on public.couple_trivia (couple_id, created_at desc);

create index if not exists idx_couple_trivia_author_id
  on public.couple_trivia (author_id);

create index if not exists idx_couple_trivia_guessed_by
  on public.couple_trivia (guessed_by)
  where guessed_by is not null;

-- -----------------------------------------------------------------------------
-- 2. Seed Daily Prompt Bank (40 thoughtful, cute prompts)
-- -----------------------------------------------------------------------------

insert into public.daily_prompt_bank (prompt_text, category, couple_type_filter)
values
  -- General ('all') — Sweet (5)
  ('What tiny thing I did recently made you secretly smile?', 'sweet', 'all'),
  ('If you could bottle one smell or sound that reminds you of us, what would it be?', 'sweet', 'all'),
  ('What is your favorite nickname or pet name we use for each other?', 'sweet', 'all'),
  ('Which photo of us makes your heart melt every time you scroll past it?', 'sweet', 'all'),
  ('What is a small comfort gesture from me that instantly calms you down?', 'sweet', 'all'),

  -- General ('all') — Deep (5)
  ('When did you first feel completely safe being your unfiltered self with me?', 'deep', 'all'),
  ('What is something you have learned about love because of our relationship?', 'deep', 'all'),
  ('How can I best show up for you on days when your battery is at 10%?', 'deep', 'all'),
  ('What quiet strength do you admire most in me?', 'deep', 'all'),
  ('What moment from this past year brought us closer than before?', 'deep', 'all'),

  -- General ('all') — Playful (5)
  ('If we opened a cozy little café together, what would our signature drink be called?', 'playful', 'all'),
  ('If we swapped bodies for 24 hours, what is the very first thing you would do?', 'playful', 'all'),
  ('Which fictional duo or cartoon characters are basically us on a weekend?', 'playful', 'all'),
  ('What silly inside joke of ours would confuse a stranger the most?', 'playful', 'all'),
  ('If our love story had a soundtrack, what song plays during the montage scene?', 'playful', 'all'),

  -- General ('all') — Future (5)
  ('Picture our dream slow Sunday five years from now—what are we doing at 10 AM?', 'future', 'all'),
  ('What is one skill or hobby you would love for us to learn side by side?', 'future', 'all'),
  ('Where is the very next trip or little getaway you want to put on our calendar?', 'future', 'all'),
  ('What tradition should we invent and repeat every single year?', 'future', 'all'),
  ('What is a big dream of yours that you want me cheering front-row for?', 'future', 'all'),

  -- Long-Distance ('long_distance') — 5
  ('What is the very first thing you want to do in the first ten minutes after we reunite?', 'sweet', 'long_distance'),
  ('Which of our late-night calls or watch parties still lives rent-free in your head?', 'sweet', 'long_distance'),
  ('What helps you feel closest to me when the miles feel extra loud?', 'deep', 'long_distance'),
  ('If you could teleport a care package into my hands right now, what three items are inside?', 'playful', 'long_distance'),
  ('What ordinary everyday errand are you weirdly excited to do together once we close the distance?', 'future', 'long_distance'),

  -- Dating ('dating') — 5
  ('What was the exact moment on one of our early dates when you knew you really liked me?', 'sweet', 'dating'),
  ('What is something new you have discovered about me recently that surprised you?', 'deep', 'dating'),
  ('If I handed you a surprise weekend itinerary right now, what one stop would you hope is on it?', 'playful', 'dating'),
  ('What kind of date have we talked about trying but still haven''t done yet?', 'future', 'dating'),
  ('What little ritual do you love most when we say goodbye after hanging out?', 'sweet', 'dating'),

  -- Living Together ('living_together') — 5
  ('What tiny everyday habit of mine around the home secretly endears you?', 'sweet', 'living_together'),
  ('Which room or corner of our place feels the most like "us" right now?', 'deep', 'living_together'),
  ('What household chore instantly becomes way more fun when we team up with music on?', 'playful', 'living_together'),
  ('If we could upgrade one cozy detail about our home this season, what would you pick?', 'future', 'living_together'),
  ('What weeknight dinner feels like pure comfort whenever we make it together?', 'sweet', 'living_together'),

  -- Engaged / Married ('engaged_married') — 5
  ('What small promise do you love keeping for me every ordinary week?', 'sweet', 'engaged_married'),
  ('How have we grown strongest as a team since we chose forever?', 'deep', 'engaged_married'),
  ('When we are cute and grey-haired on a porch someday, what will we still be teasing each other about?', 'playful', 'engaged_married'),
  ('What milestone or anniversary adventure do you want us to celebrate in style?', 'future', 'engaged_married'),
  ('What part of building a shared life together has been even sweeter than you imagined?', 'deep', 'engaged_married')
on conflict (prompt_text) do nothing;

-- -----------------------------------------------------------------------------
-- 3. Grants & Row-Level Security (Strict 1-Partner Couple Isolation)
-- -----------------------------------------------------------------------------

alter table public.daily_prompt_bank enable row level security;
alter table public.couple_daily_prompts enable row level security;
alter table public.daily_question_answers enable row level security;
alter table public.couple_streaks enable row level security;
alter table public.likely_rounds enable row level security;
alter table public.likely_votes enable row level security;
alter table public.couple_trivia enable row level security;

-- daily_prompt_bank: read-only catalog for authenticated users
revoke all on public.daily_prompt_bank from anon, authenticated;
grant select on public.daily_prompt_bank to authenticated;

-- couple_daily_prompts: read-only directly; mutations via SECURITY DEFINER RPCs
revoke all on public.couple_daily_prompts from anon, authenticated;
grant select on public.couple_daily_prompts to authenticated;

-- daily_question_answers: read-only directly; answers submitted via RPC
revoke all on public.daily_question_answers from anon, authenticated;
grant select on public.daily_question_answers to authenticated;

-- couple_streaks: read-only directly; streaks updated atomically via RPC
revoke all on public.couple_streaks from anon, authenticated;
grant select on public.couple_streaks to authenticated;

-- likely_rounds: select + delete directly; creation & reveal via RPC
revoke all on public.likely_rounds from anon, authenticated;
grant select, delete on public.likely_rounds to authenticated;

-- likely_votes: read-only directly; voting via RPC
revoke all on public.likely_votes from anon, authenticated;
grant select on public.likely_votes to authenticated;

-- couple_trivia: select, insert, delete directly; partner guessing via RPC
revoke all on public.couple_trivia from anon, authenticated;
grant select, insert, delete on public.couple_trivia to authenticated;

-- daily_prompt_bank policies
drop policy if exists "daily_prompt_bank_select_authenticated" on public.daily_prompt_bank;
create policy "daily_prompt_bank_select_authenticated"
  on public.daily_prompt_bank
  for select
  to authenticated
  using ((select auth.uid()) is not null);

-- couple_daily_prompts policies
drop policy if exists "couple_daily_prompts_select_couple" on public.couple_daily_prompts;
create policy "couple_daily_prompts_select_couple"
  on public.couple_daily_prompts
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

-- daily_question_answers policies (ANTI-PEEKING RLS)
drop policy if exists "daily_question_answers_select_anti_peek" on public.daily_question_answers;
create policy "daily_question_answers_select_anti_peek"
  on public.daily_question_answers
  for select
  to authenticated
  using (
    couple_id = (select public.current_user_couple_id())
    and (
      user_id = (select auth.uid())
      or exists (
        select 1
        from public.couple_daily_prompts p
        where p.id = daily_question_answers.couple_prompt_id
          and p.couple_id = daily_question_answers.couple_id
          and p.both_answered_at is not null
      )
    )
  );

-- couple_streaks policies
drop policy if exists "couple_streaks_select_couple" on public.couple_streaks;
create policy "couple_streaks_select_couple"
  on public.couple_streaks
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

-- likely_rounds policies
drop policy if exists "likely_rounds_select_couple" on public.likely_rounds;
create policy "likely_rounds_select_couple"
  on public.likely_rounds
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

drop policy if exists "likely_rounds_delete_couple" on public.likely_rounds;
create policy "likely_rounds_delete_couple"
  on public.likely_rounds
  for delete
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

-- likely_votes policies (ANTI-PEEKING RLS until both_voted_at IS NOT NULL)
drop policy if exists "likely_votes_select_anti_peek" on public.likely_votes;
create policy "likely_votes_select_anti_peek"
  on public.likely_votes
  for select
  to authenticated
  using (
    couple_id = (select public.current_user_couple_id())
    and (
      voter_id = (select auth.uid())
      or exists (
        select 1
        from public.likely_rounds r
        where r.id = likely_votes.round_id
          and r.couple_id = likely_votes.couple_id
          and r.both_voted_at is not null
      )
    )
  );

-- couple_trivia policies
drop policy if exists "couple_trivia_select_couple" on public.couple_trivia;
create policy "couple_trivia_select_couple"
  on public.couple_trivia
  for select
  to authenticated
  using (couple_id = (select public.current_user_couple_id()));

drop policy if exists "couple_trivia_insert_author" on public.couple_trivia;
create policy "couple_trivia_insert_author"
  on public.couple_trivia
  for insert
  to authenticated
  with check (
    couple_id = (select public.current_user_couple_id())
    and author_id = (select auth.uid())
    and guessed_by is null
    and guessed_index is null
    and is_correct is null
    and answered_at is null
  );

drop policy if exists "couple_trivia_delete_author" on public.couple_trivia;
create policy "couple_trivia_delete_author"
  on public.couple_trivia
  for delete
  to authenticated
  using (
    couple_id = (select public.current_user_couple_id())
    and author_id = (select auth.uid())
  );

-- -----------------------------------------------------------------------------
-- 4. Atomic RPCs (SECURITY DEFINER, search_path = public)
-- -----------------------------------------------------------------------------

-- 1) Get or create today's daily prompt for the caller's active couple
create or replace function public.get_or_create_daily_prompt(
  p_local_date date
)
returns public.couple_daily_prompts
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_couple_type text;
  v_date date := coalesce(p_local_date, current_date);
  v_existing public.couple_daily_prompts;
  v_prompt_id integer;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  -- Serialize concurrent first-open calls from both partners on a new day.
  select couple_type
  into v_couple_type
  from public.couples
  where id = v_couple_id
  for update;

  if not found then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  select *
  into v_existing
  from public.couple_daily_prompts
  where couple_id = v_couple_id
    and prompt_date = v_date;

  if found then
    return v_existing;
  end if;

  -- Prefer unused prompts matching 'all' or this couple's type; loop gracefully
  -- from least-recently-used if all matching prompts have been seen.
  select b.id
  into v_prompt_id
  from public.daily_prompt_bank b
  where b.couple_type_filter in ('all', v_couple_type)
  order by
    (
      select max(cdp.prompt_date)
      from public.couple_daily_prompts cdp
      where cdp.couple_id = v_couple_id
        and cdp.prompt_id = b.id
    ) asc nulls first,
    random()
  limit 1;

  if v_prompt_id is null then
    raise exception 'NO_PROMPTS_AVAILABLE';
  end if;

  insert into public.couple_daily_prompts (
    couple_id,
    prompt_date,
    prompt_id
  )
  values (
    v_couple_id,
    v_date,
    v_prompt_id
  )
  on conflict (couple_id, prompt_date) do nothing;

  select *
  into v_existing
  from public.couple_daily_prompts
  where couple_id = v_couple_id
    and prompt_date = v_date;

  return v_existing;
end;
$$;

-- 2) Submit daily answer, reveal when both answer, and update streak atomically
create or replace function public.submit_daily_answer(
  p_couple_prompt_id uuid,
  p_answer_text text
)
returns public.couple_daily_prompts
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_clean_answer text;
  v_prompt public.couple_daily_prompts;
  v_partner_a_id uuid;
  v_partner_b_id uuid;
  v_was_both_answered boolean;
  v_now timestamptz := now();
  v_streak public.couple_streaks;
  v_new_current integer;
  v_new_longest integer;
  v_new_last_date date;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  v_clean_answer := trim(coalesce(p_answer_text, ''));
  if char_length(v_clean_answer) < 1 or char_length(v_clean_answer) > 500 then
    raise exception 'INVALID_ANSWER_TEXT';
  end if;

  -- Lock the prompt row to serialize concurrent submissions by both partners.
  select *
  into v_prompt
  from public.couple_daily_prompts
  where id = p_couple_prompt_id
  for update;

  if not found or v_prompt.couple_id <> v_couple_id then
    raise exception 'DAILY_PROMPT_NOT_FOUND';
  end if;

  select partner_a_id, partner_b_id
  into v_partner_a_id, v_partner_b_id
  from public.couples
  where id = v_couple_id;

  if v_uid <> v_partner_a_id and v_uid <> v_partner_b_id then
    raise exception 'NOT_COUPLE_MEMBER';
  end if;

  v_was_both_answered := v_prompt.both_answered_at is not null;

  insert into public.daily_question_answers (
    couple_prompt_id,
    couple_id,
    user_id,
    answer_text
  )
  values (
    p_couple_prompt_id,
    v_couple_id,
    v_uid,
    v_clean_answer
  )
  on conflict (couple_prompt_id, user_id)
  do update set
    answer_text = excluded.answer_text;

  if v_uid = v_partner_a_id then
    v_prompt.partner_a_answered_at := coalesce(v_prompt.partner_a_answered_at, v_now);
  else
    v_prompt.partner_b_answered_at := coalesce(v_prompt.partner_b_answered_at, v_now);
  end if;

  if v_prompt.partner_a_answered_at is not null
     and v_prompt.partner_b_answered_at is not null
     and v_prompt.both_answered_at is null then
    v_prompt.both_answered_at := v_now;
  end if;

  update public.couple_daily_prompts
  set
    partner_a_answered_at = v_prompt.partner_a_answered_at,
    partner_b_answered_at = v_prompt.partner_b_answered_at,
    both_answered_at = v_prompt.both_answered_at
  where id = v_prompt.id
  returning * into v_prompt;

  -- Update streak once when transitioning into both_answered state.
  if not v_was_both_answered and v_prompt.both_answered_at is not null then
    insert into public.couple_streaks (couple_id)
    values (v_couple_id)
    on conflict (couple_id) do nothing;

    select *
    into v_streak
    from public.couple_streaks
    where couple_id = v_couple_id
    for update;

    if v_streak.last_completed_date is null then
      v_new_current := 1;
      v_new_last_date := v_prompt.prompt_date;
    elsif v_prompt.prompt_date = v_streak.last_completed_date then
      v_new_current := greatest(v_streak.current_streak, 1);
      v_new_last_date := v_streak.last_completed_date;
    elsif v_prompt.prompt_date = (v_streak.last_completed_date + 1) then
      v_new_current := v_streak.current_streak + 1;
      v_new_last_date := v_prompt.prompt_date;
    elsif v_prompt.prompt_date > (v_streak.last_completed_date + 1) then
      v_new_current := 1;
      v_new_last_date := v_prompt.prompt_date;
    else
      -- Answering an archived older date does not regress an existing streak.
      v_new_current := v_streak.current_streak;
      v_new_last_date := v_streak.last_completed_date;
    end if;

    v_new_longest := greatest(v_streak.longest_streak, v_new_current);

    update public.couple_streaks
    set
      current_streak = v_new_current,
      longest_streak = v_new_longest,
      last_completed_date = v_new_last_date,
      updated_at = v_now
    where couple_id = v_couple_id;
  end if;

  return v_prompt;
end;
$$;

-- 3) Create a "Who's More Likely To?" round (custom or unused preset)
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
  v_clean text;
  v_is_preset boolean := false;
  v_chosen_prompt text;
  v_round public.likely_rounds;
  v_presets constant text[] := array[
    'Who''s more likely to fall asleep 15 minutes into movie night?',
    'Who''s more likely to say "I''m not hungry" and then eat half the fries?',
    'Who''s more likely to adopt a stray cat on a random Tuesday?',
    'Who''s more likely to plan a whole trip down to the snack stops?',
    'Who''s more likely to cry first during a sweet Pixar movie?',
    'Who''s more likely to spend 20 minutes taking the "perfect" food photo?',
    'Who''s more likely to forget where they put their phone while holding it?',
    'Who''s more likely to start singing loudly in the car at a red light?',
    'Who''s more likely to suggest midnight dessert out of nowhere?',
    'Who''s more likely to overpack for a two-day weekend getaway?',
    'Who''s more likely to win a chaotic board game night?',
    'Who''s more likely to say "just one more episode" at 1 AM?',
    'Who''s more likely to steal all the blankets before sunrise?',
    'Who''s more likely to befriend the neighborhood dog on a walk?',
    'Who''s more likely to spontaneously buy matching cozy hoodies?',
    'Who''s more likely to burn toast while trying to make a fancy brunch?',
    'Who''s more likely to remember the exact date of a tiny random memory?',
    'Who''s more likely to turn a quick grocery run into a two-hour adventure?',
    'Who''s more likely to send five voice notes in a row when excited?',
    'Who''s more likely to leave cute surprise notes in unexpected places?',
    'Who''s more likely to get lost even with GPS on full volume?',
    'Who''s more likely to pick the spiciest dish on the menu and regret it?',
    'Who''s more likely to start laughing at the worst possible serious moment?',
    'Who''s more likely to wake up early just to make coffee for the other?'
  ];
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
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
    select p.prompt_text
    into v_chosen_prompt
    from unnest(v_presets) as p(prompt_text)
    order by
      (
        select max(lr.created_at)
        from public.likely_rounds lr
        where lr.couple_id = v_couple_id
          and lr.prompt_text = p.prompt_text
      ) asc nulls first,
      random()
    limit 1;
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

-- 4) Submit a vote on a "Who's More Likely To?" round & reveal when both vote
create or replace function public.submit_likely_vote(
  p_round_id uuid,
  p_picked_user_id uuid
)
returns public.likely_rounds
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_round public.likely_rounds;
  v_partner_a_id uuid;
  v_partner_b_id uuid;
  v_vote_count integer;
  v_now timestamptz := now();
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  if p_round_id is null or p_picked_user_id is null then
    raise exception 'INVALID_VOTE_INPUT';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  select *
  into v_round
  from public.likely_rounds
  where id = p_round_id
  for update;

  if not found or v_round.couple_id <> v_couple_id then
    raise exception 'ROUND_NOT_FOUND';
  end if;

  if v_round.both_voted_at is not null then
    raise exception 'ROUND_ALREADY_REVEALED';
  end if;

  select partner_a_id, partner_b_id
  into v_partner_a_id, v_partner_b_id
  from public.couples
  where id = v_couple_id;

  if v_uid <> v_partner_a_id and v_uid <> v_partner_b_id then
    raise exception 'NOT_COUPLE_MEMBER';
  end if;

  if p_picked_user_id <> v_partner_a_id
     and (v_partner_b_id is null or p_picked_user_id <> v_partner_b_id) then
    raise exception 'INVALID_PICKED_USER';
  end if;

  insert into public.likely_votes (
    round_id,
    couple_id,
    voter_id,
    picked_user_id,
    voted_at
  )
  values (
    p_round_id,
    v_couple_id,
    v_uid,
    p_picked_user_id,
    v_now
  )
  on conflict (round_id, voter_id)
  do update set
    picked_user_id = excluded.picked_user_id,
    voted_at = v_now;

  select count(distinct voter_id)
  into v_vote_count
  from public.likely_votes
  where round_id = p_round_id
    and couple_id = v_couple_id;

  if v_vote_count >= 2 then
    update public.likely_rounds
    set both_voted_at = v_now
    where id = p_round_id
    returning * into v_round;
  end if;

  return v_round;
end;
$$;

-- 5) Answer a partner's "Know Me Trivia" question
create or replace function public.answer_couple_trivia(
  p_trivia_id uuid,
  p_guessed_index smallint
)
returns public.couple_trivia
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_couple_id uuid;
  v_trivia public.couple_trivia;
  v_now timestamptz := now();
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  if p_trivia_id is null or p_guessed_index is null or p_guessed_index not between 0 and 2 then
    raise exception 'INVALID_GUESS_INDEX';
  end if;

  v_couple_id := public.current_user_couple_id();
  if v_couple_id is null then
    raise exception 'NO_ACTIVE_COUPLE';
  end if;

  select *
  into v_trivia
  from public.couple_trivia
  where id = p_trivia_id
  for update;

  if not found or v_trivia.couple_id <> v_couple_id then
    raise exception 'TRIVIA_NOT_FOUND';
  end if;

  if v_trivia.author_id = v_uid then
    raise exception 'CANNOT_ANSWER_OWN_TRIVIA';
  end if;

  if v_trivia.answered_at is not null then
    raise exception 'TRIVIA_ALREADY_ANSWERED';
  end if;

  update public.couple_trivia
  set
    guessed_by = v_uid,
    guessed_index = p_guessed_index,
    is_correct = (p_guessed_index = v_trivia.correct_index),
    answered_at = v_now
  where id = p_trivia_id
  returning * into v_trivia;

  return v_trivia;
end;
$$;

-- Lock down RPC execution to authenticated users only
revoke all on function public.get_or_create_daily_prompt(date) from public, anon;
grant execute on function public.get_or_create_daily_prompt(date) to authenticated;

revoke all on function public.submit_daily_answer(uuid, text) from public, anon;
grant execute on function public.submit_daily_answer(uuid, text) to authenticated;

revoke all on function public.create_likely_round(text) from public, anon;
grant execute on function public.create_likely_round(text) to authenticated;

revoke all on function public.submit_likely_vote(uuid, uuid) from public, anon;
grant execute on function public.submit_likely_vote(uuid, uuid) to authenticated;

revoke all on function public.answer_couple_trivia(uuid, smallint) from public, anon;
grant execute on function public.answer_couple_trivia(uuid, smallint) to authenticated;

-- -----------------------------------------------------------------------------
-- 5. Realtime Publication & Replica Identity (All Couple-Scoped Tables)
-- -----------------------------------------------------------------------------

alter table public.couple_daily_prompts replica identity full;
alter table public.daily_question_answers replica identity full;
alter table public.couple_streaks replica identity full;
alter table public.likely_rounds replica identity full;
alter table public.likely_votes replica identity full;
alter table public.couple_trivia replica identity full;

do $$
declare
  v_table text;
begin
  if exists (
    select 1 from pg_publication where pubname = 'supabase_realtime'
  ) then
    foreach v_table in array array[
      'couple_daily_prompts',
      'daily_question_answers',
      'couple_streaks',
      'likely_rounds',
      'likely_votes',
      'couple_trivia'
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
