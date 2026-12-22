-- =====================================================================
-- VELOURE schema_v16 (v15 ke BAAD chalao; dobara chalane se kuch nahi bigadta)
--  Thumbnails: app ab har listing photo ke saath ek ~300px thumbnail bhi upload karti hai
--  (listing_media.thumb_path, ye column schema_v3 se maujood hai, koi naya column nahi).
--  Chats inbox me item ki chhoti photo ab thumbnail se aati hai (thumbnail na ho to full photo).
--  Koi naya permission / policy nahi chahiye: thumbnail usi user ke folder me listing-media bucket me jati hai.
-- =====================================================================

create or replace function public.my_conversations() returns table (
  id uuid, listing_id uuid, listing_title text, listing_thumb text,
  other_id uuid, other_name text, other_username text, other_avatar text,
  last_message_at timestamptz, last_message_preview text, last_message_kind text,
  unread_count bigint, muted boolean, marked_unread boolean,
  i_am_owner boolean, has_pending_request boolean, is_system boolean, archived boolean)
language sql stable security definer set search_path = public as $$
  select c.id, c.listing_id, l.title,
    (select coalesce(m.thumb_path, m.storage_path) from listing_media m where m.listing_id = l.id and m.kind='photo' order by m.position limit 1),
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
