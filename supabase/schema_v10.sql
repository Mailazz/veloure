-- =====================================================================
-- VELOURE schema_v10: verification + anti-fraud + security fixes
-- v9 ke BAAD chalao (Supabase > SQL Editor > poora paste > RUN).
-- Idempotent: dobara chalane se kuch nahi bigadta, koi data delete nahi hota.
--
--  1. resolve_login hata diya (username se kisi ka bhi email nikal sakte the)
--  2. Email verification: profiles.email_verified auth se sync
--  3. Phone verification (SMS OTP): auth.users.phone_confirmed_at -> profiles.phone_verified
--  4. Verification gate: email verified ke baghair publish / rent request / chat / review nahi
--     (phone verified bhi zaroori, jab app_settings 'phone_verification'.required = true)
--  5. Storage: har bucket me sirf image/video files + size limit,
--     chat-media aur rental-checks ka saboot doosra banda delete nahi kar sakta
--  6. Anti-fraud: fake "sold to" reviews, fake views, sock-puppet reviews/reports,
--     naye accounts se payment links, dispute ke dauran account delete
--  7. Photo rights: publish se pehle "ye photos meri hain" confirm (listings.photo_rights_at)
--     + duplicate photo check ab re-save / compress ki hui chori ki photo bhi pakadta hai
-- =====================================================================

-- ---------- 0. HELPERS --------------------------------------------------
-- phone number ko sirf digits (923001234567) me badlo, taake 0300... aur +92300... barabar milein
create or replace function public.v10_digits(p text) returns text
language sql immutable as $$
  select case
    when p is null or btrim(p) = '' then null
    when regexp_replace(p, '\D', '', 'g') ~ '^0[0-9]{10}$'
      then '92' || substr(regexp_replace(p, '\D', '', 'g'), 2)
    else regexp_replace(p, '\D', '', 'g') end
$$;

-- ---------- 1. LOGIN: email leak band ------------------------------------
-- resolve_login(username) anon ko bhi kisi ka email de deta tha. Ab login sirf email se.
do $$
begin
  revoke execute on function public.resolve_login(text) from public, anon, authenticated;
exception when undefined_function then null; end $$;
drop function if exists public.resolve_login(text);

-- ---------- 2. SETTINGS --------------------------------------------------
-- enabled  = app me "VERIFY NUMBER" dikhe (SMS provider set karne ke baad ON karo)
-- required = listing publish aur rent request ke liye phone verified zaroori
insert into public.app_settings(key, value) values
  ('phone_verification', '{"enabled":false,"required":false}')
on conflict (key) do nothing;

-- ---------- 3. EMAIL + PHONE VERIFIED SYNC --------------------------------
-- phone OTP verify hote hi (auth.users.phone_confirmed_at) profile par phone_verified = true
create or replace function public.v10_sync_phone() returns trigger
language plpgsql security definer set search_path = public as $$
declare ok boolean := new.phone_confirmed_at is not null and coalesce(new.phone, '') <> '';
begin
  update profiles set phone_verified = ok where id = new.id and phone_verified is distinct from ok;
  if ok then
    insert into profile_private(id, phone) values (new.id, '+' || ltrim(new.phone, '+'))
    on conflict (id) do update set phone = excluded.phone;
  end if;
  return new;
end $$;
drop trigger if exists v10_on_auth_phone on auth.users;
create trigger v10_on_auth_phone after update of phone, phone_confirmed_at on auth.users
for each row execute function public.v10_sync_phone();

-- purane users: auth ke hisaab se dono flags theek karo
update public.profiles p
   set email_verified = (u.email_confirmed_at is not null),
       phone_verified = (u.phone_confirmed_at is not null and coalesce(u.phone, '') <> '')
  from auth.users u
 where u.id = p.id
   and (p.email_verified is distinct from (u.email_confirmed_at is not null)
        or p.phone_verified is distinct from (u.phone_confirmed_at is not null and coalesce(u.phone, '') <> ''));

