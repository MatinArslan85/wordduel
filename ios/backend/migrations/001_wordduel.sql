-- WordDuel online backend: global daily leaderboard + asynchronous online duels.
-- Design: no Supabase Auth and no personal data. A device generates a random player id + secret;
-- only sha256(secret) is stored. Tables are closed to the API (RLS on, no policies); the app talks
-- exclusively to SECURITY DEFINER functions that validate input and the secret.

create extension if not exists pgcrypto with schema extensions;

create table if not exists public.players (
  id uuid primary key,
  secret_hash text not null,
  name text not null check (char_length(name) between 1 and 24),
  created_at timestamptz not null default now()
);

create table if not exists public.daily_results (
  player_id uuid not null references public.players(id) on delete cascade,
  day int not null check (day between 1 and 100000),
  lang text not null check (lang in ('en','az','tr','ru','es','de','fr')),
  win boolean not null,
  secs int not null check (secs between 1 and 300),
  hints int not null check (hints between 0 and 30),
  points int not null check (points between 0 and 20),
  created_at timestamptz not null default now(),
  primary key (player_id, day, lang)
);
create index if not exists daily_results_board_idx on public.daily_results (day, lang, points desc);

create table if not exists public.duels (
  code text primary key check (code ~ '^[A-Z2-9]{6}$'),
  lang text not null check (lang in ('en','az','tr','ru','es','de','fr')),
  deck text[] not null check (cardinality(deck) between 3 and 12),
  host_id uuid not null references public.players(id) on delete cascade,
  guest_id uuid references public.players(id) on delete set null,
  host_score int check (host_score between 0 and 2000),
  guest_score int check (guest_score between 0 and 2000),
  host_found int check (host_found between 0 and 12),
  guest_found int check (guest_found between 0 and 12),
  created_at timestamptz not null default now()
);
create index if not exists duels_host_idx on public.duels (host_id, created_at desc);
create index if not exists duels_guest_idx on public.duels (guest_id);

alter table public.players enable row level security;
alter table public.daily_results enable row level security;
alter table public.duels enable row level security;
revoke all on public.players, public.daily_results, public.duels from anon, authenticated;

-- ---------- internal helpers (not callable from the API) ----------
create or replace function public.wd_check(p_id uuid, p_secret text) returns void
language plpgsql security definer set search_path = public, extensions as $$
begin
  if p_id is null or p_secret is null or not exists (
    select 1 from public.players where id = p_id and secret_hash = encode(digest(p_secret, 'sha256'), 'hex')
  ) then
    raise exception 'unauthorized' using errcode = '28000';
  end if;
end $$;

create or replace function public.wd_today() returns int
language sql stable set search_path = public as $$ select (current_date - date '2026-01-01') + 1 $$;

-- ---------- API ----------
create or replace function public.wd_register(p_id uuid, p_secret text, p_name text) returns void
language plpgsql security definer set search_path = public, extensions as $$
declare
  h text;
  n text;
begin
  if p_id is null or p_secret is null or char_length(p_secret) < 32 then raise exception 'invalid_secret' using errcode = '22023'; end if;
  h := encode(digest(p_secret, 'sha256'), 'hex');
  n := left(btrim(regexp_replace(coalesce(p_name, ''), '[[:cntrl:]]', '', 'g')), 24);
  if n = '' then n := 'Player'; end if;
  insert into public.players (id, secret_hash, name) values (p_id, h, n)
  on conflict (id) do update set name = excluded.name where public.players.secret_hash = h;
  perform public.wd_check(p_id, p_secret);
end $$;

create or replace function public.wd_submit_daily(p_id uuid, p_secret text, p_day int, p_lang text, p_win boolean, p_secs int, p_hints int)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare pts int;
begin
  perform public.wd_check(p_id, p_secret);
  if p_day is null or abs(p_day - public.wd_today()) > 2 then raise exception 'bad_day' using errcode = '22023'; end if;
  if p_secs is null or p_secs < 1 or p_secs > 300 or p_hints is null or p_hints < 0 or p_hints > 30 then raise exception 'bad_result' using errcode = '22023'; end if;
  pts := case when p_win then greatest(1, 10 - p_hints * 2) + case when p_secs <= 20 then 3 when p_secs <= 45 then 1 else 0 end else 0 end;
  -- the first submission for a day stands: no re-rolls
  insert into public.daily_results (player_id, day, lang, win, secs, hints, points)
  values (p_id, p_day, p_lang, p_win, p_secs, p_hints, pts)
  on conflict (player_id, day, lang) do nothing;
end $$;

create or replace function public.wd_daily_board(p_day int, p_lang text, p_me uuid default null, p_limit int default 50)
returns table (rank bigint, name text, win boolean, secs int, hints int, points int, is_me boolean)
language sql stable security definer set search_path = public as $$
  select rank() over (order by (not r.win), r.hints, r.secs) as rank, p.name, r.win, r.secs, r.hints, r.points, (p.id = p_me) as is_me
  from public.daily_results r join public.players p on p.id = r.player_id
  where r.day = p_day and r.lang = p_lang
  order by 1, r.secs
  limit least(greatest(coalesce(p_limit, 50), 1), 100)
$$;

create or replace function public.wd_weekly_board(p_day int, p_lang text, p_me uuid default null, p_limit int default 50)
returns table (rank bigint, name text, total bigint, days bigint, is_me boolean)
language sql stable security definer set search_path = public as $$
  select rank() over (order by sum(r.points) desc) as rank, p.name, sum(r.points) as total, count(*) as days, bool_or(p.id = p_me) as is_me
  from public.daily_results r join public.players p on p.id = r.player_id
  where r.lang = p_lang and r.day between p_day - 6 and p_day
  group by p.id, p.name
  order by total desc, days desc
  limit least(greatest(coalesce(p_limit, 50), 1), 100)
