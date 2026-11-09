-- WordDuel backend hardening: nickname tags + profanity filter, reports, rate limits, bank versioning,
-- score plausibility, trusted server time, translation/crash reports.

alter table public.players add column if not exists tag int not null default (1000 + floor(random() * 9000)::int);
alter table public.players add column if not exists hidden boolean not null default false;
alter table public.duels add column if not exists bank int not null default 1;

create table if not exists public.banned_terms (term text primary key);
create table if not exists public.reports (
  id bigserial primary key,
  reporter uuid not null references public.players(id) on delete cascade,
  target uuid not null references public.players(id) on delete cascade,
  reason text not null check (char_length(reason) <= 200),
  created_at timestamptz not null default now(),
  unique (reporter, target)
);
create table if not exists public.word_reports (
  id bigserial primary key,
  word text not null check (word ~ '^[a-z]{2,20}$'),
  lang text not null check (lang in ('en','az','tr','ru','es','de','fr')),
  note text check (char_length(note) <= 300),
  created_at timestamptz not null default now()
);
create table if not exists public.crash_reports (
  id bigserial primary key,
  body text not null check (char_length(body) <= 16000),
  created_at timestamptz not null default now()
);
create table if not exists public.rate_limits (
  key text not null,
  bucket timestamptz not null,
  n int not null default 0,
  primary key (key, bucket)
);
alter table public.banned_terms enable row level security;
alter table public.reports enable row level security;
alter table public.word_reports enable row level security;
alter table public.crash_reports enable row level security;
alter table public.rate_limits enable row level security;
revoke all on public.banned_terms, public.reports, public.word_reports, public.crash_reports, public.rate_limits from anon, authenticated;

-- Terms are stored normalised: lower-case, ASCII/Cyrillic only (accents and Turkic letters folded).
insert into public.banned_terms (term) values
 ('fuck'),('shit'),('bitch'),('cunt'),('dick'),('cock'),('pussy'),('whore'),('slut'),('rape'),('nazi'),('hitler'),('bastard'),('asshole'),('nigga'),('nigger'),('faggot'),('retard'),('porn'),
 ('qehbe'),('peyser'),('orospu'),('sikik'),('sikim'),('yarrak'),('amcik'),('gotveren'),('pezevenk'),('ibne'),('kahpe'),('puspus'),
 ('хуй'),('хуе'),('пизд'),('блят'),('бляд'),('сука'),('ебан'),('ебат'),('мудак'),('пидор'),('пидар'),('гандон'),('залуп'),('шлюх'),('нацист'),
 ('puta'),('mierda'),('cabron'),('pendejo'),('polla'),('maricon'),('joder'),('gilipollas'),('zorra'),
 ('scheisse'),('scheiss'),('arschloch'),('fotze'),('wichser'),('hurensohn'),('schlampe'),('nutte'),
 ('merde'),('putain'),('salope'),('connard'),('enculer'),('encule'),('batard'),('pute')
on conflict do nothing;

-- ---------- internal helpers ----------
create or replace function public.wd_norm(t text) returns text language sql immutable as $$
  select regexp_replace(
    translate(lower(coalesce(t, '')), '0134578@$!|áàâäãåéèêëíìîïóòôöõúùûüñçšžəığş', 'oieastbasiiaaaaaaeeeeiiiiooooouuuuncszeigs'),
    '[^a-zа-яё]', '', 'g')
$$;

create or replace function public.wd_bad_name(t text) returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.banned_terms b where position(b.term in public.wd_norm(t)) > 0)
$$;

create or replace function public.wd_ip() returns text language sql stable as $$
  select md5(coalesce(nullif(current_setting('request.headers', true), '')::json ->> 'x-forwarded-for', '?'))
$$;

create or replace function public.wd_rate(p_key text, p_limit int) returns void
language plpgsql security definer set search_path = public as $$
declare b timestamptz := date_trunc('hour', now()); c int;
begin
  insert into public.rate_limits (key, bucket, n) values (p_key, b, 1)
  on conflict (key, bucket) do update set n = public.rate_limits.n + 1
  returning n into c;
  if c > p_limit then raise exception 'rate_limited' using errcode = '54000'; end if;
end $$;

-- ---------- replace API functions whose signature or result changed ----------
drop function if exists public.wd_create_duel(uuid, text, text, text[]);
drop function if exists public.wd_join_duel(uuid, text, text);
drop function if exists public.wd_daily_board(int, text, uuid, int);
drop function if exists public.wd_weekly_board(int, text, uuid, int);

