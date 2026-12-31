-- ============================================================================
-- TRAP MASTER - online backend (Phase 17)
--
-- How to install:  Supabase dashboard > SQL Editor > New query > paste this whole file > Run.
-- Then do the same with supabase/level_limits.sql.
-- It is safe to run again (an update of the game may bring a new version of this file).
--
-- Safety design:
--   * Every table has Row Level Security switched ON and NO policy that lets the game write to it.
--     The game can only call the functions below. Each function checks who is calling.
--   * The key inside the game is the public "anon" key. The secret "service_role" key is never used.
-- ============================================================================

create schema if not exists extensions;

-- ----------------------------------------------------------------------------
-- tables
-- ----------------------------------------------------------------------------
create table if not exists public.profiles (
    user_id      uuid primary key references auth.users (id) on delete cascade,
    name         text not null,
    friend_code  text not null,
    character_id text not null default 'red',
    player_level int  not null default 1,
    banned       boolean not null default false,
    created_at   timestamptz not null default now(),
    updated_at   timestamptz not null default now(),
    constraint profiles_name_format check (name ~ '^[A-Za-z0-9_]{3,16}$'),
    constraint profiles_character_format check (character_id ~ '^[a-z0-9_]{1,24}$'),
    constraint profiles_level_range check (player_level between 1 and 1000)
);
create unique index if not exists profiles_name_lower on public.profiles (lower(name));
create unique index if not exists profiles_friend_code on public.profiles (friend_code);

create table if not exists public.cloud_saves (
    user_id    uuid primary key references auth.users (id) on delete cascade,
    data       text   not null,
    summary    jsonb  not null default '{}'::jsonb,
    progress   bigint not null default 0,
    saved_unix bigint not null default 0,
    updated_at timestamptz not null default now(),
    constraint cloud_saves_size check (char_length(data) <= 1500000)
);

-- what the server knows about every official level (made by tools/make_online_limits.py)
create table if not exists public.level_limits (
    level   int primary key,
    min_ms  int not null,
    start_x int,
    start_y int,
    exit_x  int,
    exit_y  int
);

-- best result of every player on every board:
--   time:<level>    fastest time (ms)
--   deaths:<level>  fewest deaths (value = deaths * 10000000 + time in ms)
--   daily:<day>     fastest time of the daily challenge level of that day
create table if not exists public.records (
    user_id    uuid not null references public.profiles (user_id) on delete cascade,
    board      text not null,
    value      bigint not null,
    deaths     int not null default 0,
    updated_at timestamptz not null default now(),
    primary key (user_id, board)
);
create index if not exists records_board_value on public.records (board, value);

-- points for the weekly ranking: one row for every level a player finished this week
create table if not exists public.weekly_points (
    user_id    uuid not null references public.profiles (user_id) on delete cascade,
    week       int  not null,
    level      int  not null,
    points     int  not null,
    created_at timestamptz not null default now(),
    primary key (user_id, week, level)
);
create index if not exists weekly_points_week on public.weekly_points (week);

-- the level of the daily challenge of a day (the first valid finish of that day sets it)
create table if not exists public.daily_levels (
    day   int primary key,
    level int not null
);

-- every score that came in, for the rate limit and for a look at suspicious runs
create table if not exists public.run_log (
    id         bigserial primary key,
    user_id    uuid not null references auth.users (id) on delete cascade,
    level      int not null,
    time_ms    int not null,
    deaths     int not null,
    daily_day  int,
    status     text not null,          -- ok / flagged
    reason     text not null default '',
    proof      jsonb,
    created_at timestamptz not null default now()
);
create index if not exists run_log_user_time on public.run_log (user_id, created_at desc);
create index if not exists run_log_status on public.run_log (status) where status = 'flagged';

create table if not exists public.friends (
    user_id   uuid not null references public.profiles (user_id) on delete cascade,
    friend_id uuid not null references public.profiles (user_id) on delete cascade,
    created_at timestamptz not null default now(),
    primary key (user_id, friend_id),
    constraint friends_not_self check (user_id <> friend_id)
);

create table if not exists public.shared_levels (
    id          uuid primary key default gen_random_uuid(),
    author_id   uuid not null references public.profiles (user_id) on delete cascade,
    name        text not null,
    world       int  not null default 1,
    code        text not null,
    bytes       int  not null default 0,
    downloads   int  not null default 0,
    likes       int  not null default 0,
    reports     int  not null default 0,
    hidden      boolean not null default false,
    created_at  timestamptz not null default now(),
    updated_at  timestamptz not null default now(),
    constraint shared_levels_name_len check (char_length(name) between 1 and 40),
    constraint shared_levels_code_size check (char_length(code) <= 700000)
);
create unique index if not exists shared_levels_author_name on public.shared_levels (author_id, lower(name));
create index if not exists shared_levels_new on public.shared_levels (created_at desc) where not hidden;
create index if not exists shared_levels_top on public.shared_levels (likes desc) where not hidden;

