-- 20261019000001_class_dr_and_adoption.sql
-- Class DR (Department Representative) role support, adoption metrics, and dual domain validation.

-- 1. Add class_dr to app_role enum
DO $$ BEGIN
    ALTER TYPE app_role ADD VALUE IF NOT EXISTS 'class_dr';
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

-- 2. Update domain enforcement to accept both @students.vnit.ac.in and @vnit.ac.in
CREATE OR REPLACE FUNCTION public.validate_user_email_domain()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    allowed_domain TEXT;
    user_email_domain TEXT;
BEGIN
    allowed_domain := public.get_allowed_email_domain();
    user_email_domain := lower(split_part(NEW.email, '@', 2));

    -- Allow either student subdomain or institutional domain
    IF user_email_domain <> lower(allowed_domain) AND user_email_domain <> 'vnit.ac.in' THEN
        RAISE EXCEPTION 'Access denied: Only official college emails ending in @% or @vnit.ac.in are allowed to register. Received: %',
            allowed_domain, NEW.email;
    END IF;

    RETURN NEW;
END;
$$;

-- 3. Function to get class adoption summary
CREATE OR REPLACE FUNCTION public.get_class_adoption_summary(p_class_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    total_enrolled INT := 68; -- Standard VNIT section size
    onboarded_count INT;
    cls_name TEXT;
    dept_code TEXT;
    yr INT;
    sec TEXT;
BEGIN
    SELECT count(*) INTO onboarded_count
    FROM public.profiles
    WHERE class_id = p_class_id AND is_onboarded = true;

    SELECT d.code, c.year, c.section
    INTO dept_code, yr, sec
    FROM public.classes c
    JOIN public.departments d ON d.id = c.department_id
    WHERE c.id = p_class_id;

    RETURN jsonb_build_object(
        'class_id', p_class_id,
        'class_name', coalesce(dept_code || ' ' || yr || '-' || sec, 'Section'),
        'department_code', coalesce(dept_code, ''),
        'year', coalesce(yr, 1),
        'section', coalesce(sec, 'A'),
        'onboarded_count', onboarded_count,
        'total_enrolled', total_enrolled,
        'adoption_rate', round((onboarded_count::numeric / total_enrolled::numeric) * 100, 1)
    );
END;
$$;

-- 4. RLS Policy: Class DR and Class Rep can view profiles for their class
CREATE POLICY "Class DRs and Reps can view students in their class"
    ON public.profiles FOR SELECT TO authenticated
    USING (
        auth.uid() = id
        OR public.is_admin(auth.uid())
        OR public.is_council_member(auth.uid())
        OR EXISTS (
            SELECT 1 FROM public.user_roles ur
            WHERE ur.user_id = auth.uid()
              AND ur.role IN ('class_dr', 'class_rep')
              AND (ur.scope_id = profiles.class_id OR ur.scope_id IS NULL)
        )
    );
