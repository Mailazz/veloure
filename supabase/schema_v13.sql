-- =====================================================================
-- VELOURE schema_v13 (v12 ke BAAD chalao; dobara chalane se kuch nahi bigadta)
--  Apni listings Home (Featured / Best sellers) aur Search / Explore me nahi dikhengi.
--  (Apni listings Profile > My listings me pehle ki tarah hain.)
-- =====================================================================

-- Search / Explore: v12 wala hi, bas apni listings bahar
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
    where l.owner_id is distinct from auth.uid()
      and (not coalesce(p_verified_only, false) or p.is_verified)
  )
  select f.id, count(*) over () as total from f
  order by f.ord
  limit greatest(p_limit, 1) offset greatest(p_offset, 0);
$$;
grant execute on function public.search_listing_ids_v12(text,text[],text,text,text[],text[],text[],text[],text[],text[],int,int,date,date,text,int,int,boolean) to authenticated;

-- Home: Featured (boosted, max 4) + Best sellers, apni listings ke baghair
create or replace function public.home_best_sellers() returns table (id uuid, boosted boolean)
language sql stable security definer set search_path = public as $$
  with b as (
    select ab.listing_id as lid from active_boosts ab join listings l on l.id = ab.listing_id
    where l.status = 'active' and l.owner_id is distinct from auth.uid()
      and not is_blocked(auth.uid(), l.owner_id) and not owner_banned(l.owner_id)
    order by md5(ab.listing_id::text || to_char(now(), 'YYYYMMDDHH24')) limit 4),
  s as (
    select bs.id as lid from best_sellers bs join listings l on l.id = bs.id
    where bs.score > 0 and l.owner_id is distinct from auth.uid() and bs.id not in (select lid from b)
    order by bs.score desc
    limit 16)
  select lid, true from b union all select lid, false from s;
$$;
grant execute on function public.home_best_sellers() to authenticated;