-- verified number ko profile_private se chupke se badalna mana (pehle naya number verify karo)
create or replace function public.v10_private_guard() returns trigger
language plpgsql security definer set search_path = public as $$
declare v boolean; ap text;
begin
  if auth.uid() is null or pg_trigger_depth() > 1 then return new; end if;
  new.phone := nullif(btrim(coalesce(new.phone, '')), '');
  if new.phone is not null and new.phone !~ '^\+?[0-9][0-9 -]{9,16}$' then
    raise exception 'Enter a valid phone number like 03001234567.';
  end if;
  select phone_verified into v from profiles where id = new.id;
  if coalesce(v, false) then
    select u.phone into ap from auth.users u where u.id = new.id;
    if public.v10_digits(new.phone) is distinct from public.v10_digits(ap) then
      raise exception 'Your phone number is verified. To use a new number verify it first.';
    end if;
  end if;
  return new;
end $$;
drop trigger if exists v10_private_guard_t on public.profile_private;
create trigger v10_private_guard_t before insert or update on public.profile_private
for each row execute function public.v10_private_guard();

-- ---------- 4. VERIFICATION GATE ------------------------------------------
-- p_action: 'publish' | 'rent' | 'chat' | 'review'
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
  if p_action in ('publish', 'rent') then
    pv := coalesce(public.setting('phone_verification'), '{}'::jsonb);
    if coalesce((pv->>'required')::boolean, false) and not p.phone_verified then
      raise exception 'Please verify your phone number first (Profile > Edit profile > Phone).';
    end if;
  end if;
end $$;
revoke all on function public.v10_gate(uuid, text) from public, anon, authenticated;

-- rent request: email (+ phone jab required) verified ho
create or replace function public.v10_rr_gate() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or public.bypass() then return new; end if;
  perform public.v10_gate(new.renter_id, 'rent');
  if length(coalesce(new.note, '')) > 500 then new.note := left(new.note, 500); end if;
  return new;
end $$;
drop trigger if exists zz_v10_rr_gate_t on public.rent_requests;
create trigger zz_v10_rr_gate_t before insert on public.rent_requests
for each row execute function public.v10_rr_gate();

-- nayi chat: email verified ho (rent request wali andar ki chat par check pehle ho chuka)
create or replace function public.v10_conv_gate() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or public.bypass() or pg_trigger_depth() > 1 then return new; end if;
  perform public.v10_gate(auth.uid(), 'chat');
  return new;
end $$;
drop trigger if exists ac_v10_conv_gate_t on public.conversations;
create trigger ac_v10_conv_gate_t before insert on public.conversations
for each row execute function public.v10_conv_gate();

-- ---------- 5. LISTINGS: fake views / fake "sold to" / photo rights -------
alter table public.listings add column if not exists photo_rights_at timestamptz;
-- jo listings v10 se pehle live ho chuki hain, unhe purane rule ke tehat maan lo
update public.listings set photo_rights_at = coalesce(published_at, created_at)
 where status::text <> 'draft' and photo_rights_at is null;

-- client sold_to / sold_at / views_count / published_at khud set nahi kar sakta
-- (naam 'aa' se shuru: listings_before se PEHLE chalta hai, taake woh published_at / sold_at sahi bhare)
create or replace function public.v10_listings_guard() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or public.bypass() or pg_trigger_depth() > 1 then return new; end if;
  if tg_op = 'INSERT' then
    new.views_count := 0;
    new.sold_to := null;
    new.sold_at := null;
    new.published_at := null;
  else
    new.views_count := old.views_count;
    new.sold_to := old.sold_to;
    new.sold_at := old.sold_at;
    new.published_at := old.published_at;
    new.photo_rights_at := coalesce(old.photo_rights_at, new.photo_rights_at);
  end if;
  if length(coalesce(new.title, '')) > 120 then raise exception 'Title is too long (max 120 characters).'; end if;
  if length(coalesce(new.description, '')) > 3000 then raise exception 'Description is too long (max 3000 characters).'; end if;
  return new;
