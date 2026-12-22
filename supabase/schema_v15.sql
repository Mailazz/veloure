-- =====================================================================
-- VELOURE schema_v15 (v14 ke BAAD chalao; dobara chalane se kuch nahi bigadta)
--  1. Profiles: role, is_banned, email/phone_verified, notif_prefs, pro_until wagera
--     ab doosre users nahi padh sakte. Apni poori profile my_profile() se milti hai.
--     (Ye SQL NAYI app files ke saath hi chalao, warna purani app profile load nahi karegi.)
--  2. Admin dispute evidence: agreement + handover photos + chat ek RPC me (sirf admin).
--     Admin chat ki photos bhi dekh sake (chat-media read, sirf admin). Har view audit log me.
--  3. Overlapping rental dates: rent_no_overlap exclusion constraint pakka maujood ho.
--  4. CNIC purge reminder: delete ka waqt aaye to admins ko roz notification.
-- =====================================================================

-- ---------- 1. PROFILE FIELDS CHHUPAO ------------------------------------
revoke select on public.profiles from anon, authenticated;
revoke select (phone_verified, email_verified, setup_done, notif_prefs, role, verified_at, is_banned, pro_until)
  on public.profiles from anon, authenticated;
grant select (id, username, full_name, avatar_url, bio, city, id_verified, is_verified,
              rating_avg, rating_count, created_at, completed_rentals, is_trusted)
  on public.profiles to authenticated;

-- apni poori profile (sirf khud ki)
create or replace function public.my_profile() returns jsonb
language sql stable security definer set search_path = public as $$
  select to_jsonb(p) - 'is_super_admin' - 'trust_score' - 'upheld_reports' - 'no_shows'
         - 'listing_restricted' - 'banned_reason'
  from profiles p where p.id = auth.uid()
$$;
revoke all on function public.my_profile() from public, anon;
grant execute on function public.my_profile() to authenticated;

-- ---------- 2. ADMIN DISPUTE EVIDENCE --------------------------------------
drop policy if exists v15_chat_admin_read on storage.objects;
create policy v15_chat_admin_read on storage.objects for select to authenticated
  using (bucket_id = 'chat-media' and public.is_admin());

create or replace function public.admin_dispute_evidence(p_id uuid) returns jsonb
language plpgsql security definer set search_path = public as $$
declare d disputes%rowtype; r rent_requests%rowtype; cid uuid;
begin
  perform admin_guard();
  select * into d from disputes where id = p_id;
  if not found then raise exception 'Not found.'; end if;
  select * into r from rent_requests where id = d.rent_request_id;
  select c.id into cid from conversations c
   where c.listing_id = r.listing_id
     and least(c.user_a, c.user_b) = least(r.owner_id, r.renter_id)
     and greatest(c.user_a, c.user_b) = greatest(r.owner_id, r.renter_id)
   limit 1;
  perform audit('dispute_evidence_viewed', 'dispute', p_id::text);
  return jsonb_build_object(
    'dispute', jsonb_build_object('reason', d.reason, 'description', d.description, 'status', d.status,
        'media', d.media, 'reply_text', d.reply_text, 'reply_media', d.reply_media,
        'reporter', dname(d.reporter_id), 'against', dname(d.against_id), 'created_at', d.created_at),
    'request', jsonb_build_object('status', r.status, 'start_date', r.start_date, 'end_date', r.end_date,
        'owner', dname(r.owner_id), 'renter', dname(r.renter_id),
        'listing_title', (select title from listings where id = r.listing_id)),
    'agreement', (select jsonb_build_object('terms', a.terms, 'owner_accepted_at', a.owner_accepted_at,
                    'renter_accepted_at', a.renter_accepted_at)
                  from rental_agreements a where a.rent_request_id = r.id),
    'checks', coalesce((select jsonb_agg(jsonb_build_object('type', c.type, 'photos', c.photos,
                  'by', dname(c.added_by), 'by_owner', c.added_by = r.owner_id, 'at', c.created_at)
                  order by c.created_at)
               from rental_checks c where c.rent_request_id = r.id), '[]'::jsonb),
    'messages', coalesce((select jsonb_agg(jsonb_build_object('kind', m.kind, 'body', m.body,
                  'media_path', m.media_path, 'by', dname(m.sender_id),
                  'by_owner', m.sender_id = r.owner_id, 'at', m.created_at) order by m.created_at)
               from (select * from messages where conversation_id = cid
                     order by created_at desc limit 200) m), '[]'::jsonb));
end $$;
revoke all on function public.admin_dispute_evidence(uuid) from public, anon;
grant execute on function public.admin_dispute_evidence(uuid) to authenticated;

-- ---------- 3. OVERLAPPING DATES ---------------------------------------------
-- schema_v3 me ye constraint pehle se hai: same listing par do accepted / on_rent
-- requests ki dates overlap nahi ho saktin. Postgres ka exclusion constraint do log
-- ek saath ACCEPT dabayein tab bhi (concurrently) doosre ko rok deta hai.
-- Ye block sirf yaqeeni banata hai ke constraint maujood ho.
create extension if not exists btree_gist;
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'rent_no_overlap'
                 and conrelid = 'public.rent_requests'::regclass) then
    alter table public.rent_requests add constraint rent_no_overlap exclude using gist (
      listing_id with =, daterange(start_date, end_date, '[]') with &&
    ) where (status in ('accepted', 'on_rent'));
  end if;
end $$;

-- ---------- 4. CNIC PURGE REMINDER -----------------------------------------
-- Naye Supabase me SQL se storage.objects delete karna mana hai (Storage API chahiye),
-- is liye cron files delete nahi kar pata aur paths bhi waise hi rehne deta hai.
-- Asal delete: Admin panel khulte hi app Storage API se files hatati hai (admin_due_purge).
-- Ye reminder roz admins ko batata hai ke purge ka waqt aa gaya hai.
create or replace function public.v15_purge_reminder() returns void
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  select count(*) into n from verification_requests where purge_at < now() and purged_at is null;
  if n > 0 and not exists (select 1 from notifications where type = 'purge_due'
                           and created_at > now() - interval '20 hours') then
    perform notify_admins('purge_due', 'CNIC photos to delete',
      n || ' verification(s) are past 30 days. Open the Admin panel to delete the photos.', '{}'::jsonb);
  end if;
end $$;
revoke all on function public.v15_purge_reminder() from public, anon, authenticated;

do $$
begin
  perform cron.schedule('veloure-purge-reminder', '20 4 * * *', 'select public.v15_purge_reminder()');
exception when others then
  raise notice 'pg_cron skip: %', sqlerrm;
end $$;
