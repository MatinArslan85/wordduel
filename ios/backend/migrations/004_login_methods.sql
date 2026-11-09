-- Login with username OR e-mail, optional e-mail on sign-up, profile picture, and Apple/Google identities.
alter table public.wd_accounts add column if not exists email text;
create unique index if not exists wd_accounts_email_key on public.wd_accounts (email) where email is not null;
alter table public.wd_accounts drop constraint if exists wd_accounts_email_check;
alter table public.wd_accounts add constraint wd_accounts_email_check check (email is null or (char_length(email) <= 254 and email ~ '^[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}$'));

create table if not exists public.wd_identities (
  provider text not null check (provider in ('apple', 'google')),
  subject text not null,
  account_id uuid not null references public.wd_accounts(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (provider, subject)
);
create table if not exists public.wd_account_avatar (
  account_id uuid primary key references public.wd_accounts(id) on delete cascade,
  data text not null check (octet_length(data) <= 140000),
  updated_at timestamptz not null default now()
);
alter table public.wd_identities enable row level security;
alter table public.wd_account_avatar enable row level security;
revoke all on public.wd_identities, public.wd_account_avatar from anon, authenticated;

-- sign-up now takes an optional e-mail (replaces the 2-argument version)
drop function if exists public.wd_acc_signup(text, text);
create or replace function public.wd_acc_signup(p_username text, p_password text, p_email text default null) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare u text := lower(btrim(coalesce(p_username, ''))); e text := nullif(lower(btrim(coalesce(p_email, ''))), ''); id uuid;
begin
  perform public.wd_rate('signup:' || public.wd_ip(), 15);
  if u !~ '^[a-z0-9_]{3,20}$' then raise exception 'bad_username' using errcode = '22023'; end if;
  if public.wd_bad_name(u) then raise exception 'bad_name' using errcode = '22023'; end if;
  if p_password is null or char_length(p_password) < 8 or char_length(p_password) > 72 then raise exception 'bad_password' using errcode = '22023'; end if;
  if e is not null and (char_length(e) > 254 or e !~ '^[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}$') then raise exception 'bad_email' using errcode = '22023'; end if;
  begin
    insert into public.wd_accounts (username, pass_hash, email) values (u, crypt(p_password, gen_salt('bf', 10)), e) returning wd_accounts.id into id;
  exception when unique_violation then
    if e is not null and exists (select 1 from public.wd_accounts where email = e) then raise exception 'email_taken' using errcode = '23505'; end if;
    raise exception 'username_taken' using errcode = '23505';
  end;
  return json_build_object('token', public.wd_acc_new_session(id), 'username', u);
end $$;

-- login by username or e-mail (the first argument keeps its old name so older app builds keep working)
create or replace function public.wd_acc_login(p_username text, p_password text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare l text := lower(btrim(coalesce(p_username, ''))); a public.wd_accounts;
begin
  perform public.wd_rate('login:' || public.wd_ip(), 40);
  perform public.wd_rate('loginu:' || l, 15);
  if position('@' in l) > 0 then select * into a from public.wd_accounts where email = l;
  else select * into a from public.wd_accounts where username = l; end if;
  if not found or p_password is null or a.pass_hash = '!' or a.pass_hash <> crypt(p_password, a.pass_hash) then
    return json_build_object('error', 'bad_credentials');
  end if;
  return json_build_object('token', public.wd_acc_new_session(a.id), 'username', a.username);
end $$;

create or replace function public.wd_acc_set_email(p_token text, p_email text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare a uuid; e text := nullif(lower(btrim(coalesce(p_email, ''))), '');
begin
  a := public.wd_acc_auth(p_token);
  perform public.wd_rate('email:' || a::text, 20);
  if e is not null and (char_length(e) > 254 or e !~ '^[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}$') then raise exception 'bad_email' using errcode = '22023'; end if;
  begin update public.wd_accounts set email = e where id = a;
  exception when unique_violation then raise exception 'email_taken' using errcode = '23505'; end;
  return json_build_object('ok', true, 'email', e);
end $$;

create or replace function public.wd_acc_avatar_set(p_token text, p_data text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare a uuid;
begin
  a := public.wd_acc_auth(p_token);
  perform public.wd_rate('avatar:' || a::text, 30);
  if p_data is null or p_data = '' then
    delete from public.wd_account_avatar where account_id = a;
    return json_build_object('ok', true, 'removed', true);
  end if;
  if octet_length(p_data) > 140000 or p_data !~ '^[A-Za-z0-9+/=]+$' then raise exception 'bad_image' using errcode = '22023'; end if;
  insert into public.wd_account_avatar (account_id, data) values (a, p_data)
  on conflict (account_id) do update set data = excluded.data, updated_at = now();
  return json_build_object('ok', true, 'at', now());
end $$;

create or replace function public.wd_acc_avatar_get(p_token text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare a uuid; r public.wd_account_avatar;
begin
  a := public.wd_acc_auth(p_token);
  perform public.wd_rate('avatarget:' || a::text, 120);
  select * into r from public.wd_account_avatar where account_id = a;
  if not found then return json_build_object('data', null); end if;
  return json_build_object('data', r.data, 'at', r.updated_at);
end $$;

-- pull now also reports the e-mail and when the avatar last changed
create or replace function public.wd_acc_pull(p_token text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare a uuid; u text; e text;
begin
  a := public.wd_acc_auth(p_token);
  perform public.wd_rate('pull:' || a::text, 600);
  select username, email into u, e from public.wd_accounts where id = a;
  return json_build_object(
    'username', u, 'email', e,
    'avatar_at', (select updated_at from public.wd_account_avatar where account_id = a),
    'meta', (select data from public.wd_account_meta where account_id = a),
    'courses', coalesce((select json_agg(json_build_object('target', target, 'data', data, 'updated_at', updated_at)) from public.wd_account_courses where account_id = a), '[]'::json));
end $$;

-- Called ONLY by the wd-oauth Edge Function (service role) after it verified an Apple/Google identity token.
create or replace function public.wd_acc_oauth(p_provider text, p_subject text, p_email text, p_hint text) returns json
language plpgsql security definer set search_path = public, extensions as $$
declare acc uuid; uname text; base text; tries int := 0; e text := nullif(lower(btrim(coalesce(p_email, ''))), ''); created boolean := false;
begin
  if p_provider not in ('apple', 'google') or coalesce(p_subject, '') = '' then raise exception 'bad_identity' using errcode = '22023'; end if;
  select account_id into acc from public.wd_identities where provider = p_provider and subject = p_subject;
  if acc is null then
    base := regexp_replace(lower(coalesce(nullif(split_part(coalesce(e, p_hint, ''), '@', 1), ''), p_provider)), '[^a-z0-9_]', '', 'g');
    if char_length(base) < 3 or public.wd_bad_name(base) then base := p_provider || 'user'; end if;
    base := left(base, 14);
    loop
      uname := base || floor(random() * 9000 + 1000)::int::text;
      begin
        insert into public.wd_accounts (username, pass_hash, email)
        values (uname, '!', case when e is not null and not exists (select 1 from public.wd_accounts where email = e) and e ~ '^[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}$' then e else null end)
        returning id into acc;
        exit;
      exception when unique_violation then
        tries := tries + 1;
        if tries > 8 then raise exception 'try_again' using errcode = '40001'; end if;
      end;
    end loop;
    insert into public.wd_identities (provider, subject, account_id) values (p_provider, p_subject, acc);
    created := true;
  end if;
  select username into uname from public.wd_accounts where id = acc;
  return json_build_object('token', public.wd_acc_new_session(acc), 'username', uname, 'created', created);
end $$;

revoke all on function public.wd_acc_oauth(text, text, text, text) from public, anon, authenticated;
grant execute on function public.wd_acc_oauth(text, text, text, text) to service_role;
revoke all on function public.wd_acc_signup(text, text, text), public.wd_acc_set_email(text, text), public.wd_acc_avatar_set(text, text), public.wd_acc_avatar_get(text),
  public.wd_acc_login(text, text), public.wd_acc_pull(text) from public;
grant execute on function public.wd_acc_signup(text, text, text), public.wd_acc_set_email(text, text), public.wd_acc_avatar_set(text, text), public.wd_acc_avatar_get(text),
  public.wd_acc_login(text, text), public.wd_acc_pull(text) to anon, authenticated;