create table if not exists public.level_likes (
    level_id uuid not null references public.shared_levels (id) on delete cascade,
    user_id  uuid not null references public.profiles (user_id) on delete cascade,
    primary key (level_id, user_id)
);

create table if not exists public.level_reports (
    level_id   uuid not null references public.shared_levels (id) on delete cascade,
    user_id    uuid not null references public.profiles (user_id) on delete cascade,
    reason     text not null,
    created_at timestamptz not null default now(),
    primary key (level_id, user_id)
);

-- ----------------------------------------------------------------------------
-- Row Level Security: switched on everywhere, no write policies. Reading your own
-- profile and save is allowed; everything else goes through the functions.
-- ----------------------------------------------------------------------------
alter table public.profiles       enable row level security;
alter table public.cloud_saves    enable row level security;
alter table public.level_limits   enable row level security;
alter table public.records        enable row level security;
alter table public.weekly_points  enable row level security;
alter table public.daily_levels   enable row level security;
alter table public.run_log        enable row level security;
alter table public.friends        enable row level security;
alter table public.shared_levels  enable row level security;
alter table public.level_likes    enable row level security;
alter table public.level_reports  enable row level security;

drop policy if exists profiles_read_own on public.profiles;
create policy profiles_read_own on public.profiles for select to authenticated using (user_id = auth.uid());
drop policy if exists cloud_saves_read_own on public.cloud_saves;
create policy cloud_saves_read_own on public.cloud_saves for select to authenticated using (user_id = auth.uid());

-- ----------------------------------------------------------------------------
-- helpers
-- ----------------------------------------------------------------------------
create or replace function public.tm_day_now() returns int
language sql stable as $$ select floor(extract(epoch from now()) / 86400)::int $$;

create or replace function public.tm_new_friend_code() returns text
language plpgsql volatile as $$
declare
    alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    code text;
    i int;
begin
    loop
        code := '';
        for i in 1..8 loop
            code := code || substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1);
        end loop;
        exit when not exists (select 1 from public.profiles where friend_code = code);
    end loop;
    return code;
end $$;

create or replace function public.tm_profile_json(p public.profiles) returns jsonb
language sql immutable as $$
    select jsonb_build_object('user_id', p.user_id, 'name', p.name, 'friend_code', p.friend_code,
        'character_id', p.character_id, 'player_level', p.player_level)
$$;

-- ----------------------------------------------------------------------------
-- profile
-- ----------------------------------------------------------------------------
drop function if exists public.ensure_profile(text, text, int);
create or replace function public.ensure_profile(p_name text, p_character text default 'red', p_level int default 1)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
    uid uuid := auth.uid();
    prof public.profiles;
    clean text := btrim(coalesce(p_name, ''));
begin
    if uid is null then raise exception 'not_signed_in'; end if;
    select * into prof from public.profiles where user_id = uid;
    if found then return public.tm_profile_json(prof); end if;
    if clean !~ '^[A-Za-z0-9_]{3,16}$' then raise exception 'bad_name'; end if;
    if exists (select 1 from public.profiles where lower(name) = lower(clean)) then raise exception 'name_taken'; end if;
    insert into public.profiles (user_id, name, friend_code, character_id, player_level)
    values (uid, clean, public.tm_new_friend_code(),
            case when coalesce(p_character, '') ~ '^[a-z0-9_]{1,24}$' then p_character else 'red' end,
            least(greatest(coalesce(p_level, 1), 1), 1000))
    returning * into prof;
    return public.tm_profile_json(prof);
end $$;

drop function if exists public.get_profile();
create or replace function public.get_profile()
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare prof public.profiles;
begin
    if auth.uid() is null then raise exception 'not_signed_in'; end if;
    select * into prof from public.profiles where user_id = auth.uid();
    if not found then return null; end if;
    return public.tm_profile_json(prof);
end $$;

