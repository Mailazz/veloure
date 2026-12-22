-- =====================================================================
-- VELOURE schema_v11 (v10 ke BAAD chalao; dobara chalane se kuch nahi bigadta)
--  1. Account delete: password dobara (server par check), Google/Facebook wale ke liye
--     10 minute ke andar email code se login lazmi. 1 ghante me 5 galat password = ruk jao.
--  2. Abhi sirf email verification lazmi. Phone step OFF (setting se baad me ON ho sakta hai,
--     tab phone ke baghair publish / rent / chat / review nahi hoga).
-- =====================================================================

create extension if not exists pgcrypto with schema extensions;

-- ---------- 1. DELETE ACCOUNT -------------------------------------------
create table if not exists public.v11_security_attempts (
  user_id    uuid not null,
  kind       text not null,
  created_at timestamptz not null default now()
);
create index if not exists v11_attempts_idx on public.v11_security_attempts(user_id, kind, created_at desc);
alter table public.v11_security_attempts enable row level security;
revoke all on public.v11_security_attempts from anon, authenticated;

-- purana bina-password wala function hatao, warna koi app ko bypass karke usay call kar leta
drop function if exists public.delete_my_account();

-- returns: 'deleted' | 'wrong_password' | 'too_many' | 'need_code'
-- (galat password par exception nahi, taake galat koshish record ho sake)
create or replace function public.delete_my_account(p_password text default null) returns text
language plpgsql security definer set search_path = public, auth, extensions as $$
declare me uuid := auth.uid(); ep text; ls timestamptz; n int;
begin
  if me is null then raise exception 'Please log in.'; end if;
  select count(*) into n from v11_security_attempts
   where user_id = me and kind = 'delete' and created_at > now() - interval '1 hour';
  if n >= 5 then return 'too_many'; end if;

  select u.encrypted_password, u.last_sign_in_at into ep, ls from auth.users u where u.id = me;
  if coalesce(ep, '') <> '' then
    if p_password is null or extensions.crypt(p_password, ep) <> ep then
      insert into v11_security_attempts(user_id, kind) values (me, 'delete');
      return 'wrong_password';
    end if;
  else
    -- Google / Facebook account: abhi abhi email code se login hua ho
    if ls is null or ls < now() - interval '10 minutes' then return 'need_code'; end if;
  end if;

  if exists (select 1 from rent_requests where (renter_id = me or owner_id = me) and status in ('accepted','on_rent')) then
    raise exception 'You have an accepted or ongoing rental. Finish it before deleting your account.'; end if;
  if exists (select 1 from disputes where me in (reporter_id, against_id) and status = 'open') then
    raise exception 'You have an open problem report. You can delete your account after it is reviewed.'; end if;
  delete from v11_security_attempts where user_id = me;
  delete from auth.users where id = me;
  return 'deleted';
end $$;
revoke all on function public.delete_my_account(text) from public, anon;
grant execute on function public.delete_my_account(text) to authenticated;

-- ---------- 2. VERIFIED = EMAIL + PHONE ------------------------------------
-- required ON ho to phone har kaam ke liye lazmi (publish, rent, chat, review)
create or replace function public.v10_gate(p_user uuid, p_action text) returns void
language plpgsql stable security definer set search_path = public as $$
declare p profiles%rowtype; pv jsonb;
begin
  if p_user is null or public.bypass() or p_user = '00000000-0000-4000-8000-000000000001'::uuid then return; end if;
  select * into p from profiles where id = p_user;
  if not found or p.role = 'admin' then return; end if;
  if not p.email_verified then
    raise exception 'Please verify your email address first. Log out and log in again to get a new code.';
  end if;
  pv := coalesce(public.setting('phone_verification'), '{}'::jsonb);
  if coalesce((pv->>'required')::boolean, false) and not p.phone_verified then
    raise exception 'Please verify your phone number first. Log out and log in again to verify it.';
  end if;
end $$;
revoke all on function public.v10_gate(uuid, text) from public, anon, authenticated;

-- Abhi sirf EMAIL verification (SMS baad me). Phone step OFF, koi user atkega nahi.
-- Baad me SMS provider set karke phone lazmi karna ho:
--   update public.app_settings set value = '{"enabled":true,"required":true}' where key = 'phone_verification';
insert into public.app_settings(key, value) values ('phone_verification', '{"enabled":false,"required":false}')
on conflict (key) do update set value = excluded.value, updated_at = now();
