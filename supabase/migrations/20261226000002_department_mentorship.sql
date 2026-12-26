begin;
lock table public.profiles, public.user_roles, public.mentor_mentees in share row exclusive mode;

-- An ADR with general council-editing rights cannot promote themselves to DR.
create policy dr_appointment_guard on public.department_council_members as restrictive
  for insert to authenticated with check (post <> 'dr' or is_council_member(auth.uid()));
create policy dr_replacement_guard on public.department_council_members as restrictive
  for update to authenticated using (post <> 'dr' or is_council_member(auth.uid()))
  with check (post <> 'dr' or is_council_member(auth.uid()));

-- Even the generic admin role editor must go through the department workflow.
drop policy if exists "SC members can manage student_mentor roles" on public.user_roles;
create policy mentor_insert_guard on public.user_roles as restrictive for insert
  to authenticated with check (role <> 'student_mentor');
create policy mentor_update_guard on public.user_roles as restrictive for update
  to authenticated using (role <> 'student_mentor') with check (role <> 'student_mentor');
create policy mentor_delete_guard on public.user_roles as restrictive for delete
  to authenticated using (role <> 'student_mentor');

drop policy if exists "Mentor, mentee, and council can view mentor_mentees" on public.mentor_mentees;
drop policy if exists "Student mentors can add mentees" on public.mentor_mentees;
drop policy if exists "Mentors and council can remove mentees" on public.mentor_mentees;
revoke insert, update, delete, truncate on public.mentor_mentees from public, anon, authenticated;
create policy participants on public.mentor_mentees for select to authenticated
  using (auth.uid() in (mentor_id,mentee_id));

-- A directory viewer cannot expand a mentor name into a roster via role or feed queries.
create policy mentor_role_visibility on public.user_roles as restrictive for select to authenticated
  using (role <> 'student_mentor' or user_id=auth.uid() or exists (
    select from public.mentor_mentees mm where mm.mentee_id=auth.uid() and mm.mentor_id=user_roles.user_id));
create policy mentor_feed_visibility on public.group_posts as restrictive for select to authenticated
  using (group_type <> 'mentor' or author_id=auth.uid() or exists (
    select from public.mentor_mentees mm where mm.mentee_id=auth.uid() and mm.mentor_id=group_posts.author_id));
create policy mentor_feed_author on public.group_posts as restrictive for insert to authenticated
  with check (group_type <> 'mentor' or (author_id=auth.uid() and is_student_mentor(auth.uid())));

-- Delegation expires with either appointment, even when the same person returns.
create table public.mentor_delegations (
  adr uuid primary key references public.department_council_members on delete cascade,
  dr uuid not null references public.department_council_members on delete cascade
);
create table public.mentor_history (
  id uuid primary key, mentor_id uuid not null, mentee_id uuid not null,
  created_at timestamptz not null, ended_at timestamptz default now(),
  pending_department uuid
);
create index pending_mentor_by_student on public.mentor_history(mentee_id) where pending_department is not null;
alter table public.mentor_delegations enable row level security;
alter table public.mentor_history enable row level security;
revoke all on public.mentor_history, public.mentor_delegations from public, anon, authenticated;

create function public.clear_mentor_delegation() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  delete from mentor_delegations where dr=old.id or adr=old.id;
  return new;
end $$;
create trigger clear_mentor_delegation after update of user_id, department_id, post
on public.department_council_members for each row
when ((old.user_id,old.department_id,old.post) is distinct from (new.user_id,new.department_id,new.post))
execute function public.clear_mentor_delegation();

create function public.archive_mentorship() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  insert into mentor_history(id,mentor_id,mentee_id,created_at)
    values(old.id,old.mentor_id,old.mentee_id,old.created_at);
  return old;
end $$;
create trigger archive_mentorship after delete on public.mentor_mentees
for each row execute function public.archive_mentorship();

