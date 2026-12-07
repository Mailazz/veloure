-- =====================================================================
-- Veloure schema_v8 (v7 ke baad chalao; baar baar chalane se kuch nahi bigadta)
--  1. Welcome chat: "Welcome to Veloure" pehle, "3 safety tips" uske baad
--  2. Condition proof: naya type 'received' (courier unboxing video), photos + video
--  3. Proof hatana: sirf wahi jisne upload kiya (open dispute ho to nahi)
-- =====================================================================

-- ---------- 1. WELCOME ORDER -----------------------------------------
create or replace function public.messages_welcome_order() returns trigger
language plpgsql as $$
begin
  if new.sender_id = '00000000-0000-4000-8000-000000000001'::uuid
     and new.kind = 'text' and left(coalesce(new.body,''), 19) = 'Welcome to Veloure!' then
    new.created_at := new.created_at - interval '2 seconds';
  end if;
  return new;
end $$;
drop trigger if exists aa_welcome_order_t on public.messages;
create trigger aa_welcome_order_t before insert on public.messages
  for each row execute function public.messages_welcome_order();

-- purane users: welcome message ko 2 second pehle kar do (sirf jahan dono ka time barabar hai)
update public.messages w
   set created_at = w.created_at - interval '2 seconds'
 where w.sender_id = '00000000-0000-4000-8000-000000000001'::uuid
   and left(coalesce(w.body,''), 19) = 'Welcome to Veloure!'
   and exists (select 1 from public.messages t
               where t.conversation_id = w.conversation_id
                 and t.sender_id = w.sender_id
                 and t.created_at = w.created_at
                 and left(coalesce(t.body,''), 13) = '3 safety tips');

-- ---------- 2. CONDITION PROOF: 'received' type -----------------------
do $$
declare cn text;
begin
  for cn in select c.conname from pg_constraint c
            where c.conrelid = 'public.rental_checks'::regclass and c.contype = 'c'
              and pg_get_constraintdef(c.oid) ilike '%before%' loop
    execute format('alter table public.rental_checks drop constraint %I', cn);
  end loop;
  alter table public.rental_checks add constraint rental_checks_type_check
    check (type in ('before','after','received'));
end $$;

create or replace function public.add_rental_check(p_request uuid, p_type text, p_photos text[]) returns uuid
language plpgsql security definer set search_path = public as $$
declare r rent_requests%rowtype; cid uuid; x text;
begin
  select * into r from rent_requests where id = p_request and auth.uid() in (renter_id, owner_id);
  if not found then raise exception 'Not allowed.'; end if;
  if p_type not in ('before','after','received') then raise exception 'Not allowed.'; end if;
  if p_type = 'before' and r.status not in ('accepted','on_rent') then raise exception 'Before photos can be added once the request is accepted.'; end if;
  if p_type in ('after','received') and r.status not in ('on_rent','returned') then raise exception 'This can be added once the item is on rent.'; end if;
  if coalesce(array_length(p_photos, 1), 0) not between 1 and 8 then raise exception 'Add 1 to 8 photos or videos.'; end if;
  foreach x in array p_photos loop
    if split_part(x, '/', 1) <> p_request::text then raise exception 'Not allowed.'; end if;
  end loop;
  insert into rental_checks(rent_request_id, type, photos, added_by) values (p_request, p_type, p_photos, auth.uid()) returning id into cid;
  perform notify(case when auth.uid() = r.owner_id then r.renter_id else r.owner_id end, 'rental_photos', 'requests',
    'Condition proof added', dname(auth.uid()) || ' added ' || p_type || ' photos or video.',
    jsonb_build_object('request_id', p_request, 'listing_id', r.listing_id));
  return cid;
end $$;
grant execute on function public.add_rental_check(uuid, text, text[]) to authenticated;

-- ---------- 3. PROOF HATANA --------------------------------------------
create or replace function public.remove_rental_media(p_check uuid, p_path text) returns void
language plpgsql security definer set search_path = public as $$
declare c rental_checks%rowtype;
begin
  select * into c from rental_checks where id = p_check and added_by = auth.uid();
  if not found then raise exception 'You can only remove what you added.'; end if;
  if not (p_path = any(c.photos)) then raise exception 'Not found.'; end if;
  if exists (select 1 from disputes d where d.rent_request_id = c.rent_request_id and d.status = 'open') then
    raise exception 'There is an open problem report on this rental, so proof cannot be removed.';
  end if;
  if array_length(c.photos, 1) = 1 then
    delete from rental_checks where id = c.id;
  else
    update rental_checks set photos = array_remove(photos, p_path) where id = c.id;
  end if;
end $$;
revoke all on function public.remove_rental_media(uuid, text) from public, anon;
grant execute on function public.remove_rental_media(uuid, text) to authenticated;

-- file tabhi delete ho sakti hai jab koi record usse use na kar raha ho (dispute ka media safe rehta hai)
create or replace function public.rc_object_free(p_name text) returns boolean
language sql stable security definer set search_path = public as $$
  select not exists (select 1 from rental_checks rc where p_name = any(rc.photos))
     and not exists (select 1 from disputes d where p_name = any(d.media) or p_name = any(d.reply_media))
$$;
grant execute on function public.rc_object_free(text) to authenticated;

drop policy if exists v8_rc_del on storage.objects;
create policy v8_rc_del on storage.objects for delete to authenticated
  using (bucket_id = 'rental-checks'
         and public.is_request_participant((storage.foldername(name))[1])
         and public.rc_object_free(name));
