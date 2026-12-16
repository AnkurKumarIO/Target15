-- 20261217000002_student_mentors.sql
-- Student Mentor role, SC mentor assignment, manual mentee roster,
-- mentor posts on group_posts, author stamping, and notifications.

-- ─────────────────────────────────────────────────────────────────────────────
-- 1. Role helper & user_roles RLS for Student Mentors
-- ─────────────────────────────────────────────────────────────────────────────

CREATE OR REPLACE FUNCTION public.is_student_mentor(user_uuid UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.user_roles
        WHERE user_id = user_uuid
          AND role::text = 'student_mentor'
    );
$$;

REVOKE ALL ON FUNCTION public.is_student_mentor(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.is_student_mentor(UUID) TO authenticated;

DROP POLICY IF EXISTS "Authenticated users can read Student Mentors" ON public.user_roles;
CREATE POLICY "Authenticated users can read Student Mentors"
    ON public.user_roles FOR SELECT
    TO authenticated
    USING (role::text = 'student_mentor');

DROP POLICY IF EXISTS "SC members can manage student_mentor roles" ON public.user_roles;
CREATE POLICY "SC members can manage student_mentor roles"
    ON public.user_roles FOR ALL
    TO authenticated
    USING (
        public.is_council_member(auth.uid())
        AND role::text = 'student_mentor'
    )
    WITH CHECK (
        public.is_council_member(auth.uid())
        AND role::text = 'student_mentor'
    );

-- ─────────────────────────────────────────────────────────────────────────────
-- 2. Mentor-Mentee table (mentors manually select their mentees)
-- ─────────────────────────────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS public.mentor_mentees (
    id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    mentor_id  UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    mentee_id  UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT mentor_mentees_unique UNIQUE (mentor_id, mentee_id),
    CONSTRAINT mentor_mentees_not_self CHECK (mentor_id <> mentee_id)
);

CREATE INDEX IF NOT EXISTS idx_mentor_mentees_mentor ON public.mentor_mentees(mentor_id);
CREATE INDEX IF NOT EXISTS idx_mentor_mentees_mentee ON public.mentor_mentees(mentee_id);

ALTER TABLE public.mentor_mentees ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime' AND NOT puballtables)
       AND NOT EXISTS (
           SELECT 1 FROM pg_publication_tables
           WHERE pubname = 'supabase_realtime'
             AND schemaname = 'public'
             AND tablename = 'mentor_mentees'
       ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.mentor_mentees;
    END IF;
END $$;

DROP POLICY IF EXISTS "Mentor, mentee, and council can view mentor_mentees" ON public.mentor_mentees;
CREATE POLICY "Mentor, mentee, and council can view mentor_mentees"
    ON public.mentor_mentees FOR SELECT
    TO authenticated
    USING (
        mentor_id = auth.uid()
        OR mentee_id = auth.uid()
        OR public.is_council_member(auth.uid())
    );

DROP POLICY IF EXISTS "Student mentors can add mentees" ON public.mentor_mentees;
CREATE POLICY "Student mentors can add mentees"
    ON public.mentor_mentees FOR INSERT
    TO authenticated
    WITH CHECK (
        mentor_id = auth.uid()
        AND mentee_id <> auth.uid()
        AND (
            public.is_student_mentor(auth.uid())
            OR public.is_admin(auth.uid())
        )
    );

DROP POLICY IF EXISTS "Mentors and council can remove mentees" ON public.mentor_mentees;
CREATE POLICY "Mentors and council can remove mentees"
    ON public.mentor_mentees FOR DELETE
    TO authenticated
    USING (
        (mentor_id = auth.uid() AND public.is_student_mentor(auth.uid()))
        OR public.is_council_member(auth.uid())
    );

-- ─────────────────────────────────────────────────────────────────────────────
-- 3. Group posts RLS & helpers for mentor posts
-- ─────────────────────────────────────────────────────────────────────────────

CREATE INDEX IF NOT EXISTS idx_group_posts_mentor_author
    ON public.group_posts(author_id, created_at DESC)
    WHERE group_type::text = 'mentor';

DROP POLICY IF EXISTS "Mentor posts visible to mentor and mentees" ON public.group_posts;
CREATE POLICY "Mentor posts visible to mentor and mentees"
    ON public.group_posts FOR SELECT
    TO authenticated
    USING (
        group_type::text = 'mentor'
        AND (
            author_id = auth.uid()
            OR public.is_admin(auth.uid())
            OR EXISTS (
                SELECT 1 FROM public.mentor_mentees mm
                WHERE mm.mentor_id = group_posts.author_id
                  AND mm.mentee_id = auth.uid()
            )
        )
    );

DROP POLICY IF EXISTS "Student mentors can post mentor updates" ON public.group_posts;
CREATE POLICY "Student mentors can post mentor updates"
    ON public.group_posts FOR INSERT
    TO authenticated
    WITH CHECK (
        group_type::text = 'mentor'
        AND author_id = auth.uid()
        AND (
            public.is_admin(auth.uid())
            OR public.is_student_mentor(auth.uid())
        )
    );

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
      and (channel='mentor' or (channel='campus' and scope is null))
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
    when channel='mentor' then 'Mentorship'
    else (select name from departments where id=scope)
  end;
$$;

REVOKE ALL ON FUNCTION public.post_context(text, uuid) FROM PUBLIC;

-- ─────────────────────────────────────────────────────────────────────────────
-- 5. Notifications for mentor posts, mentor appointments, and mentee additions
-- ─────────────────────────────────────────────────────────────────────────────

CREATE OR REPLACE FUNCTION public.notify_group_publication()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
declare
  destination text;
begin
  if not new.is_approved or (tg_op='UPDATE' and old.is_approved) then return new; end if;
  destination := case new.group_type::text
    when 'class' then '/academics'
    when 'department' then '/dept-notices'
    when 'tnp' then '/tnp'
    when 'sports' then '/sports-feed'
    when 'club' then '/clubs/'||new.club_id
    when 'intramural' then '/sports'
    when 'mentor' then '/mentorship'
  end;
  if destination is null then return new; end if;
  insert into notifications(user_id,title,body,type,target_route,event_key)
  select p.id,case new.group_type::text
    when 'tnp' then 'TNP notice'
    when 'class' then 'Class announcement'
    when 'department' then 'Department notice'
    when 'club' then 'Club update'
    when 'sports' then 'Sports notice'
    when 'mentor' then 'Mentor update'
    else 'Intramural update' end,
    coalesce(nullif(trim(new.title),''),'Open the feed to see the announcement.'),
    'general',destination,'group:'||new.id
  from profiles p where p.is_onboarded and p.id<>new.author_id and
    case new.group_type::text
      when 'club' then exists(select from club_follows where club_id=new.club_id and user_id=p.id)
      when 'class' then p.class_id=new.class_id
      when 'intramural' then p.year=1
      when 'department' then p.department_id=new.department_id
      when 'tnp' then p.department_id=new.department_id
      when 'sports' then p.department_id=new.department_id
      when 'mentor' then exists(
        select from mentor_mentees mm
        where mm.mentor_id=new.author_id and mm.mentee_id=p.id
      )
      else false end
  on conflict do nothing;
  return new;
end $$;

CREATE OR REPLACE FUNCTION public.notify_student_mentor_assignment()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF NEW.role::text = 'student_mentor'
       AND EXISTS (SELECT 1 FROM public.profiles WHERE id = NEW.user_id) THEN
        INSERT INTO public.notifications (
            user_id,
            title,
            body,
            type,
            target_route,
            event_key
        )
        VALUES (
            NEW.user_id,
            'Appointed as Student Mentor',
            'Student Council has appointed you as a Student Mentor. Open your Mentor Dashboard to select your mentees and post updates.',
            'general',
            '/mentor/dashboard',
            'student_mentor_appointed:' || NEW.id
        )
        ON CONFLICT (user_id, event_key) DO NOTHING;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS tr_student_mentor_appointed ON public.user_roles;
CREATE TRIGGER tr_student_mentor_appointed
    AFTER INSERT ON public.user_roles
    FOR EACH ROW
    EXECUTE FUNCTION public.notify_student_mentor_assignment();

CREATE OR REPLACE FUNCTION public.notify_mentee_added()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    mentor_name TEXT;
BEGIN
    SELECT COALESCE(NULLIF(TRIM(full_name), ''), 'Your Student Mentor')
      INTO mentor_name
      FROM public.profiles
     WHERE id = NEW.mentor_id;

    IF EXISTS (SELECT 1 FROM public.profiles WHERE id = NEW.mentee_id) THEN
        INSERT INTO public.notifications (
            user_id,
            title,
            body,
            type,
            target_route,
            event_key
        )
        VALUES (
            NEW.mentee_id,
            'Assigned a Student Mentor',
            mentor_name || ' added you as their mentee. Open My Mentor to view updates.',
            'general',
            '/mentorship',
            'mentee_added:' || NEW.id
        )
        ON CONFLICT (user_id, event_key) DO NOTHING;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS tr_mentee_added ON public.mentor_mentees;
CREATE TRIGGER tr_mentee_added
    AFTER INSERT ON public.mentor_mentees
    FOR EACH ROW
    EXECUTE FUNCTION public.notify_mentee_added();
