-- Preserve the existing review trigger. History is copied before push is installed.
alter table public.notifications add column event_key text,
    add column post_id uuid,
    add constraint notification_event_unique unique(user_id,event_key);
create index notifications_unread on public.notifications(user_id, created_at desc)
    where not is_read;

do $$
begin
  if exists(select from pg_publication where pubname='supabase_realtime' and not puballtables)
     and not exists(select from pg_publication_tables where pubname='supabase_realtime'
                    and schemaname='public' and tablename='notifications') then
    alter publication supabase_realtime add table public.notifications;
  end if;
end $$;

-- Older versions still call notify_lost_found_match and update read_at.
create function public.sync_match_inbox() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  other_id uuid;
begin
  select matched_post_id into other_id from lost_found_posts where id=new.post_id;
  insert into notifications(user_id,title,body,type,post_id,target_route,is_read,created_at,event_key)
  select new.user_id,'Possible match','Check Lost & Found for a possible match.',
    'match',new.post_id,'/lost-found',new.read_at is not null,new.created_at,
    case when other_id is null then 'legacy:'||new.id
         else 'match:'||new.post_id||':'||other_id end
  where exists(select from profiles where id=new.user_id)
  on conflict (user_id,event_key) do update set is_read=notifications.is_read or excluded.is_read;
  return new;
end $$;
create trigger sync_match_inbox after insert on public.lost_found_notifications
for each row execute function public.sync_match_inbox();

insert into public.notifications(user_id,title,body,type,post_id,target_route,is_read,created_at,event_key)
select l.user_id,'Possible match','Check Lost & Found for a possible match.',
       'match',l.post_id,'/lost-found',l.read_at is not null,l.created_at,'legacy:'||l.id
from public.lost_found_notifications l join public.profiles p on p.id=l.user_id
on conflict do nothing;

create function public.notify_event_edit() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into notifications(user_id,title,body,type,post_id,target_route,event_key)
  select r.user_id,'Event updated',new.title||' — changed '||
    concat_ws(', ',case when new.venue is distinct from old.venue then 'venue' end,
      case when new.starts_at is distinct from old.starts_at then 'start time' end,
      case when new.ends_at is distinct from old.ends_at then 'end time' end),
    'event_updated',new.id,'/post/'||new.id,'edit:'||new.id||':'||new.version
  from rsvps r where r.post_id=new.id and r.user_id is distinct from auth.uid()
  on conflict do nothing;
  return new;
end $$;
create trigger notify_event_edit after update on public.posts for each row
when (old.status='approved' and new.status='approved' and new.kind='event'
  and (old.venue is distinct from new.venue or old.starts_at is distinct from new.starts_at
    or old.ends_at is distinct from new.ends_at))
execute function public.notify_event_edit();

create function public.notify_group_publication() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  destination text;
begin
  if not new.is_approved or (tg_op='UPDATE' and old.is_approved) then return new; end if;
  destination := case new.group_type
    when 'class' then '/academics' when 'department' then '/dept-notices'
    when 'tnp' then '/tnp' when 'sports' then '/sports-feed'
    when 'club' then '/clubs/'||new.club_id when 'intramural' then '/sports' end;
  if destination is null then return new; end if;
  insert into notifications(user_id,title,body,type,target_route,event_key)
  select p.id,case new.group_type when 'tnp' then 'TNP notice'
    when 'class' then 'Class announcement' when 'department' then 'Department notice'
    when 'club' then 'Club update' when 'sports' then 'Sports notice'
    else 'Intramural update' end,
    coalesce(nullif(trim(new.title),''),'Open the feed to see the announcement.'),
    'general',destination,'group:'||new.id
  from profiles p where p.is_onboarded and p.id<>new.author_id and
    case new.group_type
      when 'club' then exists(select from club_follows where club_id=new.club_id and user_id=p.id)
      when 'class' then p.class_id=new.class_id
      when 'intramural' then p.year=1
      when 'department' then p.department_id=new.department_id
      when 'tnp' then p.department_id=new.department_id
      when 'sports' then p.department_id=new.department_id
      else false end
  on conflict do nothing;
  return new;
end $$;
create trigger notify_group_publication after insert or update of is_approved on public.group_posts
for each row execute function public.notify_group_publication();
