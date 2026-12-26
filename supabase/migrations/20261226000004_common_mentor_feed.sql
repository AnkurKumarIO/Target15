begin;
-- A distinct group type keeps older private-feed clients from mixing the two
-- audiences. Use text comparisons until the new enum value is committed.
alter type public.group_type add value if not exists 'mentor_year';
alter table public.group_posts add column mentor_year smallint,
  add constraint mentor_year_scope check (
    case when group_type::text='mentor_year' then
      mentor_year is not null and mentor_year in (1,2) and is_approved
      and class_id is null and club_id is null and department_id is null
    else mentor_year is null end
  );
create index group_posts_by_mentor_year on public.group_posts(mentor_year,created_at desc)
  where mentor_year is not null;

-- Return only the caller's eligible audience. No mentee assignment is required.
create function public.common_mentor_year(publishing boolean)
returns integer language sql stable security definer set search_path=public,pg_temp as $$
  select case
    when not publishing and p.year in (1,2) then p.year
    when p.year in (3,4) and public.is_student_mentor(p.id) then p.year-2
  end from public.profiles p where p.id=auth.uid() and p.is_onboarded
$$;
revoke all on function public.common_mentor_year(boolean) from public,anon;
grant execute on function public.common_mentor_year(boolean) to authenticated;

-- Restrictive policies also apply to generic admin and group-post grants.
create policy mentor_year_reader on public.group_posts for select to authenticated
  using (group_type::text='mentor_year');
create policy mentor_year_read_scope on public.group_posts as restrictive for select to authenticated
  using (group_type::text<>'mentor_year' or mentor_year=(select public.common_mentor_year(false)));
create policy mentor_year_publisher on public.group_posts for insert to authenticated
  with check (group_type::text='mentor_year');
create policy mentor_year_write_scope on public.group_posts as restrictive for insert to authenticated
  with check (group_type::text<>'mentor_year' or (
    author_id=auth.uid() and author_role='Student Mentor'
    and mentor_year=(select public.common_mentor_year(true))));
create policy mentor_year_delete_scope on public.group_posts as restrictive for delete to authenticated
  using (group_type::text<>'mentor_year' or (
    author_id=auth.uid() and mentor_year=(select public.common_mentor_year(true))));
create policy mentor_year_immutable on public.group_posts as restrictive for update to authenticated
  using (group_type::text<>'mentor_year') with check (group_type::text<>'mentor_year');

-- Keep the existing author-stamping and permission helpers in sync with RLS.
CREATE OR REPLACE FUNCTION public.can_post_to_group(
    p_group_type group_type,
    p_scope_id UUID DEFAULT NULL
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT CASE p_group_type::text
        WHEN 'club' THEN
            public.is_admin(auth.uid()) OR EXISTS (
                SELECT 1 FROM public.club_members
                WHERE club_id = p_scope_id
                  AND user_id = auth.uid()
                  AND can_post = true
            )
        WHEN 'class' THEN
            public.is_admin(auth.uid())
            OR public.is_class_cr(auth.uid(), p_scope_id)
        WHEN 'department' THEN
            public.is_admin(auth.uid())
            OR public.can_post_to_dept(auth.uid(), p_scope_id)
        WHEN 'tnp' THEN
            p_scope_id IS NOT NULL
            AND (
                public.is_admin(auth.uid())
                OR EXISTS (
                    SELECT 1 FROM public.department_council_members
                    WHERE user_id = auth.uid()
                      AND department_id = p_scope_id
                      AND post = 'tnp_rep'
                      AND can_post = true
                )
            )
        WHEN 'sports' THEN
            p_scope_id IS NOT NULL
            AND (
                public.is_admin(auth.uid())
                OR EXISTS (
                    SELECT 1 FROM public.department_council_members
                    WHERE user_id = auth.uid()
                      AND department_id = p_scope_id
                      AND post = 'sports_secretary'
                      AND can_post = true
                )
            )
        WHEN 'intramural' THEN
            public.is_admin(auth.uid())
        WHEN 'mentor_year' THEN public.common_mentor_year(true) IS NOT NULL
        WHEN 'mentor' THEN
            public.is_admin(auth.uid())
            OR public.is_student_mentor(auth.uid())
        ELSE false
    END;
$$;

GRANT EXECUTE ON FUNCTION public.can_post_to_group(group_type, UUID)
    TO authenticated;

-- ─────────────────────────────────────────────────────────────────────────────
-- 4. Author stamping (posting_roles & post_context)
-- ─────────────────────────────────────────────────────────────────────────────

CREATE OR REPLACE FUNCTION public.posting_roles(channel text, scope uuid)
RETURNS text[]
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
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
    select 'Student Mentor', 1 from user_roles where user_id=auth.uid()
      and role::text='student_mentor'
      and ((channel='mentor_year' and public.common_mentor_year(true) is not null)
           or channel='mentor' or (channel='campus' and scope is null))
    union all
    select 'Council Member', 2 from user_roles where user_id=auth.uid()
      and role='council_member' and channel='campus'
    union all
    select 'Admin', 3 where channel<>'mentor_year' and public.is_admin(auth.uid())
    union all
    select 'Student', 4 where channel='campus' and auth.uid() is not null
  )
  select array(select label from choices group by label order by min(priority), label);
