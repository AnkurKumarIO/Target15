-- Realtime delivers the row without profile or membership joins.
alter table public.posts add column author_name text, add column author_role text, add column author_context text;
alter table public.group_posts add column author_name text, add column author_role text, add column author_context text;

-- Only return the caller's choices. Channel-specific roles take priority
-- when an older client sends no selection. Existing insert policies still apply.
create function public.posting_roles(channel text, scope uuid)
returns text[] language sql stable security definer set search_path = public, pg_temp as $$
  with choices(label, priority) as (
    select case m.role when 'head' then 'Club Head' when 'core_member' then 'Core Member'
             else 'Club Member' end, 1
    from club_members m where channel in ('club','campus') and m.club_id=scope
      and m.user_id=auth.uid() and m.can_post
    union all
    select case lower(trim(m.post))
             when 'cr' then 'CR' when 'acr' then 'ACR' when 'dr' then 'DR' when 'adr' then 'ADR'
             when 'tnp_rep' then 'T&P Representative' when 'sports_secretary' then 'Sports Secretary'
             else 'Department · ' || initcap(replace(trim(m.post),'_',' ')) end, 1
    from department_council_members m where m.user_id=auth.uid() and (
      (channel='campus' and scope is null and
        (m.post in ('dr','adr') or (m.post in ('tnp_rep','sports_secretary') and m.can_post))) or
      (channel='class' and m.class_id=scope and lower(trim(m.post)) in ('cr','acr')) or
      (m.department_id=scope and (
        (channel='department' and (lower(trim(m.post)) in ('dr','adr') or m.can_post_dept_notices)) or
        (channel='tnp' and m.post='tnp_rep' and m.can_post) or
        (channel='sports' and m.post='sports_secretary' and m.can_post)
      )))
    union all
    select 'CR', 1 from user_roles where user_id=auth.uid() and role='class_rep'
      and scope_id=scope and channel='class'
    union all
    select 'Council Member', 2 from user_roles where user_id=auth.uid()
      and role='council_member' and channel='campus'
    union all
    select 'Admin', 3 where public.is_admin(auth.uid())
    union all
    select 'Student', 4 where channel='campus' and auth.uid() is not null
  )
  select array(select label from choices group by label order by min(priority), label);
$$;
revoke all on function public.posting_roles(text,uuid) from public;
grant execute on function public.posting_roles(text,uuid) to authenticated;

create function public.post_context(channel text, scope uuid)
returns text language sql stable set search_path = public, pg_temp as $$
  select case
    when channel in ('club','campus') then (select name from clubs where id=scope)
    when channel='class' then (
      select concat_ws(' · ',d.code,'Year '||c.year,'Section '||nullif(trim(c.section),''))
      from classes c join departments d on d.id=c.department_id where c.id=scope)
    when channel='intramural' then 'Intramural'
    else (select name from departments where id=scope)
  end;
$$;
revoke all on function public.post_context(text,uuid) from public;

-- There is no historical membership ledger. Do not infer old titles from today's roster.
update public.posts p set author_name=nullif(trim(u.full_name),''),
  author_context=public.post_context('campus',p.club_id)
from public.profiles u where u.id=p.author_id;
update public.group_posts p set author_name=nullif(trim(u.full_name),''),
  author_context=public.post_context(p.group_type::text,
    case p.group_type when 'club' then p.club_id when 'class' then p.class_id else p.department_id end)
from public.profiles u where u.id=p.author_id;

create function public.stamp_post_author() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  channel text;
  scope uuid;
  choices text[];
begin
  if tg_table_name='lost_found_posts' then
    -- Lost & Found is always personal, even for office holders.
    if tg_op='UPDATE' then
      new.user_id := old.user_id;
      new.user_name := old.user_name;
    else
      select coalesce(nullif(trim(full_name),''),'Student') into new.user_name
        from profiles where id=new.user_id;
      new.user_name := coalesce(new.user_name,'Student');
    end if;
    return new;
  end if;

  if tg_op='UPDATE' then
    new.author_id := old.author_id;
    new.author_name := old.author_name;
    new.author_role := old.author_role;
    new.author_context := old.author_context;
    if tg_table_name='group_posts' then
      if row(new.group_type,new.club_id,new.class_id,new.department_id) is distinct from
         row(old.group_type,old.club_id,old.class_id,old.department_id) then
        raise exception 'A published post cannot change channels';
      end if;
    elsif new.club_id is distinct from old.club_id then
      -- Allow ON DELETE SET NULL when a club is removed.
      if old.author_role in ('Club Head','Core Member','Club Member') then
        if new.club_id is not null or exists(select from clubs where id=old.club_id) then
          raise exception 'A club designation belongs to the original club';
        end if;
      else
        new.author_context := public.post_context('campus',new.club_id);
      end if;
    end if;
    return new;
  end if;

  if new.author_id is distinct from auth.uid() then
    raise exception 'A post must belong to the signed-in author';
  end if;
  if tg_table_name='posts' then
    channel := 'campus';
    scope := new.club_id;
  else
    channel := new.group_type::text;
    scope := case channel when 'class' then new.class_id when 'club' then new.club_id else new.department_id end;
  end if;
  choices := public.posting_roles(channel,scope);
  new.author_role := coalesce(new.author_role,choices[1]);
  if new.author_role is null or not (new.author_role=any(choices)) then
    raise exception 'The selected designation is unavailable for this post';
  end if;
  select nullif(trim(full_name),'') into new.author_name from profiles where id=new.author_id;
  new.author_context := public.post_context(channel,scope);
  return new;
end $$;
revoke all on function public.stamp_post_author() from public;
create trigger stamp_author before insert or update on public.posts
  for each row execute function public.stamp_post_author();
create trigger stamp_author before insert or update on public.group_posts
  for each row execute function public.stamp_post_author();
create trigger stamp_author before insert or update on public.lost_found_posts
  for each row execute function public.stamp_post_author();