-- Keep the oldest eligible assignment. Retain displaced links privately for review.
with eligible as (
  select mm.id, row_number() over(partition by mm.mentee_id order by mm.created_at,mm.id) as n
  from mentor_mentees mm join profiles m on m.id=mm.mentor_id
  join profiles s on s.id=mm.mentee_id and s.department_id=m.department_id
  where s.is_onboarded and m.is_onboarded and s.year in (1,2) and m.year=s.year+2
    and is_student_mentor(m.id)
)
delete from mentor_mentees where id not in (select id from eligible where n=1);
alter table mentor_mentees add constraint one_active_mentor unique(mentee_id);
delete from user_roles where role='student_mentor' and id not in (
  select distinct on (r.user_id) r.id from user_roles r join profiles p on p.id=r.user_id
  where r.role='student_mentor' and p.is_onboarded and p.department_id is not null
    and p.year in (3,4) order by r.user_id,r.created_at,r.id
);
create unique index one_mentor_role on user_roles(user_id) where role='student_mentor';

create or replace function public.notify_student_mentor_assignment() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if new.role='student_mentor' then
    insert into notifications(user_id,title,body,type,target_route,event_key)
    values(new.user_id,'Appointed as Student Mentor',
      'Your department appointed you as a Student Mentor. Open your dashboard for your roster and updates.',
      'general','/mentor/dashboard','student_mentor_appointed:'||new.id)
    on conflict (user_id,event_key) do nothing;
  end if;
  return new;
end $$;

create or replace function public.notify_mentee_added() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  insert into notifications(user_id,title,body,type,target_route,event_key)
  select new.mentee_id,'Assigned a Student Mentor',
    coalesce(nullif(trim(full_name),''),'A senior')||' is your Student Mentor. Open My Mentor to view updates.',
    'general','/mentorship','mentee_added:'||new.id from profiles where id=new.mentor_id
  on conflict (user_id,event_key) do nothing;
  return new;
end $$;

-- Year changes may arrive in separate transactions. Suspend mismatched pairs
-- until both students advance. Non-promotions and transfers end the assignment.
create function public.sync_mentor_year() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare link record;
begin
  if new.department_id is distinct from old.department_id or not new.is_onboarded
     or new.year is null or new.year not in (3,4) then
    delete from user_roles where user_id=new.id and role='student_mentor';
  end if;
  if new.department_id=old.department_id and new.is_onboarded
     and old.year in (1,3) and new.year=old.year+1 then
    for link in delete from mentor_mentees mm where new.id in (mm.mentor_id,mm.mentee_id)
      and not exists(select from profiles s,profiles m where s.id=mm.mentee_id
          and m.id=mm.mentor_id and s.year=2 and m.year=4) returning mm.id
    loop
      update mentor_history set pending_department=new.department_id where id=link.id;
    end loop;
    for link in select h.* from mentor_history h join profiles m on m.id=h.mentor_id
      join profiles s on s.id=h.mentee_id where h.pending_department=new.department_id
      and new.id in (h.mentor_id,h.mentee_id) and m.year=4 and s.year=2
      and m.department_id=h.pending_department and s.department_id=h.pending_department
      and is_student_mentor(m.id) for update of h
    loop
      insert into mentor_mentees(mentor_id,mentee_id,created_at)
        values(link.mentor_id,link.mentee_id,link.created_at) on conflict(mentee_id) do nothing;
      update mentor_history set pending_department=null where id=link.id;
    end loop;
  else
    delete from mentor_mentees where new.id in (mentor_id,mentee_id);
    update mentor_history set pending_department=null where new.id in (mentor_id,mentee_id);
  end if;
  return new;
end $$;
create trigger sync_mentor_year after update of year,department_id,is_onboarded on profiles
for each row when ((old.year,old.department_id,old.is_onboarded) is distinct from
(new.year,new.department_id,new.is_onboarded)) execute function public.sync_mentor_year();

create function public.mentor_directory() returns table(department text, name text)
language sql stable security definer set search_path = public, pg_temp as $$
  select d.code::text,p.full_name::text from profiles p join departments d on d.id=p.department_id
  join user_roles r on r.user_id=p.id and r.role='student_mentor'
  where is_admin(auth.uid()) or is_council_member(auth.uid()) order by 1,2
$$;

