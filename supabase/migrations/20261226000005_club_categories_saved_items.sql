begin;

alter table public.clubs add column category text not null default 'Others'
  check (category in ('Technical','Cultural','Literary','Sports','Creative & Media',
    'Entrepreneurship','Social & Community','Academic','Others'));

-- Club heads retain their existing branding permissions.
create function public.guard_club_category() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if (tg_op = 'INSERT' or new.category is distinct from old.category)
     and current_user in ('authenticated','anon')
     and not coalesce(public.is_admin(auth.uid()) or public.is_council_member(auth.uid()),false)
  then raise exception 'Only SC and Admin may assign club categories' using errcode='42501';
  end if;
  return new;
end $$;
create trigger guard_club_category before insert or update on public.clubs
  for each row execute function public.guard_club_category();

-- Each reference has exactly one parent. A URL identifies a specific item
-- within that post even if the author reorders attachments or changes labels.
create table public.saved_items (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  campus_id uuid references public.posts(id) on delete cascade,
  group_id uuid references public.group_posts(id) on delete cascade,
  lost_id uuid references public.lost_found_posts(id) on delete cascade,
  kind text not null check (kind in ('post','document','link')),
  resource_url text not null default '',
  saved_at timestamptz not null default now(),
  check (num_nonnulls(campus_id,group_id,lost_id)=1),
  check ((kind='post' and resource_url='') or
         (kind<>'post' and lost_id is null and length(trim(resource_url))>0))
);
create unique index saved_items_identity on public.saved_items
  (user_id,campus_id,group_id,lost_id,kind,md5(resource_url)) nulls not distinct;
create index saved_items_recent on public.saved_items(user_id,saved_at desc,id);
create index saved_items_campus on public.saved_items(campus_id) where campus_id is not null;
create index saved_items_group on public.saved_items(group_id) where group_id is not null;
create index saved_items_lost on public.saved_items(lost_id) where lost_id is not null;

-- SECURITY INVOKER deliberately applies all original audience policies on
-- every read and insert. Removed attachments cannot be read via bookmarks.
create function public.saved_target_visible(c uuid,g uuid,l uuid,k text,u text)
returns boolean language sql stable security invoker set search_path = public,pg_temp as $$
  select case
    when c is not null then exists (
      select from public.posts p where p.id=c and p.status='approved' and
        (k='post' or (case k when 'document' then p.attachments else p.links end)
          @> jsonb_build_array(jsonb_build_object('url',u))))
    when g is not null then exists (
      select from public.group_posts p where p.id=g and p.is_approved and
        (k='post' or (case k when 'document' then p.attachments else p.links end)
          @> jsonb_build_array(jsonb_build_object('url',u))))
    else k='post' and exists(select from public.lost_found_posts p where p.id=l)
  end
$$;
revoke all on function public.saved_target_visible(uuid,uuid,uuid,text,text) from public,anon;
grant execute on function public.saved_target_visible(uuid,uuid,uuid,text,text) to authenticated;
alter table public.saved_items enable row level security;
revoke all on public.saved_items from public,anon,authenticated;
grant select,delete,insert(campus_id,group_id,lost_id,kind,resource_url) on public.saved_items to authenticated;
create policy saved_read on public.saved_items for select to authenticated using (
  user_id=(select auth.uid()) and public.saved_target_visible(campus_id,group_id,lost_id,kind,resource_url));
create policy saved_create on public.saved_items for insert to authenticated with check (
  user_id=(select auth.uid()) and public.saved_target_visible(campus_id,group_id,lost_id,kind,resource_url));
create policy saved_remove on public.saved_items for delete to authenticated using (
  user_id=(select auth.uid()));
commit;
