-- Template 5: DR (Department Representative, post = 'dr')
-- Scale: duplicate and change v_login_id & v_dept_code (e.g. 'dr-01' for CSE, 'dr-02' for ECE).
-- Prerequisite:
--   1. Migration 20261208000001_allow_role_account_domain.sql has been applied.
--   2. Departments exist in public.departments (see supabase/seed.sql).
--   3. Auth user exists in Supabase Authentication -> Users with email '<v_login_id>@roles.collegebuddy.vnit'.

DO $$
DECLARE
    v_login_id   TEXT := 'dr-01';
    v_full_name  TEXT := 'Department Rep (CSE)';
    v_dept_code  TEXT := 'CSE';
    v_email      TEXT := lower(trim(v_login_id)) || '@roles.collegebuddy.vnit';
    v_user_id    UUID;
    v_dept_id    UUID;
BEGIN
    SELECT id INTO v_user_id FROM auth.users WHERE lower(email) = v_email LIMIT 1;
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Auth user % not found. Create it in Supabase Dashboard -> Authentication -> Users first.', v_email;
    END IF;

    SELECT id INTO v_dept_id FROM public.departments WHERE code = v_dept_code LIMIT 1;
    IF v_dept_id IS NULL THEN
        RAISE EXCEPTION 'Department % not found in public.departments.', v_dept_code;
    END IF;

    UPDATE auth.users
    SET raw_user_meta_data = coalesce(raw_user_meta_data, '{}'::jsonb) || '{"has_password": true}'::jsonb,
        email_confirmed_at = coalesce(email_confirmed_at, now())
    WHERE id = v_user_id;

    INSERT INTO public.profiles (id, email, full_name, department_id, is_onboarded)
    VALUES (v_user_id, v_email, v_full_name, v_dept_id, true)
    ON CONFLICT (id) DO UPDATE SET
        full_name     = EXCLUDED.full_name,
        department_id = coalesce(public.profiles.department_id, EXCLUDED.department_id),
        is_onboarded  = true;

    INSERT INTO public.department_council_members
        (department_id, user_id, post, class_id, can_post, can_manage_members)
    VALUES
        (v_dept_id, v_user_id, 'dr', NULL, true, true)
    ON CONFLICT (department_id, user_id, post) DO UPDATE SET
        can_post           = true,
        can_manage_members = true;
END $$;