-- Serialize roster edits per department. Only the DR can change delegation.
create function public.department_mentorship(p_department uuid, p_action text default 'view',
  p_year int default null, p_target uuid default null, p_student uuid default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  leader uuid;
  assistant uuid;
  student uuid;
  chosen uuid;
begin
  if p_action <> 'view' then
    perform pg_advisory_xact_lock(hashtextextended(p_department::text,0));
  end if;
  select id into leader from department_council_members
    where department_id=p_department and user_id=auth.uid() and post='dr';
  if leader is null and not exists (
    select from department_council_members a join mentor_delegations g on g.adr=a.id
    join department_council_members d on d.id=g.dr and d.department_id=a.department_id
    where a.department_id=p_department and a.user_id=auth.uid() and a.post='adr' and d.post='dr'
  ) then
    if p_action='view' then return null; end if;
    raise insufficient_privilege;
  end if;
  if p_action='view' then
    return jsonb_build_object(
      'adrs',case when leader is not null then (
        select jsonb_agg(jsonb_build_object('id',a.id,'name',p.full_name,'delegated',g.adr is not null)
          order by p.full_name) from department_council_members a join profiles p on p.id=a.user_id
          left join mentor_delegations g on g.adr=a.id
          where a.department_id=p_department and a.post='adr') end,
      'people',(select jsonb_agg(jsonb_build_object('id',p.id,'name',p.full_name,'roll',p.roll_no,
        'year',p.year,'appointed',r.id is not null,'mentor',mm.mentor_id,
        'pending',exists(select from mentor_history h where h.pending_department=p_department and h.mentee_id=p.id))
        order by p.full_name,p.roll_no)
        from profiles p left join user_roles r on r.user_id=p.id and r.role='student_mentor'
        left join mentor_mentees mm on mm.mentee_id=p.id
        where p.department_id=p_department and p.is_onboarded and p.year between 1 and 4));
  end if;
  if p_action in ('delegate','revoke') then
    if leader is null then raise insufficient_privilege; end if;
    select id into strict assistant from department_council_members
      where id=p_target and department_id=p_department and post='adr' for update;
    delete from mentor_delegations where adr=assistant;
    if p_action='delegate' then insert into mentor_delegations values(assistant,leader); end if;
    return null;
  end if;
  if p_year is null or p_year not in (1,2) then raise exception 'Invalid cohort'; end if;
  if p_action in ('appoint','remove','assign') then
    perform from profiles where id=p_target and department_id=p_department
      and is_onboarded and year=p_year+2 for update;
    if not found then raise exception 'Ineligible mentor'; end if;
    if p_action='appoint' then
      insert into user_roles(user_id,role) values(p_target,'student_mentor') on conflict do nothing;
      return null;
    end if;
    if not is_student_mentor(p_target) then raise exception 'Mentor no longer appointed'; end if;
    if p_action='assign' then
      perform from profiles where id=p_student and department_id=p_department
        and is_onboarded and year=p_year for update;
      if not found then raise exception 'Ineligible student'; end if;
      if exists(select from mentor_mentees where mentee_id=p_student and mentor_id=p_target) then return null; end if;
      update mentor_history set pending_department=null where mentee_id=p_student;
      delete from mentor_mentees where mentee_id=p_student;
      insert into mentor_mentees(mentor_id,mentee_id) values(p_target,p_student);
      return null;
    end if;
    delete from user_roles where user_id=p_target and role='student_mentor';
    delete from mentor_mentees where mentor_id=p_target;
    update mentor_history set pending_department=null where mentor_id=p_target;
  elsif p_action is distinct from 'distribute' then
    raise exception 'Unknown action';
  end if;

  -- Fill vacancies least-loaded first. Never shuffle existing or pending pairs.
  perform from profiles where department_id=p_department and year=p_year+2
    and is_student_mentor(id) for update;
  for student in select p.id from profiles p where p.department_id=p_department
    and p.is_onboarded and p.year=p_year
    and not exists(select from mentor_mentees where mentee_id=p.id)
    and not exists(select from mentor_history where mentee_id=p.id and pending_department=p_department)
    order by p.roll_no,p.id for update
  loop
    select p.id into chosen from profiles p join user_roles r on r.user_id=p.id and r.role='student_mentor'
      left join mentor_mentees mm on mm.mentor_id=p.id
      where p.department_id=p_department and p.is_onboarded and p.year=p_year+2
      group by p.id order by count(mm.id),p.id limit 1;
    exit when chosen is null;
    insert into mentor_mentees(mentor_id,mentee_id) values(chosen,student);
  end loop;
  return null;
end $$;
revoke all on function public.department_mentorship(uuid,text,int,uuid,uuid),public.mentor_directory()
  from public,anon;
grant execute on function public.department_mentorship(uuid,text,int,uuid,uuid),public.mentor_directory()
  to authenticated;
commit;