end $$;
drop trigger if exists aa_v10_listings_guard_t on public.listings;
create trigger aa_v10_listings_guard_t before insert or update on public.listings
for each row execute function public.v10_listings_guard();

-- draft se live: email (+phone) verified aur "photos meri hain" confirm
create or replace function public.v10_listing_publish() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or public.bypass() or pg_trigger_depth() > 1 then return new; end if;
  if new.status::text = 'active' and (tg_op = 'INSERT' or old.status::text = 'draft') then
    perform public.v10_gate(new.owner_id, 'publish');
    if new.photo_rights_at is null then
      raise exception 'Please confirm that these photos are your own (tick the box above PUBLISH).';
    end if;
  end if;
  return new;
end $$;
drop trigger if exists zz_v10_listing_publish_t on public.listings;
create trigger zz_v10_listing_publish_t before insert or update on public.listings
for each row execute function public.v10_listing_publish();

-- view count sirf is RPC se badhta hai (guard ke baad bypass zaroori)
create or replace function public.increment_view(p_listing uuid) returns void
language plpgsql security definer set search_path = public as $$
declare ins int;
begin
  if auth.uid() is null then return; end if;
  if exists (select 1 from listings where id = p_listing and owner_id = auth.uid()) then return; end if;
  insert into listing_views(listing_id, user_id) values (p_listing, auth.uid()) on conflict do nothing;
  get diagnostics ins = row_count;
  if ins > 0 then
    perform set_config('veloure.bypass', '1', true);
    update listings set views_count = views_count + 1 where id = p_listing;
  end if;
end $$;
grant execute on function public.increment_view(uuid) to authenticated;

-- "sold to": sirf usay jisne is listing par chat me khud message kiya ho (fake buyer se fake review band)
create or replace function public.mark_sold(p_listing uuid, p_buyer uuid default null) returns void
language plpgsql security definer set search_path = public as $$
declare l listings%rowtype;
begin
  select * into l from listings where id = p_listing;
  if not found or l.owner_id <> auth.uid() then raise exception 'Not allowed.'; end if;
  if not l.is_for_sale then raise exception 'This listing is not for sale.'; end if;
  if p_buyer is not null then
    if p_buyer = l.owner_id then raise exception 'You cannot sell to yourself.'; end if;
    if is_blocked(l.owner_id, p_buyer) then raise exception 'You cannot sell to this user.'; end if;
    if not exists (
      select 1 from conversations c join messages m on m.conversation_id = c.id
      where c.listing_id = p_listing
        and least(c.user_a, c.user_b) = least(l.owner_id, p_buyer)
        and greatest(c.user_a, c.user_b) = greatest(l.owner_id, p_buyer)
        and m.sender_id = p_buyer) then
      raise exception 'You can only mark it sold to someone who messaged you about this listing.';
    end if;
  end if;
  perform set_config('veloure.bypass', '1', true);
  update listings set status = 'sold', sold_to = p_buyer where id = p_listing;
  if p_buyer is not null then
    perform notify(p_buyer, 'bought', 'reviews', 'Purchase confirmed',
      dname(l.owner_id) || ' marked ' || l.title || ' as sold to you. You can leave a review.',
      jsonb_build_object('listing_id', l.id, 'user_id', l.owner_id));
  end if;
end $$;
grant execute on function public.mark_sold(uuid, uuid) to authenticated;

