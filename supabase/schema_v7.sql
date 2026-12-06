-- =====================================================================
-- Veloure schema_v7 (v6 ke baad chalao; baar baar chalane se kuch nahi bigadta)
--  1. Listing me "measurements" (optional text)
--  2. Saved alerts: user search save kare, nayi matching listing aane par bell notification
-- =====================================================================

-- ---------- 1. MEASUREMENTS ------------------------------------------
alter table public.listings add column if not exists measurements text;
alter table public.listings drop constraint if exists listings_measurements_len;
alter table public.listings add constraint listings_measurements_len
  check (measurements is null or char_length(measurements) <= 300);

-- ---------- 2. SAVED ALERTS ------------------------------------------
create table if not exists public.saved_searches (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references public.profiles(id) on delete cascade,
  label      text not null,
  q          text not null default '',
  category   text,
  types      text[],
  max_price  int,
  created_at timestamptz not null default now()
);
create index if not exists saved_searches_user_idx on public.saved_searches(user_id);
alter table public.saved_searches enable row level security;
drop policy if exists saved_searches_read on public.saved_searches;
create policy saved_searches_read on public.saved_searches for select to authenticated using (user_id = auth.uid());
drop policy if exists saved_searches_delete on public.saved_searches;
create policy saved_searches_delete on public.saved_searches for delete to authenticated using (user_id = auth.uid());
grant select, delete on public.saved_searches to authenticated;
revoke insert, update on public.saved_searches from anon, authenticated;

-- poora lafz match (men se women nahi aata), search_listing_ids jaisa hi
create or replace function public.text_matches(p_text text, p_q text) returns boolean
language sql stable set search_path = public, extensions as $$
  select coalesce(trim(p_q),'') = '' or not exists (
    select 1 from unnest(regexp_split_to_array(lower(trim(p_q)), '\s+')) w
    where w <> '' and not (
      p_text ~ ('\m' || regexp_replace(w, '([.^$*+?()\[\]{}|\\])', '\\\1', 'g'))
      or (length(w) >= 5 and word_similarity(w, p_text) >= 0.6)));
$$;

-- alert save karo (max 10 per user, same alert dobara nahi)
create or replace function public.save_search(
  p_label text, p_q text default '', p_category text default null,
  p_types text[] default null, p_max int default null)
returns uuid language plpgsql security definer set search_path = public, extensions as $$
declare uid uuid := auth.uid(); n int; rid uuid; q2 text := left(lower(trim(coalesce(p_q,''))), 80);
begin
  if uid is null then raise exception 'Please log in first.'; end if;
  if q2 = '' and p_category is null and p_max is null then
    raise exception 'Pick a category, a word or a price first, then save the alert.';
  end if;
  if p_category is not null and p_category not in
     ('men','women','footwear_men','footwear_women','women_accessories','kids','old_age','bags') then
    raise exception 'Unknown category.';
  end if;
  select id into rid from saved_searches
   where user_id = uid and q = q2 and category is not distinct from p_category
     and types is not distinct from p_types and max_price is not distinct from p_max;
  if rid is not null then return rid; end if;
  select count(*) into n from saved_searches where user_id = uid;
  if n >= 10 then raise exception 'You can keep up to 10 alerts. Delete one first.'; end if;
  insert into saved_searches(user_id, label, q, category, types, max_price)
  values (uid, left(coalesce(nullif(trim(p_label),''), 'My alert'), 60), q2, p_category, p_types, p_max)
  returning id into rid;
  return rid;
end $$;
revoke all on function public.save_search(text,text,text,text[],int) from public, anon;
grant execute on function public.save_search(text,text,text,text[],int) to authenticated;

-- nayi listing pehli baar live ho to matching alerts ko notification
create or replace function public.saved_search_notify() returns trigger
language plpgsql security definer set search_path = public, extensions as $$
declare s record; price int;
begin
  if new.status <> 'active' then return new; end if;
  if tg_op = 'UPDATE' and old.status <> 'draft' then return new; end if;
  if owner_banned(new.owner_id) then return new; end if;
  for s in
    select distinct on (ss.user_id) ss.user_id, ss.label, ss.types, ss.max_price
    from saved_searches ss
    where ss.user_id <> new.owner_id
      and not is_blocked(ss.user_id, new.owner_id)
      and (ss.category is null or ss.category = new.category)
      and (ss.types is null or (('rent' = any(ss.types) and new.is_for_rent) or ('sale' = any(ss.types) and new.is_for_sale)))
      and text_matches(new.search_text, ss.q)
    order by ss.user_id, ss.created_at
    limit 50
  loop
    price := case when s.types = array['sale'] then new.sale_price
                  when s.types = array['rent'] then new.rent_price_per_day
                  else coalesce(new.rent_price_per_day, new.sale_price) end;
    if s.max_price is null or price is null or price <= s.max_price then
      perform notify(s.user_id, 'saved_search', 'updates', 'New match: ' || s.label,
                     new.title, jsonb_build_object('listing_id', new.id));
    end if;
  end loop;
  return new;
end $$;
drop trigger if exists saved_search_notify_t on public.listings;
create trigger saved_search_notify_t after insert or update of status on public.listings
  for each row execute function public.saved_search_notify();