create or replace function public.wd_register(p_id uuid, p_secret text, p_name text) returns void
language plpgsql security definer set search_path = public, extensions as $$
declare h text; n text;
begin
  if p_id is null or p_secret is null or char_length(p_secret) < 32 then raise exception 'invalid_secret' using errcode = '22023'; end if;
  perform public.wd_rate('reg:' || public.wd_ip(), 30);
  delete from public.rate_limits where bucket < now() - interval '3 hours';
  h := encode(digest(p_secret, 'sha256'), 'hex');
  n := left(btrim(regexp_replace(coalesce(p_name, ''), '[[:cntrl:]#]', '', 'g')), 24);
  if n = '' then n := 'Player'; end if;
  if public.wd_bad_name(n) then raise exception 'bad_name' using errcode = '22023'; end if;
  insert into public.players (id, secret_hash, name) values (p_id, h, n)
  on conflict (id) do update set name = excluded.name where public.players.secret_hash = h;
  perform public.wd_check(p_id, p_secret);
end $$;

create or replace function public.wd_submit_daily(p_id uuid, p_secret text, p_day int, p_lang text, p_win boolean, p_secs int, p_hints int)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare pts int;
begin
  perform public.wd_check(p_id, p_secret);
  perform public.wd_rate('sub:' || p_id::text, 120);
  if p_day is null or abs(p_day - public.wd_today()) > 2 then raise exception 'bad_day' using errcode = '22023'; end if;
  if p_secs is null or p_secs < 2 or p_secs > 300 or p_hints is null or p_hints < 0 or p_hints > 30 then raise exception 'bad_result' using errcode = '22023'; end if;
  pts := case when p_win then greatest(1, 10 - p_hints * 2) + case when p_secs <= 20 then 3 when p_secs <= 45 then 1 else 0 end else 0 end;
  insert into public.daily_results (player_id, day, lang, win, secs, hints, points)
  values (p_id, p_day, p_lang, p_win, p_secs, p_hints, pts)
  on conflict (player_id, day, lang) do nothing;
end $$;

create or replace function public.wd_daily_board(p_day int, p_lang text, p_me uuid default null, p_limit int default 50)
returns table (rank bigint, name text, win boolean, secs int, hints int, points int, is_me boolean, pid uuid)
language sql stable security definer set search_path = public as $$
  select rank() over (order by (not r.win), r.hints, r.secs) as rank, p.name || '#' || p.tag::text, r.win, r.secs, r.hints, r.points, (p.id = p_me) as is_me, p.id
  from public.daily_results r join public.players p on p.id = r.player_id
  where r.day = p_day and r.lang = p_lang and not p.hidden
  order by 1, r.secs
  limit least(greatest(coalesce(p_limit, 50), 1), 100)
$$;

create or replace function public.wd_weekly_board(p_day int, p_lang text, p_me uuid default null, p_limit int default 50)
returns table (rank bigint, name text, total bigint, days bigint, is_me boolean, pid uuid)
language sql stable security definer set search_path = public as $$
  select rank() over (order by sum(r.points) desc) as rank, p.name || '#' || p.tag::text, sum(r.points) as total, count(*) as days, bool_or(p.id = p_me) as is_me, p.id
  from public.daily_results r join public.players p on p.id = r.player_id
  where r.lang = p_lang and r.day between p_day - 6 and p_day and not p.hidden
  group by p.id, p.name, p.tag
  order by total desc, days desc
  limit least(greatest(coalesce(p_limit, 50), 1), 100)
$$;

create or replace function public.wd_create_duel(p_id uuid, p_secret text, p_lang text, p_deck text[], p_bank int) returns text
language plpgsql security definer set search_path = public, extensions as $$
declare
  alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  c text; tries int := 0; w text;
begin
  perform public.wd_check(p_id, p_secret);
  if p_lang not in ('en','az','tr','ru','es','de','fr') then raise exception 'bad_lang' using errcode = '22023'; end if;
  if p_bank is null or p_bank < 1 or p_bank > 1000 then raise exception 'bad_bank' using errcode = '22023'; end if;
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
    for i in 1..6 loop c := c || substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1); end loop;
    begin
      insert into public.duels (code, lang, deck, host_id, bank) values (c, p_lang, p_deck, p_id, p_bank);
      return c;
    exception when unique_violation then
      tries := tries + 1;
      if tries > 8 then raise exception 'try_again' using errcode = '40001'; end if;
    end;
  end loop;
end $$;