drop function if exists public.update_profile(text, text, int);
create or replace function public.update_profile(p_name text default null, p_character text default null, p_level int default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
    uid uuid := auth.uid();
    prof public.profiles;
    clean text := btrim(coalesce(p_name, ''));
begin
    if uid is null then raise exception 'not_signed_in'; end if;
    select * into prof from public.profiles where user_id = uid;
    if not found then raise exception 'no_profile'; end if;
    if p_name is not null and clean <> prof.name then
        if clean !~ '^[A-Za-z0-9_]{3,16}$' then raise exception 'bad_name'; end if;
        if exists (select 1 from public.profiles where lower(name) = lower(clean) and user_id <> uid) then
            raise exception 'name_taken';
        end if;
        prof.name := clean;
    end if;
    if p_character is not null and p_character ~ '^[a-z0-9_]{1,24}$' then prof.character_id := p_character; end if;
    if p_level is not null then prof.player_level := least(greatest(p_level, 1), 1000); end if;
    update public.profiles
       set name = prof.name, character_id = prof.character_id, player_level = prof.player_level, updated_at = now()
     where user_id = uid;
    return public.tm_profile_json(prof);
end $$;

-- ----------------------------------------------------------------------------
-- cloud save
-- ----------------------------------------------------------------------------
drop function if exists public.cloud_info();
create or replace function public.cloud_info()
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare c public.cloud_saves;
begin
    if auth.uid() is null then raise exception 'not_signed_in'; end if;
    select * into c from public.cloud_saves where user_id = auth.uid();
    if not found then return jsonb_build_object('exists', false); end if;
    return jsonb_build_object('exists', true, 'summary', c.summary, 'progress', c.progress,
        'saved_unix', c.saved_unix, 'stamp', floor(extract(epoch from c.updated_at))::bigint);
end $$;

drop function if exists public.cloud_get();
create or replace function public.cloud_get()
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare c public.cloud_saves;
begin
    if auth.uid() is null then raise exception 'not_signed_in'; end if;
    select * into c from public.cloud_saves where user_id = auth.uid();
    if not found then return jsonb_build_object('exists', false); end if;
    return jsonb_build_object('exists', true, 'data', c.data, 'summary', c.summary, 'progress', c.progress,
        'saved_unix', c.saved_unix, 'stamp', floor(extract(epoch from c.updated_at))::bigint);
end $$;

drop function if exists public.cloud_put(text, jsonb, bigint, bigint);
create or replace function public.cloud_put(p_data text, p_summary jsonb, p_progress bigint, p_saved_unix bigint)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
    uid uuid := auth.uid();
    old_at timestamptz;
    stamp bigint;
begin
    if uid is null then raise exception 'not_signed_in'; end if;
    if p_data is null or char_length(p_data) < 20 or char_length(p_data) > 1500000 then raise exception 'bad_save'; end if;
    if left(p_data, 4) <> 'TM2.' then raise exception 'bad_save'; end if;
    select updated_at into old_at from public.cloud_saves where user_id = uid;
    if old_at is not null and old_at > now() - interval '4 seconds' then raise exception 'too_fast'; end if;
    insert into public.cloud_saves (user_id, data, summary, progress, saved_unix, updated_at)
    values (uid, p_data, coalesce(p_summary, '{}'::jsonb), coalesce(p_progress, 0), coalesce(p_saved_unix, 0), now())
    on conflict (user_id) do update
        set data = excluded.data, summary = excluded.summary, progress = excluded.progress,
            saved_unix = excluded.saved_unix, updated_at = excluded.updated_at;
    select floor(extract(epoch from updated_at))::bigint into stamp from public.cloud_saves where user_id = uid;
    return jsonb_build_object('ok', true, 'stamp', stamp);
end $$;

-- ----------------------------------------------------------------------------
-- 17.6 a finished level comes in (score + check)
--   p_proof = {"n": samples, "dur": ms, "ex": x, "ey": y, "step": biggest jump between two
--              samples in px, "ver": game version}  made from the recording of the run
-- A run that cannot be true is refused (error). A run that looks strange is kept but hidden
-- until somebody looks at it (status "flagged"). Everything else goes on the boards.
-- ----------------------------------------------------------------------------
drop function if exists public.submit_run(int, int, int, int, jsonb);
create or replace function public.submit_run(p_level int, p_time_ms int, p_deaths int, p_daily_day int, p_proof jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
    uid uuid := auth.uid();
    prof public.profiles;
    lim public.level_limits;
    today int := public.tm_day_now();
    wk int := floor((public.tm_day_now() + 3) / 7.0)::int;
    min_ms int;
    flag_reason text := '';
    has_proof boolean := (p_proof is not null and jsonb_typeof(p_proof) = 'object' and p_proof ? 'n');
    n numeric; dur numeric; ex numeric; ey numeric; step numeric;
    t_board text := 'time:' || p_level;
    d_board text := 'deaths:' || p_level;
    d_value bigint;
    old_value bigint;
    improved boolean := false;
    daily_level int;
    daily_ok boolean := false;
    pts int;
    old_pts int;
    my_rank int;
    log_id bigint;
begin
    if uid is null then raise exception 'not_signed_in'; end if;
    select * into prof from public.profiles where user_id = uid;
    if not found then raise exception 'no_profile'; end if;
    if prof.banned then raise exception 'banned'; end if;
    if p_level is null or p_level < 1 or p_level > 111 then raise exception 'bad_level'; end if;
    if p_time_ms is null or p_time_ms < 500 or p_time_ms > 7200000 then raise exception 'bad_time'; end if;
    if p_deaths is null or p_deaths < 0 or p_deaths > 100000 then raise exception 'bad_deaths'; end if;

    -- rate limit: one score every 2 seconds, 600 a day
    if exists (select 1 from public.run_log where user_id = uid and created_at > now() - interval '2 seconds') then
        raise exception 'too_fast';
    end if;
    if (select count(*) from public.run_log where user_id = uid and created_at > now() - interval '1 day') >= 600 then
        raise exception 'too_many';
    end if;
    if random() < 0.02 then
        delete from public.run_log where created_at < now() - interval '45 days' and status = 'ok';
    end if;

    -- 1. the time must be possible
    select * into lim from public.level_limits where level = p_level;
    min_ms := case when found then lim.min_ms else 1500 end;
    if p_time_ms < min_ms then raise exception 'impossible_time'; end if;

    -- 2. the recording of the run must fit the result
    if not has_proof then
        flag_reason := 'no_proof';
    else
        begin
            n    := coalesce((p_proof ->> 'n')::numeric, 0);
            dur  := coalesce((p_proof ->> 'dur')::numeric, 0);
            ex   := (p_proof ->> 'ex')::numeric;
            ey   := (p_proof ->> 'ey')::numeric;
            step := coalesce((p_proof ->> 'step')::numeric, 0);
        exception when others then
            raise exception 'bad_proof';
        end;
        if dur > p_time_ms + 3000 then raise exception 'bad_proof'; end if;
        if n < 4 then
            flag_reason := 'short_proof';
        elsif abs(n * 1000.0 / 30.0 - dur) > 1500 then
            flag_reason := 'proof_mismatch';
        elsif step > 900 then
            flag_reason := 'big_jump';
        elsif lim.exit_x is not null and ex is not null and ey is not null
              and sqrt(power(ex - lim.exit_x, 2) + power(ey - lim.exit_y, 2)) > 450 then
            flag_reason := 'far_from_exit';
        end if;
    end if;

    if flag_reason <> '' then
        insert into public.run_log (user_id, level, time_ms, deaths, daily_day, status, reason, proof)
        values (uid, p_level, p_time_ms, p_deaths, p_daily_day, 'flagged', flag_reason, p_proof);
        return jsonb_build_object('status', 'flagged', 'reason', flag_reason);
    end if;

    insert into public.run_log (user_id, level, time_ms, deaths, daily_day, status, reason, proof)
    values (uid, p_level, p_time_ms, p_deaths, p_daily_day, 'ok', '', p_proof)
    returning id into log_id;

    perform public.tm_apply_run(uid, p_level, p_time_ms, p_deaths, p_daily_day);

    select count(*) + 1 into my_rank from public.records r
      join public.profiles pr on pr.user_id = r.user_id and not pr.banned
     where r.board = t_board
       and r.value < (select value from public.records where user_id = uid and board = t_board);

    select points into pts from public.weekly_points where user_id = uid and week = wk and level = p_level;
    return jsonb_build_object('status', 'ok', 'rank', my_rank, 'weekly_points', coalesce(pts, 0),
        'log_id', log_id);
end $$;

-- puts a checked run on the boards (also used when somebody approves a flagged run)
create or replace function public.tm_apply_run(p_uid uuid, p_level int, p_time_ms int, p_deaths int, p_daily_day int)
returns void language plpgsql security definer set search_path = public as $$
declare
    today int := public.tm_day_now();
    wk int := floor((public.tm_day_now() + 3) / 7.0)::int;
    t_board text := 'time:' || p_level;
    d_board text := 'deaths:' || p_level;
    d_value bigint := p_deaths::bigint * 10000000 + least(p_time_ms, 9999999);
    old_value bigint;
    daily_level int;
    pts int;
    old_pts int;
begin
    -- fastest time
    select value into old_value from public.records where user_id = p_uid and board = t_board;
    if old_value is null or p_time_ms < old_value then
        insert into public.records (user_id, board, value, deaths, updated_at)
        values (p_uid, t_board, p_time_ms, p_deaths, now())
        on conflict (user_id, board) do update
            set value = excluded.value, deaths = excluded.deaths, updated_at = excluded.updated_at;
    end if;
    -- fewest deaths (then fastest)
    select value into old_value from public.records where user_id = p_uid and board = d_board;
    if old_value is null or d_value < old_value then
        insert into public.records (user_id, board, value, deaths, updated_at)
        values (p_uid, d_board, d_value, p_deaths, now())
        on conflict (user_id, board) do update
            set value = excluded.value, deaths = excluded.deaths, updated_at = excluded.updated_at;
    end if;
    -- weekly points: once for every level and week, the better one stays
    pts := 10 + least(p_level, 100) + case when p_deaths = 0 then 10 else 0 end;
    select points into old_pts from public.weekly_points where user_id = p_uid and week = wk and level = p_level;
    if old_pts is null then
        insert into public.weekly_points (user_id, week, level, points) values (p_uid, wk, p_level, pts);
    elsif pts > old_pts then
        update public.weekly_points set points = pts where user_id = p_uid and week = wk and level = p_level;
    end if;
    -- the daily challenge: the first valid finish of a day fixes its level
    if p_daily_day is not null and abs(p_daily_day - today) <= 1 and p_level between 1 and 100 then
        insert into public.daily_levels (day, level) values (p_daily_day, p_level) on conflict (day) do nothing;
        select level into daily_level from public.daily_levels where day = p_daily_day;
        if daily_level = p_level then
            select value into old_value from public.records where user_id = p_uid and board = 'daily:' || p_daily_day;
            if old_value is null or p_time_ms < old_value then
                insert into public.records (user_id, board, value, deaths, updated_at)
                values (p_uid, 'daily:' || p_daily_day, p_time_ms, p_deaths, now())
                on conflict (user_id, board) do update
                    set value = excluded.value, deaths = excluded.deaths, updated_at = excluded.updated_at;
            end if;
        end if;
    end if;
end $$;

-- only the dashboard (SQL editor) may use these two
revoke all on function public.tm_apply_run(uuid, int, int, int, int) from public, anon, authenticated;

-- A person looked at a flagged run and it is fine:  select public.approve_run(123);
create or replace function public.approve_run(p_log_id bigint) returns text
language plpgsql security definer set search_path = public as $$
declare r public.run_log;
begin
    select * into r from public.run_log where id = p_log_id and status = 'flagged';
    if not found then return 'no such flagged run'; end if;
    perform public.tm_apply_run(r.user_id, r.level, r.time_ms, r.deaths, r.daily_day);
    update public.run_log set status = 'ok', reason = reason || ' (approved)' where id = p_log_id;
    return 'approved';
end $$;
revoke all on function public.approve_run(bigint) from public, anon, authenticated;

-- ----------------------------------------------------------------------------
-- 17.4 / 17.5 / 17.7 leaderboards
--   p_board: overall | time:<level> | deaths:<level> | daily:<day> | week:<week>
--   p_scope: global | friends
-- Returns the first p_limit rows and your own row (even when you are further down).
-- ----------------------------------------------------------------------------
drop function if exists public.leaderboard(text, text, int);
create or replace function public.leaderboard(p_board text, p_scope text default 'global', p_limit int default 50)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
    uid uuid := auth.uid();
    lim int := least(greatest(coalesce(p_limit, 50), 1), 100);
    wk_n int := -1;
    res jsonb;
begin
    if p_scope is null or p_scope not in ('global', 'friends') then raise exception 'bad_scope'; end if;
    if p_scope = 'friends' and uid is null then raise exception 'not_signed_in'; end if;
    if p_board is null or not (p_board = 'overall' or p_board ~ '^(time|deaths):[0-9]{1,3}$' or p_board ~ '^(daily|week):[0-9]{1,6}$') then
        raise exception 'bad_board';
    end if;
    if p_board like 'week:%' then wk_n := substring(p_board from 6)::int; end if;

    select coalesce(jsonb_agg(jsonb_build_object(
               'rank', x.rk, 'user_id', x.uid_, 'name', x.pname, 'value', x.v, 'extra', x.e,
               'level', x.plevel, 'is_me', coalesce(x.uid_ = uid, false)) order by x.rk), '[]'::jsonb)
      into res
      from (
        select row_number() over (order by s.k, s.k2, s.uid_) as rk, s.uid_, pr.name as pname,
               pr.player_level as plevel, s.v, s.e
          from (
            select r.user_id as uid_, r.value as v, r.deaths::bigint as e, r.value as k,
                   extract(epoch from r.updated_at)::numeric as k2
              from public.records r
             where r.board = p_board and p_board <> 'overall' and p_board not like 'week:%'
            union all
            select w.user_id, sum(w.points)::bigint, count(*)::bigint, -sum(w.points)::bigint,
                   extract(epoch from max(w.created_at))::numeric
              from public.weekly_points w
             where p_board like 'week:%' and w.week = wk_n
             group by w.user_id
            union all
            select r.user_id, count(*)::bigint, sum(r.value)::bigint, -count(*)::bigint, sum(r.value)::numeric
              from public.records r
             where p_board = 'overall' and r.board like 'time:%'
             group by r.user_id
          ) s
          join public.profiles pr on pr.user_id = s.uid_
         where not pr.banned
           and (p_scope = 'global' or s.uid_ = uid
                or exists (select 1 from public.friends f where f.user_id = uid and f.friend_id = s.uid_))
      ) x
     where x.rk <= lim or x.uid_ = uid;
    return res;
end $$;

-- the daily challenge level the server knows for a day (null = nobody finished it yet)
drop function if exists public.daily_level(int);
create or replace function public.daily_level(p_day int)
returns int language sql stable security definer set search_path = public as $$
    select level from public.daily_levels where day = p_day
$$;

-- ----------------------------------------------------------------------------
-- friends (you follow somebody with their friend code; no approval needed)
-- ----------------------------------------------------------------------------
drop function if exists public.add_friend(text);
create or replace function public.add_friend(p_code text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
    uid uuid := auth.uid();
    other public.profiles;
begin
    if uid is null then raise exception 'not_signed_in'; end if;
    select * into other from public.profiles where friend_code = upper(btrim(coalesce(p_code, ''))) and not banned;
    if not found then raise exception 'no_such_friend'; end if;
    if other.user_id = uid then raise exception 'self_friend'; end if;
    if (select count(*) from public.friends where user_id = uid) >= 100 then raise exception 'too_many_friends'; end if;
    insert into public.friends (user_id, friend_id) values (uid, other.user_id) on conflict do nothing;
    return jsonb_build_object('user_id', other.user_id, 'name', other.name);
end $$;

drop function if exists public.remove_friend(uuid);
create or replace function public.remove_friend(p_friend uuid)
returns boolean language plpgsql security definer set search_path = public as $$
begin
    if auth.uid() is null then raise exception 'not_signed_in'; end if;
    delete from public.friends where user_id = auth.uid() and friend_id = p_friend;
    return true;
end $$;

drop function if exists public.list_friends();
create or replace function public.list_friends()
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
    if auth.uid() is null then raise exception 'not_signed_in'; end if;
    return coalesce((
        select jsonb_agg(jsonb_build_object('user_id', p.user_id, 'name', p.name, 'player_level', p.player_level,
                                            'character_id', p.character_id) order by lower(p.name))
          from public.friends f join public.profiles p on p.user_id = f.friend_id
         where f.user_id = auth.uid() and not p.banned), '[]'::jsonb);
end $$;

-- ----------------------------------------------------------------------------
-- 16.7 / 16.8 online levels (made in the level editor) + reports
-- ----------------------------------------------------------------------------
drop function if exists public.share_level(text, text, int);
create or replace function public.share_level(p_name text, p_code text, p_world int)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
    uid uuid := auth.uid();
    prof public.profiles;
    clean text := btrim(coalesce(p_name, ''));
    new_id uuid;
begin
    if uid is null then raise exception 'not_signed_in'; end if;
    select * into prof from public.profiles where user_id = uid;
    if not found then raise exception 'no_profile'; end if;
    if prof.banned then raise exception 'banned'; end if;
    if char_length(clean) < 1 or char_length(clean) > 40 then raise exception 'bad_level_name'; end if;
    if p_code is null or left(p_code, 7) <> 'TMLVL1:' or char_length(p_code) > 700000 or char_length(p_code) < 30 then
        raise exception 'bad_level_code';
    end if;
    if (select count(*) from public.shared_levels where author_id = uid and created_at > now() - interval '1 day') >= 10 then
        raise exception 'too_many_uploads';
    end if;
    if not exists (select 1 from public.shared_levels where author_id = uid and lower(name) = lower(clean))
       and (select count(*) from public.shared_levels where author_id = uid) >= 30 then
        raise exception 'level_limit';
    end if;
    insert into public.shared_levels (author_id, name, world, code, bytes)
    values (uid, clean, least(greatest(coalesce(p_world, 1), 1), 5), p_code, char_length(p_code))
    on conflict (author_id, lower(name)) do update
        set code = excluded.code, bytes = excluded.bytes, world = excluded.world, updated_at = now()
    returning id into new_id;
    return jsonb_build_object('id', new_id);
end $$;

drop function if exists public.list_levels(text, int, int);
create or replace function public.list_levels(p_sort text default 'new', p_limit int default 20, p_offset int default 0)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
    uid uuid := auth.uid();
    lim int := least(greatest(coalesce(p_limit, 20), 1), 50);
    off int := greatest(coalesce(p_offset, 0), 0);
begin
    return coalesce((
        select jsonb_agg(jsonb_build_object(
                   'id', y.id, 'name', y.name, 'author', y.author, 'world', y.world, 'downloads', y.downloads,
                   'likes', y.likes, 'bytes', y.bytes, 'created_at', y.created_at,
                   'mine', y.author_id = uid, 'liked', y.liked) order by y.ord1 desc, y.ord2 desc)
          from (
            select l.id, l.name, p.name as author, l.author_id, l.world, l.downloads, l.likes, l.bytes, l.created_at,
                   exists (select 1 from public.level_likes k where k.level_id = l.id and k.user_id = uid) as liked,
                   case when p_sort = 'top' then l.likes when p_sort = 'popular' then l.downloads else 0 end as ord1,
                   extract(epoch from l.created_at) as ord2
              from public.shared_levels l join public.profiles p on p.user_id = l.author_id
             where not l.hidden and not p.banned
             order by case when p_sort = 'top' then l.likes when p_sort = 'popular' then l.downloads else 0 end desc,
                      l.created_at desc
             limit lim offset off
          ) y), '[]'::jsonb);
end $$;

drop function if exists public.my_levels();
create or replace function public.my_levels()
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
    if auth.uid() is null then raise exception 'not_signed_in'; end if;
    return coalesce((
        select jsonb_agg(jsonb_build_object('id', l.id, 'name', l.name, 'world', l.world, 'downloads', l.downloads,
                   'likes', l.likes, 'bytes', l.bytes, 'created_at', l.created_at, 'hidden', l.hidden, 'mine', true)
                   order by l.created_at desc)
          from public.shared_levels l where l.author_id = auth.uid()), '[]'::jsonb);
end $$;

drop function if exists public.download_level(uuid);
create or replace function public.download_level(p_id uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare l public.shared_levels;
begin
    select * into l from public.shared_levels where id = p_id and (not hidden or author_id = auth.uid());
    if not found then raise exception 'level_not_found'; end if;
    update public.shared_levels set downloads = downloads + 1 where id = p_id;
    return jsonb_build_object('id', l.id, 'name', l.name, 'code', l.code);
end $$;

drop function if exists public.like_level(uuid);
create or replace function public.like_level(p_id uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
    uid uuid := auth.uid();
    now_liked boolean;
    total int;
begin
    if uid is null then raise exception 'not_signed_in'; end if;
    if not exists (select 1 from public.shared_levels where id = p_id and not hidden) then raise exception 'level_not_found'; end if;
    if exists (select 1 from public.level_likes where level_id = p_id and user_id = uid) then
        delete from public.level_likes where level_id = p_id and user_id = uid;
        now_liked := false;
    else
        insert into public.level_likes (level_id, user_id) values (p_id, uid);
        now_liked := true;
    end if;
    update public.shared_levels set likes = (select count(*) from public.level_likes where level_id = p_id) where id = p_id
    returning likes into total;
    return jsonb_build_object('liked', now_liked, 'likes', total);
end $$;

drop function if exists public.report_level(uuid, text);
create or replace function public.report_level(p_id uuid, p_reason text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
    uid uuid := auth.uid();
    total int;
begin
    if uid is null then raise exception 'not_signed_in'; end if;
    if not exists (select 1 from public.shared_levels where id = p_id) then raise exception 'level_not_found'; end if;
    insert into public.level_reports (level_id, user_id, reason)
    values (p_id, uid, left(coalesce(p_reason, 'other'), 40))
    on conflict (level_id, user_id) do update set reason = excluded.reason, created_at = now();
    select count(*) into total from public.level_reports where level_id = p_id;
    -- three different players are enough to hide a level until somebody looks at it
    update public.shared_levels set reports = total, hidden = (hidden or total >= 3) where id = p_id;
    return jsonb_build_object('reports', total);
end $$;

drop function if exists public.delete_level(uuid);
create or replace function public.delete_level(p_id uuid)
returns boolean language plpgsql security definer set search_path = public as $$
begin
    if auth.uid() is null then raise exception 'not_signed_in'; end if;
    delete from public.shared_levels where id = p_id and author_id = auth.uid();
    return found;
end $$;

-- ----------------------------------------------------------------------------
-- the player deletes the account (Google Play wants this inside the app)
-- ----------------------------------------------------------------------------
drop function if exists public.delete_account();
create or replace function public.delete_account()
returns boolean language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid();
begin
    if uid is null then raise exception 'not_signed_in'; end if;
    delete from auth.users where id = uid;       -- everything else follows by "on delete cascade"
    return true;
end $$;

-- ----------------------------------------------------------------------------
-- who may call what
-- ----------------------------------------------------------------------------
revoke all on all functions in schema public from public;
grant execute on function public.leaderboard(text, text, int)        to anon, authenticated;
grant execute on function public.daily_level(int)                    to anon, authenticated;
grant execute on function public.list_levels(text, int, int)         to anon, authenticated;
grant execute on function public.download_level(uuid)                to anon, authenticated;
grant execute on function public.ensure_profile(text, text, int)     to authenticated;
grant execute on function public.get_profile()                       to authenticated;
grant execute on function public.update_profile(text, text, int)     to authenticated;
grant execute on function public.cloud_info()                        to authenticated;
grant execute on function public.cloud_get()                         to authenticated;
grant execute on function public.cloud_put(text, jsonb, bigint, bigint) to authenticated;
grant execute on function public.submit_run(int, int, int, int, jsonb)  to authenticated;
grant execute on function public.add_friend(text)                    to authenticated;
grant execute on function public.remove_friend(uuid)                 to authenticated;
grant execute on function public.list_friends()                      to authenticated;
grant execute on function public.share_level(text, text, int)        to authenticated;
grant execute on function public.my_levels()                         to authenticated;
grant execute on function public.like_level(uuid)                    to authenticated;
grant execute on function public.report_level(uuid, text)            to authenticated;
grant execute on function public.delete_level(uuid)                  to authenticated;
grant execute on function public.delete_account()                    to authenticated;


-- ----------------------------------------------------------------------------
-- wallet and withdrawal requests (v0.21.0)
-- 1 USD for every level 1-110 with a server-checked finish time (table records); 110 USD to withdraw.
-- YOU pay by hand: look at public.withdrawals (status 'pending'), send the money, set the status to 'paid'
-- (or 'rejected': rejected amounts count as unpaid again).
-- ----------------------------------------------------------------------------
create table if not exists public.withdrawals (
    id         bigserial primary key,
    user_id    uuid not null references public.profiles (user_id) on delete cascade,
    method     text not null,
    account    text not null,
    amount     int  not null check (amount > 0),
    status     text not null default 'pending' check (status in ('pending', 'paid', 'rejected')),
    created_at timestamptz not null default now()
);
alter table public.withdrawals enable row level security;       -- no policy: only the functions below can touch it

create or replace function public.tm_wallet(p_uid uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
    finished int;
    taken int;
begin
    select count(*) into finished from public.records
     where user_id = p_uid and board ~ '^time:([1-9]|[1-9][0-9]|10[0-9]|110)$';
    select coalesce(sum(amount), 0) into taken from public.withdrawals
     where user_id = p_uid and status <> 'rejected';
    return jsonb_build_object('levels', finished, 'earned', finished, 'requested', taken,
                              'balance', greatest(finished - taken, 0), 'minimum', 110);
end $$;

create or replace function public.wallet_info()
returns jsonb language plpgsql security definer set search_path = public as $$
begin
    if auth.uid() is null then raise exception 'not_signed_in'; end if;
    return public.tm_wallet(auth.uid());
end $$;

create or replace function public.request_withdrawal(p_method text, p_account text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
    uid uuid := auth.uid();
    w jsonb;
    amt int;
begin
    if uid is null then raise exception 'not_signed_in'; end if;
    if exists (select 1 from public.profiles where user_id = uid and banned) then raise exception 'banned'; end if;
    if p_method not in ('bkash', 'nagad', 'rocket', 'bank', 'paypal', 'payoneer', 'card', 'binance', 'exness') then
        raise exception 'bad_method';
    end if;
    if char_length(btrim(p_account)) < 4 or char_length(p_account) > 80 then raise exception 'bad_account'; end if;
    if exists (select 1 from public.withdrawals where user_id = uid and status = 'pending') then
        raise exception 'request_pending';
    end if;
    w := public.tm_wallet(uid);
    amt := (w ->> 'balance')::int;
    if amt < 110 then raise exception 'below_minimum'; end if;
    insert into public.withdrawals (user_id, method, account, amount) values (uid, p_method, btrim(p_account), amt);
    return public.tm_wallet(uid);
end $$;

revoke all on function public.tm_wallet(uuid) from public, anon, authenticated;
revoke all on function public.wallet_info() from public, anon;
revoke all on function public.request_withdrawal(text, text) from public, anon;
grant execute on function public.wallet_info() to authenticated;
grant execute on function public.request_withdrawal(text, text) to authenticated;


notify pgrst, 'reload schema';