$$;

create or replace function public.wd_create_duel(p_id uuid, p_secret text, p_lang text, p_deck text[]) returns text
language plpgsql security definer set search_path = public, extensions as $$
declare
  alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  c text;
  tries int := 0;
  w text;
begin
  perform public.wd_check(p_id, p_secret);
  if p_lang not in ('en','az','tr','ru','es','de','fr') then raise exception 'bad_lang' using errcode = '22023'; end if;
  if p_deck is null or cardinality(p_deck) not between 3 and 12 then raise exception 'bad_deck' using errcode = '22023'; end if;
  foreach w in array p_deck loop
    if w !~ '^[a-z]{2,20}$' then raise exception 'bad_deck' using errcode = '22023'; end if;
  end loop;
  delete from public.duels where created_at < now() - interval '24 hours';
  if (select count(*) from public.duels where host_id = p_id and created_at > now() - interval '2 hours') >= 10 then
    raise exception 'too_many_duels' using errcode = '54000';
  end if;
  loop
    c := '';
    for i in 1..6 loop
      c := c || substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1);
    end loop;
    begin
      insert into public.duels (code, lang, deck, host_id) values (c, p_lang, p_deck, p_id);
      return c;
    exception when unique_violation then
      tries := tries + 1;
      if tries > 8 then raise exception 'try_again' using errcode = '40001'; end if;
    end;
  end loop;
end $$;

create or replace function public.wd_join_duel(p_id uuid, p_secret text, p_code text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare d public.duels; hn text;
begin
  perform public.wd_check(p_id, p_secret);
  select * into d from public.duels where code = upper(btrim(p_code)) and created_at > now() - interval '24 hours' for update;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  if d.host_id <> p_id then
    if d.guest_id is null then update public.duels set guest_id = p_id where code = d.code;
    elsif d.guest_id <> p_id then raise exception 'full' using errcode = '23505';
    end if;
  end if;
  select name into hn from public.players where id = d.host_id;
  return json_build_object('code', d.code, 'lang', d.lang, 'deck', d.deck, 'host_name', hn);
end $$;

create or replace function public.wd_duel_state(p_code text, p_me uuid default null) returns json
language sql stable security definer set search_path = public as $$
  select json_build_object(
    'code', d.code, 'lang', d.lang,
    'host_name', (select name from public.players where id = d.host_id),
    'guest_name', (select name from public.players where id = d.guest_id),
    'host_score', d.host_score, 'guest_score', d.guest_score,
    'host_found', d.host_found, 'guest_found', d.guest_found,
    'cards', cardinality(d.deck),
    'me', case when p_me is null then null when d.host_id = p_me then 'host' when d.guest_id = p_me then 'guest' else null end)
  from public.duels d where d.code = upper(btrim(p_code))
$$;

create or replace function public.wd_submit_duel(p_id uuid, p_secret text, p_code text, p_score int, p_found int) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare d public.duels;
begin
  perform public.wd_check(p_id, p_secret);
  if p_score is null or p_score < 0 or p_score > 2000 or p_found is null or p_found < 0 or p_found > 12 then raise exception 'bad_score' using errcode = '22023'; end if;
  select * into d from public.duels where code = upper(btrim(p_code)) for update;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  if p_found > cardinality(d.deck) then raise exception 'bad_score' using errcode = '22023'; end if;
  if d.host_id = p_id then
    if d.host_score is null then update public.duels set host_score = p_score, host_found = p_found where code = d.code; end if;
  elsif d.guest_id = p_id then
    if d.guest_score is null then update public.duels set guest_score = p_score, guest_found = p_found where code = d.code; end if;
  else
    raise exception 'not_participant' using errcode = '42501';
  end if;
  return public.wd_duel_state(d.code, p_id);
end $$;

-- Privacy: a player can erase everything the server knows about them.
create or replace function public.wd_delete_me(p_id uuid, p_secret text) returns void
language plpgsql security definer set search_path = public, extensions as $$
begin
  perform public.wd_check(p_id, p_secret);
  delete from public.players where id = p_id;      -- cascades to results and duels
end $$;

-- Only the public API functions are executable by the app.
revoke all on function public.wd_check(uuid, text), public.wd_today() from public, anon, authenticated;
revoke all on function public.wd_register(uuid, text, text), public.wd_submit_daily(uuid, text, int, text, boolean, int, int),
  public.wd_daily_board(int, text, uuid, int), public.wd_weekly_board(int, text, uuid, int),
  public.wd_create_duel(uuid, text, text, text[]), public.wd_join_duel(uuid, text, text),
  public.wd_duel_state(text, uuid), public.wd_submit_duel(uuid, text, text, int, int), public.wd_delete_me(uuid, text) from public;
grant execute on function public.wd_register(uuid, text, text), public.wd_submit_daily(uuid, text, int, text, boolean, int, int),
  public.wd_daily_board(int, text, uuid, int), public.wd_weekly_board(int, text, uuid, int),
  public.wd_create_duel(uuid, text, text, text[]), public.wd_join_duel(uuid, text, text),
  public.wd_duel_state(text, uuid), public.wd_submit_duel(uuid, text, text, int, int), public.wd_delete_me(uuid, text) to anon, authenticated;