$$;

REVOKE ALL ON FUNCTION public.posting_roles(text, uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.posting_roles(text, uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.post_context(channel text, scope uuid)
RETURNS text
LANGUAGE sql
STABLE
SET search_path = public, pg_temp
AS $$
  select case
    when channel in ('club','campus') then (select name from clubs where id=scope)
    when channel='class' then (
      select concat_ws(' · ',d.code,'Year '||c.year,'Section '||nullif(trim(c.section),''))
      from classes c join departments d on d.id=c.department_id where c.id=scope)
    when channel='intramural' then 'Intramural'
    when channel='mentor_year' then 'Common Feed · Year '||public.common_mentor_year(true)
    when channel='mentor' then 'Mentorship'
    else (select name from departments where id=scope)
  end;
$$;

REVOKE ALL ON FUNCTION public.post_context(text, uuid) FROM PUBLIC;


-- The private publication trigger ignores unknown channels. Send one inbox
-- item per eligible recipient, including peer mentors, excluding the author.
create function public.notify_common_mentor_post() returns trigger
language plpgsql security definer set search_path=public,pg_temp as $$
begin
  insert into notifications(user_id,title,body,type,target_route,event_key)
    select p.id, 'Year '||new.mentor_year||' · Common mentor feed',
      coalesce(nullif(trim(new.title),''),'Open the common feed to read the update.'),
      'general','/mentorship/common','group:'||new.id
    from profiles p where p.is_onboarded and p.id<>new.author_id and
      (p.year=new.mentor_year or (p.year=new.mentor_year+2 and exists (
        select from user_roles r where r.user_id=p.id and r.role='student_mentor')))
    on conflict(user_id,event_key) do nothing;
  return new;
end $$;
revoke all on function public.notify_common_mentor_post() from public,anon,authenticated;
create trigger notify_common_mentor_post after insert on public.group_posts
  for each row when (new.group_type::text='mentor_year')
  execute function public.notify_common_mentor_post();

-- Respect the same phone notification preference as private mentorship.
create or replace function notification_private.queue_review() returns trigger
language plpgsql security definer set search_path='' as $$
declare category text;
begin
  category := case
    when new.type::text in ('admin_announcement','post_approved','post_rejected') then null
    when new.target_route in ('/academics','/dept-notices') then 'academic'
    when new.target_route='/tnp' then 'placement'
    when new.target_route in ('/sports','/sports-feed') then 'sports'
    when new.target_route='/clubs' or new.target_route like '/clubs/%' then 'clubs'
    when new.target_route in ('/mentorship','/mentorship/common','/mentor/dashboard') then 'mentor'
    when new.target_route='/lost-found' then 'lost'
    else 'campus' end;
  if category is not null and exists(select from public.phone_preferences p
    where p.user_id=new.user_id and category=any(p.muted)) then return new; end if;
  insert into notification_private.jobs(device_id, notification_id)
    select id,new.id from notification_private.devices
    where user_id=new.user_id and refreshed_at>now()-interval '30 days'
      and (inbox_alerts or new.type in ('post_approved','post_rejected'));
  return new;
end $$;
commit;
