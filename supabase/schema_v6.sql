-- =====================================================================
-- Veloure schema_v6 (v5 ke baad chalao; baar baar chalane se kuch nahi bigadta)
--  1. 8 categories (men, women, footwear_men, footwear_women, women_accessories,
--     kids, old_age, bags)
--  2. Search: ab poora lafz match hota hai ("men" se "women" nahi aata)
--  3. Home Best Sellers: 4 listings ko free 14-din ka boost
-- =====================================================================

-- ---------- 1. CATEGORIES --------------------------------------------
do $$ declare c record; begin
  for c in select conname from pg_constraint
           where conrelid = 'public.listings'::regclass and contype = 'c'
             and pg_get_constraintdef(oid) ilike '%category%' loop
    execute format('alter table public.listings drop constraint %I', c.conname);
  end loop;
end $$;

update public.listings set category = case
  when category = 'footwear' then 'footwear_women'
  when category = 'accessories' and title ilike '%bag%' then 'bags'
  when category = 'accessories' then 'women_accessories'
  else category end
where category is not null;

alter table public.listings add constraint listings_category_check
  check (category in ('men','women','footwear_men','footwear_women','women_accessories','kids','old_age','bags'));

-- search ke liye har category ke saaf lafz
create or replace function public.category_keywords(p text) returns text
language sql immutable as $$
  select case p
    when 'men'               then 'men mens man gents'
    when 'women'             then 'women womens woman ladies'
    when 'footwear_men'      then 'footwear shoes men mens'
    when 'footwear_women'    then 'footwear shoes heels women womens'
    when 'women_accessories' then 'accessories jewellery women womens'
    when 'kids'              then 'kids children child'
    when 'old_age'           then 'old age elderly senior'
    when 'bags'              then 'bags bag handbag'
    else '' end;
$$;

-- purane trigger ke BAAD chalta hai (naam 'zz' se shuru) aur lafz jodta hai
create or replace function public.listings_search_kw() returns trigger
language plpgsql as $$
begin
  new.search_text := new.search_text || ' ' || public.category_keywords(new.category);
  return new;
end $$;
drop trigger if exists zz_listings_search_kw_t on public.listings;
create trigger zz_listings_search_kw_t before insert or update on public.listings
  for each row execute function public.listings_search_kw();

-- sab purani listings ka search_text dobara banao
update public.listings set category = category;

-- ---------- 2. SEARCH ------------------------------------------------
create or replace function public.search_listing_ids(
  p_q text default null, p_types text[] default null, p_category text default null, p_style text default null,
  p_occasions text[] default null, p_brands text[] default null, p_sizes text[] default null,
  p_colours text[] default null, p_conditions text[] default null, p_cities text[] default null,
  p_min int default null, p_max int default null, p_from date default null, p_to date default null,
  p_sort text default 'newest', p_limit int default 20, p_offset int default 0)