create or replace function public.wd_join_duel(p_id uuid, p_secret text, p_code text, p_bank int) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare d public.duels; hn text;
begin
  perform public.wd_check(p_id, p_secret);
  perform public.wd_rate('join:' || p_id::text, 60);
  select * into d from public.duels where code = upper(btrim(p_code)) and created_at > now() - interval '24 hours' for update;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  if p_bank is null or p_bank < d.bank then raise exception 'update_required' using errcode = '0A000'; end if;
  if d.host_id <> p_id then
    if d.guest_id is null then update public.duels set guest_id = p_id where code = d.code;
    elsif d.guest_id <> p_id then raise exception 'full' using errcode = '23505';
    end if;
  end if;
  select name || '#' || tag::text into hn from public.players where id = d.host_id;
  return json_build_object('code', d.code, 'lang', d.lang, 'deck', d.deck, 'host_name', hn, 'bank', d.bank);
end $$;

create or replace function public.wd_duel_state(p_code text, p_me uuid default null) returns json
language sql stable security definer set search_path = public as $$
  select json_build_object(
    'code', d.code, 'lang', d.lang,
    'host_name', (select name || '#' || tag::text from public.players where id = d.host_id),
    'guest_name', (select name || '#' || tag::text from public.players where id = d.guest_id),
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
  perform public.wd_rate('sub:' || p_id::text, 120);
  if p_score is null or p_found is null or p_found < 0 or p_found > 12 then raise exception 'bad_score' using errcode = '22023'; end if;
  select * into d from public.duels where code = upper(btrim(p_code)) for update;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  -- a found word is worth 5..100 points: reject totals that cannot be produced by real play
  if p_found > cardinality(d.deck) or p_score < p_found * 5 or p_score > p_found * 100 then raise exception 'bad_score' using errcode = '22023'; end if;
  if d.host_id = p_id then
    if d.host_score is null then update public.duels set host_score = p_score, host_found = p_found where code = d.code; end if;
  elsif d.guest_id = p_id then
    if d.guest_score is null then update public.duels set guest_score = p_score, guest_found = p_found where code = d.code; end if;
  else
    raise exception 'not_participant' using errcode = '42501';
  end if;
  return public.wd_duel_state(d.code, p_id);
end $$;

create or replace function public.wd_report(p_id uuid, p_secret text, p_target uuid, p_reason text) returns void
language plpgsql security definer set search_path = public, extensions as $$
begin
  perform public.wd_check(p_id, p_secret);
  perform public.wd_rate('rep:' || p_id::text, 20);
  if p_target is null or p_target = p_id or not exists (select 1 from public.players where id = p_target) then raise exception 'bad_target' using errcode = '22023'; end if;
  insert into public.reports (reporter, target, reason) values (p_id, p_target, left(coalesce(p_reason, ''), 200)) on conflict do nothing;
  -- three different reporters hide a nickname from every board until it is reviewed
  if (select count(distinct reporter) from public.reports where target = p_target) >= 3 then
    update public.players set hidden = true where id = p_target;
  end if;
end $$;

create or replace function public.wd_report_word(p_word text, p_lang text, p_note text) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform public.wd_rate('wrd:' || public.wd_ip(), 30);
  insert into public.word_reports (word, lang, note) values (p_word, p_lang, left(coalesce(p_note, ''), 300));
end $$;

create or replace function public.wd_crash(p_body text) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform public.wd_rate('crash:' || public.wd_ip(), 10);
  insert into public.crash_reports (body) values (left(coalesce(p_body, ''), 16000));
end $$;

create or replace function public.wd_now() returns timestamptz language sql stable as $$ select now() $$;

-- ---------- privileges ----------
revoke all on function public.wd_norm(text), public.wd_bad_name(text), public.wd_ip(), public.wd_rate(text, int) from public, anon, authenticated;
revoke all on function public.wd_register(uuid, text, text), public.wd_submit_daily(uuid, text, int, text, boolean, int, int),
  public.wd_daily_board(int, text, uuid, int), public.wd_weekly_board(int, text, uuid, int),
  public.wd_create_duel(uuid, text, text, text[], int), public.wd_join_duel(uuid, text, text, int),
  public.wd_duel_state(text, uuid), public.wd_submit_duel(uuid, text, text, int, int),
  public.wd_report(uuid, text, uuid, text), public.wd_report_word(text, text, text), public.wd_crash(text), public.wd_now() from public;
grant execute on function public.wd_register(uuid, text, text), public.wd_submit_daily(uuid, text, int, text, boolean, int, int),
  public.wd_daily_board(int, text, uuid, int), public.wd_weekly_board(int, text, uuid, int),
  public.wd_create_duel(uuid, text, text, text[], int), public.wd_join_duel(uuid, text, text, int),
  public.wd_duel_state(text, uuid), public.wd_submit_duel(uuid, text, text, int, int),
  public.wd_report(uuid, text, uuid, text), public.wd_report_word(text, text, text), public.wd_crash(text), public.wd_now() to anon, authenticated;
