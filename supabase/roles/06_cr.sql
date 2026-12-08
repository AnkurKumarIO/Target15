-- Template 6: CR (Class Representative, post = 'cr' with class_id)
-- Scale: duplicate and change v_login_id, v_dept_code, v_year, v_section
--        (e.g. 'cr-01' for CSE 3A, 'cr-02' for CSE 3B, etc.).
-- Note: For 1st-year CRs (v_year = 1), also inserts ('class_rep', class_id) into public.user_roles.
-- Prerequisite:
--   1. Migration 20261208000001_allow_role_account_domain.sql has been applied.
--   2. Departments & classes exist in public.departments / public.classes (see supabase/seed.sql).
--   3. Auth user exists in Supabase Authentication -> Users with email '<v_login_id>@roles.collegebuddy.vnit'.

DO $$
DECLARE
    v_login_id   TEXT := 'cr-01';
    v_full_name  TEXT := 'Class Rep (CSE 3A)';
    v_dept_code  TEXT := 'CSE';
    v_year       INT  := 3;
    v_section    TEXT := 'A';
    v_email      TEXT := lower(trim(v_login_id)) || '@roles.collegebuddy.vnit';
    v_user_id    UUID;
    v_dept_id    UUID;
    v_class_id   UUID;
BEGIN
    SELECT id INTO v_user_id FROM auth.users WHERE lower(email) = v_email LIMIT 1;
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Auth user % not found. Create it in Supabase Dashboard -> Authentication -> Users first.', v_email;
    END IF;

    SELECT id INTO v_dept_id FROM public.departments WHERE code = v_dept_code LIMIT 1;
    IF v_dept_id IS NULL THEN
        RAISE EXCEPTION 'Department % not found in public.departments.', v_dept_code;
    END IF;

    SELECT id INTO v_class_id
    FROM public.classes
    WHERE department_id = v_dept_id AND year = v_year AND section = v_section
    LIMIT 1;
    IF v_class_id IS NULL THEN
        RAISE EXCEPTION 'Class % Year % Sec % not found in public.classes.', v_dept_code, v_year, v_section;
    END IF;

    UPDATE auth.users
    SET raw_user_meta_data = coalesce(raw_user_meta_data, '{}'::jsonb) || '{"has_password": true}'::jsonb,
        email_confirmed_at = coalesce(email_confirmed_at, now())
    WHERE id = v_user_id;

    INSERT INTO public.profiles (id, email, full_name, department_id, year, class_id, is_onboarded)
    VALUES (v_user_id, v_email, v_full_name, v_dept_id, v_year, v_class_id, true)
    ON CONFLICT (id) DO UPDATE SET
        full_name     = EXCLUDED.full_name,
        department_id = coalesce(public.profiles.department_id, EXCLUDED.department_id),
        year          = coalesce(public.profiles.year, EXCLUDED.year),
        class_id      = coalesce(public.profiles.class_id, EXCLUDED.class_id),
        is_onboarded  = true;

    IF v_year = 1 THEN
        INSERT INTO public.user_roles (user_id, role, scope_id)
        SELECT v_user_id, 'class_rep'::public.app_role, v_class_id
        WHERE NOT EXISTS (
            SELECT 1 FROM public.user_roles
            WHERE user_id = v_user_id
              AND role = 'class_rep'::public.app_role
              AND scope_id IS NOT DISTINCT FROM v_class_id
        );
    ELSE
        INSERT INTO public.department_council_members
            (department_id, user_id, post, class_id, can_post, can_manage_members)
        VALUES
            (v_dept_id, v_user_id, 'cr', v_class_id, true, false)
        ON CONFLICT (department_id, user_id, post) DO UPDATE SET
            class_id = EXCLUDED.class_id,
            can_post = true;
    END IF;
END $$;