returns table (id uuid, total bigint)
language sql stable security definer set search_path = public, extensions as $$
  with f as (
    select l.id, l.created_at,
      case when p_types = array['sale'] then l.sale_price
           when p_types = array['rent'] then l.rent_price_per_day
           else coalesce(l.rent_price_per_day, l.sale_price) end as price,
      (select count(*) from favorites x where x.listing_id = l.id) as favs,
      exists (select 1 from active_boosts b where b.listing_id = l.id) as boosted
    from listings l
    where l.status in ('active','on_rent')
      and not is_blocked(auth.uid(), l.owner_id)
      and not owner_banned(l.owner_id)
      and (coalesce(trim(p_q),'') = '' or not exists (
            select 1 from unnest(regexp_split_to_array(lower(trim(p_q)), '\s+')) w
            where w <> '' and not (
              l.search_text ~ ('\m' || regexp_replace(w, '([.^$*+?()\[\]{}|\\])', '\\\1', 'g'))
              or (length(w) >= 5 and word_similarity(w, l.search_text) >= 0.6))))
      and (p_types is null or (('rent' = any(p_types) and l.is_for_rent) or ('sale' = any(p_types) and l.is_for_sale)))
      and (p_category is null or l.category = p_category)
      and (p_style is null or l.style = p_style)
      and (p_occasions is null or l.occasions && p_occasions)
      and (p_brands is null or lower(l.brand) = any (select lower(x) from unnest(p_brands) x))
      and (p_sizes is null or l.size = any(p_sizes))
      and (p_colours is null or lower(l.colour) = any (select lower(x) from unnest(p_colours) x))
      and (p_conditions is null or l.condition = any(p_conditions))
      and (p_cities is null or l.city = any(p_cities))
      and (p_from is null or p_to is null or not exists (
            select 1 from rent_requests r where r.listing_id = l.id and r.status in ('accepted','on_rent')
              and daterange(r.start_date, r.end_date, '[]') && daterange(p_from, p_to, '[]')))
  ), h as (
    select * from f where (p_min is null or f.price >= p_min) and (p_max is null or f.price <= p_max)
  ), g as (
    select h.*, row_number() over (
      partition by (h.boosted and coalesce(p_sort,'newest') in ('newest','saved'))
      order by case when p_sort = 'saved' then h.favs end desc nulls last, h.created_at desc) as rn
    from h
  )
  select g.id, count(*) over () as total from g
  order by
    case when p_sort = 'price_asc'  then g.price end asc nulls last,
    case when p_sort = 'price_desc' then g.price end desc nulls last,
    case when coalesce(p_sort,'newest') in ('newest','saved') then
      case when g.boosted then ((g.rn - 1) / 2) * 3 + ((g.rn - 1) % 2) else (g.rn - 1) * 3 + 2 end end asc nulls last,
    g.created_at desc
  limit greatest(p_limit,1) offset greatest(p_offset,0);
$$;

-- popular chips: category ke saaf naam
create or replace function public.popular_search_terms() returns table (term text)
language sql stable security definer set search_path = public as $$
  select t from (
    select lower(brand) t from listings where status in ('active','on_rent') and brand_type = 'named' and coalesce(brand,'') <> ''
    union all
    select lower(o) from listings, unnest(occasions) o where status in ('active','on_rent')
    union all
    select case category
             when 'footwear_men' then 'men footwear' when 'footwear_women' then 'women footwear'
             when 'women_accessories' then 'women accessories' when 'old_age' then 'old age'
             else category end
    from listings where status in ('active','on_rent') and category is not null
  ) x group by t order by count(*) desc, t limit 8;
$$;

-- home tile: accessories/footwear/bags
create or replace function public.category_tiles() returns table (tile text, storage_path text)
language sql stable security definer set search_path = public as $$
  with t(tile) as (values ('wedding'),('western'),('everyday'),('accessories'))
  select t.tile, (
    select (select m.storage_path from listing_media m where m.listing_id = l.id and m.kind='photo' order by m.position limit 1)
    from listings l
    where l.status in ('active','on_rent')
      and case t.tile
        when 'wedding'     then l.occasions && array['wedding','nikkah','mehndi','barat','walima','engagement']
        when 'western'     then l.style = 'western'
        when 'everyday'    then l.occasions && array['casual','formal','party']
        else l.category in ('women_accessories','footwear_men','footwear_women','bags') end
    order by (select count(*) from favorites f where f.listing_id = l.id) desc, l.created_at desc
    limit 1)
  from t;
$$;

-- ---------- 3. HOME BEST SELLERS: 4 listings ko free boost -----------
-- (chaaron ke naam neeche likhe hain; naam badalna ho to yahan badlo)
insert into public.boosts (listing_id, owner_id, ends_at)
select l.id, l.owner_id, now() + interval '14 days'
from public.listings l
where l.status = 'active'
  and (l.title ilike 'Brown Suede Bomber%' or l.title ilike 'Black Hand-Embroidered%'
    or l.title ilike 'Burgundy Satin Cape%' or l.title ilike 'Charcoal Tweed%')
  and not exists (select 1 from public.active_boosts b where b.listing_id = l.id);