-- relist / duplicate: photo_rights_at bhi copy (warna copy publish nahi hogi)
create or replace function public.duplicate_listing(p_listing uuid, p_status text default 'draft') returns uuid
language plpgsql security definer set search_path = public as $$
declare l listings%rowtype; nid uuid;
begin
  select * into l from listings where id = p_listing;
  if not found or l.owner_id <> auth.uid() then raise exception 'Not allowed.'; end if;
  insert into listings(owner_id, title, description, category, style, occasions, brand, brand_type, size, colour,
      condition, city, area, measurements, is_for_rent, is_for_sale, rent_price_per_day, rent_deposit, rent_min_days, delivery,
      sale_price, original_price, photo_rights_at, status)
  values (l.owner_id, l.title, l.description, l.category, l.style, l.occasions, l.brand, l.brand_type, l.size, l.colour,
      l.condition, l.city, l.area, l.measurements, l.is_for_rent, l.is_for_sale, l.rent_price_per_day, l.rent_deposit, l.rent_min_days, l.delivery,
      l.sale_price, l.original_price, l.photo_rights_at, 'draft')
  returning id into nid;
  insert into listing_media(listing_id, kind, storage_path, thumb_path, position, file_hash)
    select nid, kind, storage_path, thumb_path, position, file_hash from listing_media where listing_id = p_listing;
  insert into listing_private(listing_id, pickup_address)
    select nid, pickup_address from listing_private where listing_id = p_listing
  on conflict (listing_id) do nothing;
  if p_status = 'active' then update listings set status = 'active' where id = nid; end if;
  return nid;
end $$;
grant execute on function public.duplicate_listing(uuid, text) to authenticated;

