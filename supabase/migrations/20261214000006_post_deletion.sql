-- Existing author, council and class representative policies remain in effect.
-- Administrators need SELECT too, including for pending and rejected submissions.
drop policy if exists "Admin campus moderation read" on public.posts;
create policy "Admin campus moderation read" on public.posts for select to authenticated
  using (public.is_admin(auth.uid()));
drop policy if exists "Admin campus moderation delete" on public.posts;
create policy "Admin campus moderation delete" on public.posts for delete to authenticated
  using (public.is_admin(auth.uid()));
drop policy if exists "Admin lost and found delete" on public.lost_found_posts;
create policy "Admin lost and found delete" on public.lost_found_posts for delete to authenticated
  using (public.is_admin(auth.uid()));

-- Remove stale inbox links. Push jobs cascade from notifications.
create index if not exists notifications_post_id_idx on public.notifications(post_id)
  where post_id is not null;
create index if not exists notifications_event_key_idx on public.notifications(event_key)
  where event_key is not null;
create index if not exists notifications_target_route_idx on public.notifications(target_route)
  where target_route is not null;

create or replace function public.cleanup_deleted_post_notifications()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_table_name = 'group_posts' then
    delete from public.notifications where event_key='group:'||old.id;
  elsif tg_table_name = 'posts' then
    delete from public.notifications
      where target_route='/post/'||old.id
         or (post_id=old.id and type in ('post_approved','post_rejected','event_updated'));
  elsif tg_table_name = 'lost_found_posts' then
    delete from public.notifications where type='match' and
      (post_id=old.id or event_key like 'match:%:'||old.id);
  end if;
  return old;
end $$;
revoke all on function public.cleanup_deleted_post_notifications() from public, anon, authenticated;

drop trigger if exists cleanup_inbox on public.group_posts;
create trigger cleanup_inbox after delete on public.group_posts
  for each row execute function public.cleanup_deleted_post_notifications();
drop trigger if exists cleanup_inbox on public.posts;
create trigger cleanup_inbox after delete on public.posts
  for each row execute function public.cleanup_deleted_post_notifications();
drop trigger if exists cleanup_inbox on public.lost_found_posts;
create trigger cleanup_inbox after delete on public.lost_found_posts
  for each row execute function public.cleanup_deleted_post_notifications();

-- Each broadcast has a single event key and one row per recipient.
-- Expose messages only, never the list of recipients or their read state.
create or replace function public.admin_announcement_history(p_offset int default 0)
returns table(id text, title text, body text, created_at timestamptz)
language plpgsql stable security definer set search_path = '' as $$
begin
  if public.is_admin(auth.uid()) is not true then
    raise exception 'Admin access required' using errcode='42501';
  end if;
  return query
    select n.event_key, min(n.title), min(n.body), min(n.created_at)
    from public.notifications n
    where n.type='admin_announcement' and n.event_key like 'admin:%'
    group by n.event_key order by min(n.created_at) desc,n.event_key desc
    limit 26 offset greatest(p_offset,0);
end $$;

create or replace function public.recall_admin_announcement(p_event_key text)
returns integer language plpgsql security definer set search_path = '' as $$
declare removed integer;
begin
  if public.is_admin(auth.uid()) is not true then
    raise exception 'Admin access required' using errcode='42501';
  end if;
  delete from public.notifications
    where type='admin_announcement' and event_key like 'admin:%' and event_key=p_event_key;
  get diagnostics removed = row_count;
  return removed;
end $$;
revoke all on function public.admin_announcement_history(int), public.recall_admin_announcement(text)
  from public, anon;
grant execute on function public.admin_announcement_history(int), public.recall_admin_announcement(text)
  to authenticated;
