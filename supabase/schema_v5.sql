-- Veloure v5 (v4 ke baad chalao). Idempotent: dobara chalane se kuch nahi bigarta.
-- 1) Draft publish hote hi "Your listing is live" notification
-- 2) Chats: Archive + people search

-- ---------- 1. LISTING LIVE NOTIFICATION ----------
create or replace function public.listing_live_notify() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status::text = 'active' and (tg_op = 'INSERT' or old.status::text = 'draft') then
    perform notify(new.owner_id, 'listing_live', 'updates', 'Your listing is live',
      coalesce(nullif(new.title, ''), 'Your item') || ' is now published.',
      jsonb_build_object('listing_id', new.id));
  end if;
  return new;
end $$;

drop trigger if exists listing_live_notify_t on public.listings;
create trigger listing_live_notify_t after insert or update of status on public.listings
  for each row execute function public.listing_live_notify();

-- ---------- 2. CHAT ARCHIVE ----------
alter table public.conversation_prefs add column if not exists archived_at timestamptz;

-- action: mute | unmute | hide | mark_unread | archive | unarchive
create or replace function public.set_conversation_pref(p_conv uuid, p_action text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from conversations where id = p_conv and auth.uid() in (user_a,user_b)) then
    raise exception 'Not allowed.'; end if;
  insert into conversation_prefs(conversation_id, user_id) values (p_conv, auth.uid()) on conflict do nothing;
  if p_action = 'mute' then update conversation_prefs set muted = true where conversation_id = p_conv and user_id = auth.uid();
  elsif p_action = 'unmute' then update conversation_prefs set muted = false where conversation_id = p_conv and user_id = auth.uid();
  elsif p_action = 'hide' then update conversation_prefs set hidden_at = now() where conversation_id = p_conv and user_id = auth.uid();
  elsif p_action = 'mark_unread' then update conversation_prefs set marked_unread = true where conversation_id = p_conv and user_id = auth.uid();
  elsif p_action = 'archive' then update conversation_prefs set archived_at = now() where conversation_id = p_conv and user_id = auth.uid();
  elsif p_action = 'unarchive' then update conversation_prefs set archived_at = null where conversation_id = p_conv and user_id = auth.uid();
  end if;
end $$;
grant execute on function public.set_conversation_pref(uuid,text) to authenticated;

-- archived: naya message aate hi chat khud wapas inbox me aa jati hai
drop function if exists public.my_conversations();
create function public.my_conversations() returns table (
  id uuid, listing_id uuid, listing_title text, listing_thumb text,
  other_id uuid, other_name text, other_username text, other_avatar text,
  last_message_at timestamptz, last_message_preview text, last_message_kind text,
  unread_count bigint, muted boolean, marked_unread boolean,
  i_am_owner boolean, has_pending_request boolean, is_system boolean, archived boolean)
language sql stable security definer set search_path = public as $$
  select c.id, c.listing_id, l.title,
    (select m.storage_path from listing_media m where m.listing_id = l.id and m.kind='photo' order by m.position limit 1),
    o.id, coalesce(nullif(o.full_name,''), o.username), o.username, o.avatar_url,
    c.last_message_at, c.last_message_preview, c.last_message_kind,
    (select count(*) from messages x where x.conversation_id = c.id and x.sender_id <> auth.uid() and x.read_at is null),
    coalesce(p.muted,false), coalesce(p.marked_unread,false),
    (l.owner_id = auth.uid()),
    exists (select 1 from rent_requests r where r.listing_id = c.listing_id and r.owner_id = auth.uid()
            and r.status = 'pending' and r.renter_id = o.id),
    (o.id = '00000000-0000-4000-8000-000000000001'::uuid),
    (p.archived_at is not null and c.last_message_at <= p.archived_at)
  from conversations c
  join profiles o on o.id = case when c.user_a = auth.uid() then c.user_b else c.user_a end
  left join listings l on l.id = c.listing_id
  left join conversation_prefs p on p.conversation_id = c.id and p.user_id = auth.uid()
  where auth.uid() in (c.user_a, c.user_b)
    and (p.hidden_at is null or c.last_message_at > p.hidden_at)
    and not is_blocked(c.user_a, c.user_b)
  order by c.last_message_at desc;
$$;
grant execute on function public.my_conversations() to authenticated;

-- ---------- 3. PEOPLE SEARCH (username ya naam se) ----------
create or replace function public.search_users(p_q text)
returns table (id uuid, username text, full_name text, avatar_url text, is_verified boolean)
language sql stable security definer set search_path = public as $$
  with q as (select regexp_replace(ltrim(btrim(coalesce(p_q,'')), '@'), '([%_\\])', '\\\1', 'g') as t)
  select p.id, p.username, p.full_name, p.avatar_url, coalesce(p.is_verified, false)
  from profiles p, q
  where auth.uid() is not null
    and length(q.t) >= 2
    and p.id <> auth.uid()
    and p.id <> '00000000-0000-4000-8000-000000000001'::uuid
    and not is_blocked(auth.uid(), p.id)
    and not owner_banned(p.id)
    and (p.username ilike q.t || '%' or p.full_name ilike '%' || q.t || '%')
  order by (lower(p.username) = lower(q.t)) desc, p.username
  limit 20;
$$;
grant execute on function public.search_users(text) to authenticated;
