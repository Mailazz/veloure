-- =====================================================================
-- VELOURE schema_v12 (v11 ke BAAD chalao; dobara chalane se kuch nahi bigadta)
--  1. Rental agreement: request ACCEPT hote hi agreement banta hai (jora, dates, kiraya,
--     cash deposit, handover). Dono "I AGREE" dabayein, tabhi owner HANDED OVER kar sakta hai.
--     Agree karte waqt tak ki "before" condition photos agreement me save ho jaati hain.
--     Jhagre (dispute) me yahi saboot hai. Veloure paisa nahi leta, sirf record rakhta hai.
--  2. Search: "CNIC verified sellers only" filter (search_listing_ids_v12)
-- =====================================================================

-- ---------- 1. RENTAL AGREEMENT -------------------------------------------
create table if not exists public.rental_agreements (
  rent_request_id    uuid primary key references public.rent_requests(id) on delete cascade,
  terms              jsonb not null,
  owner_accepted_at  timestamptz,
  renter_accepted_at timestamptz,
  created_at         timestamptz not null default now()
);
alter table public.rental_agreements enable row level security;
drop policy if exists ra_read on public.rental_agreements;
create policy ra_read on public.rental_agreements for select to authenticated using (
  public.is_admin() or exists (select 1 from public.rent_requests r
    where r.id = rent_request_id and auth.uid() in (r.renter_id, r.owner_id)));
revoke insert, update, delete on public.rental_agreements from anon, authenticated;

-- agreement ki shartein: accept ke waqt ki listing details ka snapshot (baad me price badle to bhi yahi rahe)
create or replace function public.v12_agreement_terms(p_request uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'listing_id', l.id,
    'title', l.title,
    'owner', dname(r.owner_id),
    'renter', dname(r.renter_id),
    'start_date', r.start_date,
    'end_date', r.end_date,
    'days', (r.end_date - r.start_date + 1),
    'rent_per_day', l.rent_price_per_day,
    'total_rent', coalesce(l.rent_price_per_day, 0) * (r.end_date - r.start_date + 1),
    'cash_deposit', coalesce(l.rent_deposit, 0),
    'handover', l.delivery,
    'condition', l.condition,
    'size', l.size)
  from rent_requests r join listings l on l.id = r.listing_id
  where r.id = p_request
$$;
revoke all on function public.v12_agreement_terms(uuid) from public, anon, authenticated;

-- request accept hote hi agreement bana do
create or replace function public.v12_agreement_on_accept() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'accepted' and old.status <> 'accepted' then
    insert into rental_agreements(rent_request_id, terms)
    values (new.id, public.v12_agreement_terms(new.id))
    on conflict (rent_request_id) do nothing;
  end if;
  return new;
end $$;
drop trigger if exists v12_agreement_on_accept_t on public.rent_requests;
create trigger v12_agreement_on_accept_t after update on public.rent_requests
for each row execute function public.v12_agreement_on_accept();

-- pehle se accepted requests ke liye bhi agreement bana do
insert into public.rental_agreements(rent_request_id, terms)
select r.id, public.v12_agreement_terms(r.id) from public.rent_requests r
where r.status = 'accepted'
on conflict (rent_request_id) do nothing;

-- HANDED OVER sirf tab jab dono ne agreement accept kiya ho
create or replace function public.v12_handover_needs_agreement() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null or public.bypass() then return new; end if;
  if old.status = 'accepted' and new.status = 'on_rent' and not exists (
       select 1 from rental_agreements a where a.rent_request_id = new.id
         and a.owner_accepted_at is not null and a.renter_accepted_at is not null) then
    raise exception 'Both of you need to accept the rental agreement first. Tap AGREEMENT on the rent request.';
  end if;
  return new;
end $$;
drop trigger if exists zz_v12_handover_t on public.rent_requests;
create trigger zz_v12_handover_t before update on public.rent_requests
for each row execute function public.v12_handover_needs_agreement();

