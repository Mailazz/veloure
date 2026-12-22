-- =====================================================================
-- Veloure schema_v9 (v8 ke baad chalao; baar baar chalane se kuch nahi bigadta)
--  Smart search:
--   * filler lafz ignore ("things", "stuff", "items", "for", "wala"...)
--   * milte-julte lafz: girls/ladies/female/larki -> women, boys/gents -> men,
--     shoes/sandals/khussa/joota -> footwear, purse/clutch -> bags,
--     shaadi/bridal/dulhan/mehndi -> wedding, jhumka/earrings -> jewellery, ...
--   * "men" se "women" ab bhi nahi aata (pura lafz match hota hai)
-- =====================================================================

create or replace function public.search_stop(w text) returns boolean
language sql immutable as $$
  select w = any (array[
    'thing','things','stuff','item','items','product','products','clothes','clothing','wear',
    'for','the','and','a','an','of','in','on','my','me','some','any','all','best','good','new',
    'cheap','nice','beautiful','pretty','latest','available','want','need','looking',
    'wala','wali','wale','ka','ki','ke','ko','aur','or','with','to','at'
  ]);
$$;

create or replace function public.search_expand(w text) returns text[]
language sql immutable as $$
  select coalesce((
    select array_agg(distinct t) from (
      select unnest(g) t
      from (values
        (array['women','womens','woman','ladies','lady','girl','girls','female','females','madam','aurat','auratein','larki','larkiyan','ladki','ladkiyan']),
        (array['men','mens','man','gents','gent','boy','boys','male','males','mard','mardana','ladka','larka','gentleman','gentlemen']),
        (array['footwear','shoes','shoe','sandal','sandals','heel','heels','sneaker','sneakers','khussa','khussay','khussas','joota','jootay','jooti','jootiyan','chappal','chappals','slippers','flats','pumps','boots']),
        (array['bags','bag','handbag','handbags','purse','purses','clutch','clutches','tote','potli']),
        (array['accessories','accessory','jewellery','jewelry','jewel','earring','earrings','jhumka','jhumkay','necklace','bangle','bangles','choorian','churiyan','tikka','matha','patti','bracelet','ring','rings','jhoomar','nath']),
        (array['kids','kid','children','child','baby','babies','infant','toddler','bachay','bachon','bacha','bachi','bachiyan']),
        (array['old','age','elderly','senior','seniors','aged','dadi','nani','buzurg','buzurgan','grandma','grandmother','grandpa']),
        (array['wedding','shaadi','shadi','bridal','bride','dulhan','barat','baraat','walima','valima','nikah','mehndi','mayun','engagement','rukhsati','groom','dulha']),
        (array['lehenga','lehnga','lehengas','ghagra','gharara','sharara']),
        (array['kurta','kurtas','kurti','kurtis','kameez','qameez','shalwar','salwar']),
        (array['saree','sarees','sari','saris','saari']),
        (array['dress','dresses','frock','frocks','gown','gowns','maxi']),
        (array['suit','suits','coat','blazer','waistcoat','sherwani'])
      ) v(g)
      where w = any (g)
    ) s
  ), '{}'::text[]) || array[w];
$$;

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
      -- har (filler ke ilawa) lafz ke liye: uska ya uske milte-julte lafzon mein se koi ek match ho
      and (coalesce(trim(p_q),'') = '' or not exists (
            select 1 from unnest(regexp_split_to_array(replace(lower(trim(p_q)), '''', ''), '[\s,.;:!?]+')) w
            where w <> '' and not public.search_stop(w) and not (
              exists (select 1 from unnest(public.search_expand(w)) x
                      where l.search_text ~ ('\m' || regexp_replace(x, '([.^$*+?()\[\]{}|\\])', '\\\1', 'g')))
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
grant execute on function public.search_listing_ids(text,text[],text,text,text[],text[],text[],text[],text[],text[],int,int,date,date,text,int,int) to anon, authenticated;