-- duplicate photo check: naya app "a:<16 hex>" look-alike hash bhejta hai. Re-save / compress ki hui
-- chori ki photo ka hash 1-2 bit hi badalta hai, isliye exact match ki jagah Hamming distance <= 6.
create or replace function public.v10_hash_close(a text, b text) returns boolean
language sql immutable as $$
  select case
    when a ~ '^a:[0-9a-f]{16}$' and b ~ '^a:[0-9a-f]{16}$' then
      bit_count(('x' || substr(a, 3))::bit(64) # ('x' || substr(b, 3))::bit(64)) <= 6
    else a = b end
$$;

-- bilkul saada photo (poora safed / kala) ka hash kisi kaam ka nahi, use skip karo
create or replace function public.v10_hash_useful(h text) returns boolean
language sql immutable as $$
  select h is not null and (h !~ '^a:' or (h ~ '^a:[0-9a-f]{16}$'
    and bit_count(('x' || substr(h, 3))::bit(64)) between 8 and 56))
$$;

create or replace function public.media_dup_check() returns trigger language plpgsql security definer set search_path = public as $$
declare o uuid; dup boolean;
begin
  if new.file_hash is null or new.kind <> 'photo' or not public.v10_hash_useful(new.file_hash) then return new; end if;
  select owner_id into o from listings where id = new.listing_id;
  select exists (select 1 from listing_media m join listings l on l.id = m.listing_id
                 where l.owner_id <> o and m.id <> new.id and m.kind = 'photo' and m.file_hash is not null
                   and public.v10_hash_close(m.file_hash, new.file_hash)) into dup;
  if dup and not exists (select 1 from reports where target_type = 'listing' and target_id = new.listing_id
                         and reporter_id = '00000000-0000-4000-8000-000000000001' and reason like 'Duplicate image%') then
    insert into reports(reporter_id, target_type, target_id, reason, details)
    values ('00000000-0000-4000-8000-000000000001', 'listing', new.listing_id, 'Duplicate image (auto)',
            'Same or very similar photo found on another account. Possible stolen photos.');
  end if;
  return new;
end $$;

-- ---------- 6. CHAT: naye accounts se links band, saboot pakka ------------
create or replace function public.v10_messages_guard() returns trigger
language plpgsql security definer set search_path = public as $$
declare p profiles%rowtype;
begin
  if auth.uid() is null or public.bypass() or pg_trigger_depth() > 1 then return new; end if;
  new.meta := '{}'::jsonb;  -- client apna meta nahi bana sakta
  if new.kind = 'text' then
    if length(coalesce(new.body, '')) > 2000 then raise exception 'Message is too long (max 2000 characters).'; end if;
    select * into p from profiles where id = auth.uid();
    if not coalesce(p.is_verified, false) and p.created_at > now() - interval '7 days'
       and new.body ~* '(https?://|www\.|wa\.me/|bit\.ly/|t\.me/|tinyurl\.|goo\.gl/)' then
      raise exception 'New members cannot send links in chat for the first 7 days. This protects everyone from fake payment links.';
    end if;
  elsif new.kind in ('image', 'video') then
    -- media sirf isi chat ke folder ki ho
    if split_part(coalesce(new.media_path, ''), '/', 1) <> new.conversation_id::text then
      raise exception 'Not allowed.';
    end if;
  end if;
  return new;
end $$;
drop trigger if exists ab_v10_messages_guard_t on public.messages;
create trigger ab_v10_messages_guard_t before insert on public.messages
for each row execute function public.v10_messages_guard();

-- ---------- 7. REVIEWS: verified log, ek banda ek dafa count ---------------
create or replace function public.v10_reviews_guard() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or public.bypass() then return new; end if;
  perform public.v10_gate(new.reviewer_id, 'review');
  if public.is_banned_user(new.reviewer_id) then raise exception 'Your account is restricted.'; end if;
  new.comment := nullif(left(btrim(coalesce(new.comment, '')), 600), '');
  return new;
end $$;
drop trigger if exists ab_v10_reviews_guard_t on public.reviews;
create trigger ab_v10_reviews_guard_t before insert on public.reviews
for each row execute function public.v10_reviews_guard();

-- rating: har reviewer ka sirf latest review count (ek dost 10 fake rentals karke 10 reviews nahi de sakta)
create or replace function public.recompute_rating(u uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform set_config('veloure.bypass', '1', true);
  with v as (
    select distinct on (r.reviewer_id) r.rating
    from reviews r
    where r.reviewed_user_id = u
      and public.review_is_visible(r.rent_request_id, r.created_at, r.reviewed_user_id)
    order by r.reviewer_id, r.created_at desc)
  update profiles p set
    rating_count = (select count(*) from v),
    rating_avg = coalesce((select round(avg(v.rating)::numeric, 2) from v), 0)
  where p.id = u;
  perform public.recompute_trust(u);
end $$;
revoke all on function public.recompute_rating(uuid) from public, anon, authenticated;

-- completed rental: same do log 30 din me sirf ek dafa count (fake rentals se trust score farming band)
create or replace function public.rr_stats() returns trigger language plpgsql security definer set search_path = public as $$
declare t text; repeat_pair boolean;
begin
  if new.status = 'returned' and old.status <> 'returned' then
    repeat_pair := exists (
      select 1 from rent_requests x
      where x.id <> new.id and x.status = 'returned' and x.updated_at > now() - interval '30 days'
        and least(x.renter_id, x.owner_id) = least(new.renter_id, new.owner_id)
        and greatest(x.renter_id, x.owner_id) = greatest(new.renter_id, new.owner_id));
    perform set_config('veloure.bypass', '1', true);
    if not repeat_pair then
      update profiles set completed_rentals = completed_rentals + 1 where id in (new.renter_id, new.owner_id);
      perform public.recompute_trust(new.renter_id);
      perform public.recompute_trust(new.owner_id);
    end if;
    select title into t from listings where id = new.listing_id;
    perform notify(new.renter_id, 'rate_experience', 'reviews', 'Rate your experience', coalesce(t, 'Your rental') || ': how did it go?',
      jsonb_build_object('request_id', new.id, 'listing_id', new.listing_id, 'user_id', new.owner_id));
    perform notify(new.owner_id, 'rate_experience', 'reviews', 'Rate your experience', coalesce(t, 'Your rental') || ': how did it go?',
      jsonb_build_object('request_id', new.id, 'listing_id', new.listing_id, 'user_id', new.renter_id));
  end if;
  return new;
end $$;

-- ---------- 8. REPORTS: fake accounts se auto-hide band --------------------
-- auto-hide / restrict me sirf woh reporter count jo email verified, 3 din purana aur banned nahi
create or replace function public.v10_reporter_counts(u uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select p.email_verified and not p.is_banned and p.created_at < now() - interval '3 days'
                   from profiles p where p.id = u), false)
$$;
revoke all on function public.v10_reporter_counts(uuid) from public, anon, authenticated;

create or replace function public.v10_reports_guard() returns trigger
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  if auth.uid() is null or public.bypass() or pg_trigger_depth() > 1 then return new; end if;
  if new.target_type = 'user' and new.target_id = auth.uid() then raise exception 'You cannot report yourself.'; end if;
  if new.target_type = 'listing' and exists (select 1 from listings where id = new.target_id and owner_id = auth.uid()) then
    raise exception 'You cannot report your own listing.';
  end if;
  if exists (select 1 from reports where reporter_id = auth.uid() and target_type = new.target_type
             and target_id = new.target_id and status = 'open') then
    raise exception 'You already reported this. We will review it.';
  end if;
  select count(*) into n from reports where reporter_id = auth.uid() and created_at > now() - interval '1 day';
  if n >= 10 then raise exception 'You can send 10 reports a day. Please try again tomorrow.'; end if;
  new.details := nullif(left(btrim(coalesce(new.details, '')), 1000), '');
  return new;
end $$;
drop trigger if exists ab_v10_reports_guard_t on public.reports;
create trigger ab_v10_reports_guard_t before insert on public.reports
for each row execute function public.v10_reports_guard();

create or replace function public.reports_after() returns trigger language plpgsql security definer set search_path = public as $$
declare n int; l listings%rowtype; thr int; sys constant uuid := '00000000-0000-4000-8000-000000000001';
begin
  thr := coalesce((setting('report_autohide_threshold') #>> '{}')::int, 3);
  if new.target_type = 'listing' then
    select count(distinct reporter_id) into n from reports where target_type = 'listing' and target_id = new.target_id
      and status <> 'dismissed' and reporter_id <> sys and public.v10_reporter_counts(reporter_id);
    select * into l from listings where id = new.target_id;
    if found and n >= thr and l.status = 'active' then
      perform set_config('veloure.bypass', '1', true);
      update listings set status = 'hidden_review' where id = l.id;
      perform notify(l.owner_id, 'listing_review', 'updates', 'Your listing is under review',
        l.title || ' was hidden while we check the reports.', jsonb_build_object('listing_id', l.id));
      perform notify_admins('report_threshold', 'Listing hidden after reports', l.title, jsonb_build_object('listing_id', l.id));
    end if;
  elsif new.target_type = 'user' then
    select count(distinct reporter_id) into n from reports where target_type = 'user' and target_id = new.target_id
      and status <> 'dismissed' and reporter_id <> sys and public.v10_reporter_counts(reporter_id);
    if n >= 5 then
      perform set_config('veloure.bypass', '1', true);
      update profiles set listing_restricted = true where id = new.target_id and not listing_restricted;
      if found then
        perform notify_admins('report_threshold', 'User restricted after reports', dname(new.target_id), jsonb_build_object('user_id', new.target_id));
      end if;
    end if;
  end if;
  return new;
end $$;

-- ---------- 9. ACCOUNT DELETE: dispute ke dauran bhaagna band --------------
create or replace function public.delete_my_account() returns void
language plpgsql security definer set search_path = public, auth as $$
begin
  if auth.uid() is null then raise exception 'Please log in.'; end if;
  if exists (select 1 from rent_requests where (renter_id = auth.uid() or owner_id = auth.uid()) and status in ('accepted','on_rent')) then
    raise exception 'You have an accepted or ongoing rental. Finish it before deleting your account.'; end if;
  if exists (select 1 from disputes where auth.uid() in (reporter_id, against_id) and status = 'open') then
    raise exception 'You have an open problem report. You can delete your account after it is reviewed.'; end if;
  delete from auth.users where id = auth.uid();
end $$;
grant execute on function public.delete_my_account() to authenticated;

-- ---------- 10. PICKUP ADDRESS: return ke 7 din baad band -----------------
create or replace function public.get_pickup_address(p_listing uuid) returns text
language sql stable security definer set search_path = public as $$
  select lp.pickup_address from listing_private lp join listings l on l.id = lp.listing_id
  where lp.listing_id = p_listing and (
    l.owner_id = auth.uid()
    or exists (select 1 from rent_requests r where r.listing_id = p_listing and r.renter_id = auth.uid()
               and (r.status in ('accepted','on_rent')
                    or (r.status = 'returned' and r.updated_at > now() - interval '7 days'))))
$$;
grant execute on function public.get_pickup_address(uuid) to authenticated;

-- ---------- 11. STORAGE (S3-compatible buckets) ---------------------------
-- Har bucket me sirf photo/video; HTML/SVG/APK jaisi files upload nahi hongi.
-- 'image/jpg', 'video/mov', 'video/3gp' purani app builds ke liye rakhe hain.
update storage.buckets set file_size_limit = 5242880,
  allowed_mime_types = array['image/jpeg','image/jpg','image/png','image/webp','image/heic','image/heif']
 where id in ('avatars', 'id-docs');
update storage.buckets set file_size_limit = 6291456,
  allowed_mime_types = array['image/jpeg','image/jpg','image/png','image/webp','image/heic','image/heif']
 where id in ('verification', 'payment-proofs');
update storage.buckets set file_size_limit = 20971520,
  allowed_mime_types = array['image/jpeg','image/jpg','image/png','image/webp','image/heic','image/heif',
                             'video/mp4','video/quicktime','video/mov','video/webm','video/3gpp','video/3gp',
                             'video/x-matroska','video/m4v']
 where id in ('listing-media', 'chat-media', 'rental-checks');

-- chat-media: pehle "for all" tha, yaani doosra banda aapki bheji photo delete/overwrite kar sakta tha.
-- Ab: dono dekh sakte hain, dono upload kar sakte hain, delete/overwrite koi nahi (chat ka saboot pakka).
drop policy if exists v_chat_all on storage.objects;
drop policy if exists v10_chat_read on storage.objects;
drop policy if exists v10_chat_insert on storage.objects;
create policy v10_chat_read on storage.objects for select to authenticated
  using (bucket_id = 'chat-media' and exists (
    select 1 from public.conversations c
    where c.id::text = (storage.foldername(name))[1] and auth.uid() in (c.user_a, c.user_b)));
create policy v10_chat_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'chat-media' and exists (
    select 1 from public.conversations c
    where c.id::text = (storage.foldername(name))[1] and auth.uid() in (c.user_a, c.user_b)
      and not public.is_blocked(c.user_a, c.user_b)));

-- rental-checks: sirf jisne upload kiya wahi delete kar sake (aur jab koi record use na kar raha ho)
drop policy if exists v8_rc_del on storage.objects;
create policy v8_rc_del on storage.objects for delete to authenticated
  using (bucket_id = 'rental-checks'
         and coalesce(owner_id, owner::text) = auth.uid()::text
         and public.is_request_participant((storage.foldername(name))[1])
         and public.rc_object_free(name));

-- ---------- DONE -----------------------------------------------------------
-- Phone verification ON karne ke liye (SMS provider set karne ke baad):
--   update public.app_settings set value = '{"enabled":true,"required":false}' where key = 'phone_verification';
-- Publish / rent ke liye phone zaroori karna ho:
--   update public.app_settings set value = '{"enabled":true,"required":true}' where key = 'phone_verification';