-- app ke liye: agreement + kisne accept kiya
create or replace function public.get_rental_agreement(p_request uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'terms', a.terms,
    'owner_accepted_at', a.owner_accepted_at,
    'renter_accepted_at', a.renter_accepted_at,
    'i_am_owner', r.owner_id = auth.uid())
  from rental_agreements a join rent_requests r on r.id = a.rent_request_id
  where a.rent_request_id = p_request and (auth.uid() in (r.owner_id, r.renter_id) or public.is_admin())
$$;
grant execute on function public.get_rental_agreement(uuid) to authenticated;

create or replace function public.accept_rental_agreement(p_request uuid) returns void
language plpgsql security definer set search_path = public as $$
declare r rent_requests%rowtype; a rental_agreements%rowtype; me uuid := auth.uid(); photos jsonb;
begin
  select * into r from rent_requests where id = p_request and me in (owner_id, renter_id);
  if not found then raise exception 'Not allowed.'; end if;
  if r.status <> 'accepted' then raise exception 'The agreement can be accepted only before handover.'; end if;
  select * into a from rental_agreements where rent_request_id = p_request for update;
  if not found then
    insert into rental_agreements(rent_request_id, terms) values (p_request, public.v12_agreement_terms(p_request))
    returning * into a;
  end if;
  -- is waqt tak ki "before" condition photos agreement me likh lo (saboot)
  select coalesce(jsonb_agg(p), '[]'::jsonb) into photos
    from (select unnest(photos) p from rental_checks where rent_request_id = p_request and type = 'before') x;
  update rental_agreements set
    owner_accepted_at  = case when me = r.owner_id  then coalesce(owner_accepted_at, now())  else owner_accepted_at end,
    renter_accepted_at = case when me = r.renter_id then coalesce(renter_accepted_at, now()) else renter_accepted_at end,
    terms = terms || jsonb_build_object('before_photos', photos)
  where rent_request_id = p_request;
  perform notify(case when me = r.owner_id then r.renter_id else r.owner_id end, 'agreement', 'requests',
    'Rental agreement accepted', dname(me) || ' accepted the rental agreement.',
    jsonb_build_object('request_id', p_request, 'listing_id', r.listing_id));
end $$;
grant execute on function public.accept_rental_agreement(uuid) to authenticated;

-- ---------- 2. SEARCH: CNIC VERIFIED SELLERS ONLY ---------------------------
-- purana smart search (v9) waisa hi chalta hai; ye usi ke results ko verified sellers tak filter karta hai
create or replace function public.search_listing_ids_v12(
  p_q text default null, p_types text[] default null, p_category text default null, p_style text default null,
  p_occasions text[] default null, p_brands text[] default null, p_sizes text[] default null,
  p_colours text[] default null, p_conditions text[] default null, p_cities text[] default null,
  p_min int default null, p_max int default null, p_from date default null, p_to date default null,
  p_sort text default 'newest', p_limit int default 20, p_offset int default 0,
  p_verified_only boolean default false)
returns table (id uuid, total bigint)
language sql stable security definer set search_path = public as $$
  with s as (
    select x.id, x.ord
    from public.search_listing_ids(p_q, p_types, p_category, p_style, p_occasions, p_brands, p_sizes,
           p_colours, p_conditions, p_cities, p_min, p_max, p_from, p_to, p_sort, 1000, 0)
         with ordinality as x(id, total, ord)
  ), f as (
    select s.id, s.ord from s
    join listings l on l.id = s.id
    join profiles p on p.id = l.owner_id
    where not coalesce(p_verified_only, false) or p.is_verified
  )
  select f.id, count(*) over () as total from f
  order by f.ord
  limit greatest(p_limit, 1) offset greatest(p_offset, 0);
$$;
grant execute on function public.search_listing_ids_v12(text,text[],text,text,text[],text[],text[],text[],text[],text[],int,int,date,date,text,int,int,boolean) to authenticated;
