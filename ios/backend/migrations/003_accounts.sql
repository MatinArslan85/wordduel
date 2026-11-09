-- WordDuel accounts: username + password sign-up, server-side sync of learning profiles (one per language learned).
-- No Supabase Auth and no e-mail: a username and a bcrypt password hash only. Tables are closed (RLS on, no policies);
-- the app talks to SECURITY DEFINER functions and proves identity with a random session token (only its sha256 is stored).

create table if not exists public.wd_accounts (
  id uuid primary key default gen_random_uuid(),
  username text not null unique check (username ~ '^[a-z0-9_]{3,20}$'),
  pass_hash text not null,
  created_at timestamptz not null default now()
);
create table if not exists public.wd_sessions (
  token_hash text primary key,
  account_id uuid not null references public.wd_accounts(id) on delete cascade,
  created_at timestamptz not null default now(),
  last_used timestamptz not null default now()
);
create index if not exists wd_sessions_account_idx on public.wd_sessions (account_id, last_used);
create table if not exists public.wd_account_meta (
  account_id uuid primary key references public.wd_accounts(id) on delete cascade,
  data jsonb not null,
  updated_at timestamptz not null default now(),
  check (octet_length(data::text) <= 200000)
);
create table if not exists public.wd_account_courses (
  account_id uuid not null references public.wd_accounts(id) on delete cascade,
  target text not null check (target in ('en','az','tr','ru','es','de','fr')),
  data jsonb not null,
  updated_at timestamptz not null default now(),
  primary key (account_id, target),
  check (octet_length(data::text) <= 1500000)
);
alter table public.wd_accounts enable row level security;
alter table public.wd_sessions enable row level security;
alter table public.wd_account_meta enable row level security;
alter table public.wd_account_courses enable row level security;
revoke all on public.wd_accounts, public.wd_sessions, public.wd_account_meta, public.wd_account_courses from anon, authenticated;

-- ---------- internal ----------
create or replace function public.wd_acc_new_session(p_account uuid) returns text
language plpgsql security definer set search_path = public, extensions as $$
declare t text := encode(gen_random_bytes(32), 'hex');
begin
  insert into public.wd_sessions (token_hash, account_id) values (encode(digest(t, 'sha256'), 'hex'), p_account);
  delete from public.wd_sessions where account_id = p_account and token_hash not in (
    select token_hash from public.wd_sessions where account_id = p_account order by last_used desc limit 10);
  return t;
end $$;

create or replace function public.wd_acc_auth(p_token text) returns uuid
language plpgsql security definer set search_path = public, extensions as $$
declare a uuid;
begin
  if p_token is null or char_length(p_token) <> 64 then raise exception 'unauthorized' using errcode = '28000'; end if;
  update public.wd_sessions set last_used = now()
   where token_hash = encode(digest(p_token, 'sha256'), 'hex') and last_used > now() - interval '180 days'
   returning account_id into a;
  if a is null then raise exception 'unauthorized' using errcode = '28000'; end if;
  return a;
end $$;

-- ---------- API ----------
create or replace function public.wd_acc_signup(p_username text, p_password text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare u text := lower(btrim(coalesce(p_username, ''))); id uuid;
begin
  perform public.wd_rate('signup:' || public.wd_ip(), 15);
  if u !~ '^[a-z0-9_]{3,20}$' then raise exception 'bad_username' using errcode = '22023'; end if;
  if public.wd_bad_name(u) then raise exception 'bad_name' using errcode = '22023'; end if;
  if p_password is null or char_length(p_password) < 8 or char_length(p_password) > 72 then raise exception 'bad_password' using errcode = '22023'; end if;
  begin
    insert into public.wd_accounts (username, pass_hash) values (u, crypt(p_password, gen_salt('bf', 10))) returning wd_accounts.id into id;
  exception when unique_violation then
    raise exception 'username_taken' using errcode = '23505';
  end;
  return json_build_object('token', public.wd_acc_new_session(id), 'username', u);
end $$;

-- Wrong credentials return {"error":"bad_credentials"} (not an exception) so failed attempts stay counted.
create or replace function public.wd_acc_login(p_username text, p_password text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare u text := lower(btrim(coalesce(p_username, ''))); a public.wd_accounts;
begin
  perform public.wd_rate('login:' || public.wd_ip(), 40);
  perform public.wd_rate('loginu:' || u, 15);
  select * into a from public.wd_accounts where username = u;
  if not found or p_password is null or a.pass_hash <> crypt(p_password, a.pass_hash) then
    return json_build_object('error', 'bad_credentials');
  end if;
  return json_build_object('token', public.wd_acc_new_session(a.id), 'username', a.username);
end $$;

create or replace function public.wd_acc_logout(p_token text) returns void
language plpgsql security definer set search_path = public, extensions as $$
begin
  delete from public.wd_sessions where token_hash = encode(digest(coalesce(p_token, ''), 'sha256'), 'hex');
end $$;

-- p_meta: account-level progress (coins, xp, streak…); p_courses: {"es": {...}, "de": {...}} one entry per language learned.
create or replace function public.wd_acc_push(p_token text, p_meta jsonb, p_courses jsonb) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare a uuid; k text;
begin
  a := public.wd_acc_auth(p_token);
  perform public.wd_rate('push:' || a::text, 600);
  if p_meta is not null and jsonb_typeof(p_meta) = 'object' then
    insert into public.wd_account_meta (account_id, data) values (a, p_meta)
    on conflict (account_id) do update set data = excluded.data, updated_at = now();
  end if;
  if p_courses is not null and jsonb_typeof(p_courses) = 'object' then
    for k in select jsonb_object_keys(p_courses) loop
      if k in ('en','az','tr','ru','es','de','fr') then
        insert into public.wd_account_courses (account_id, target, data) values (a, k, p_courses -> k)
        on conflict (account_id, target) do update set data = excluded.data, updated_at = now();
      end if;
    end loop;
  end if;
  return json_build_object('ok', true, 'now', now());
end $$;

create or replace function public.wd_acc_pull(p_token text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare a uuid; u text;
begin
  a := public.wd_acc_auth(p_token);
  perform public.wd_rate('pull:' || a::text, 600);
  select username into u from public.wd_accounts where id = a;
  return json_build_object(
    'username', u,
    'meta', (select data from public.wd_account_meta where account_id = a),
    'courses', coalesce((select json_agg(json_build_object('target', target, 'data', data, 'updated_at', updated_at)) from public.wd_account_courses where account_id = a), '[]'::json));
end $$;

create or replace function public.wd_acc_delete(p_token text, p_password text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare a uuid; h text;
begin
  a := public.wd_acc_auth(p_token);
  select pass_hash into h from public.wd_accounts where id = a;
  if p_password is null or h <> crypt(p_password, h) then return json_build_object('error', 'bad_credentials'); end if;
  delete from public.wd_accounts where id = a;     -- cascades to sessions, meta and courses
  return json_build_object('ok', true);
end $$;

revoke all on function public.wd_acc_new_session(uuid), public.wd_acc_auth(text) from public, anon, authenticated;
revoke all on function public.wd_acc_signup(text, text), public.wd_acc_login(text, text), public.wd_acc_logout(text),
  public.wd_acc_push(text, jsonb, jsonb), public.wd_acc_pull(text), public.wd_acc_delete(text, text) from public;
grant execute on function public.wd_acc_signup(text, text), public.wd_acc_login(text, text), public.wd_acc_logout(text),
  public.wd_acc_push(text, jsonb, jsonb), public.wd_acc_pull(text), public.wd_acc_delete(text, text) to anon, authenticated;
