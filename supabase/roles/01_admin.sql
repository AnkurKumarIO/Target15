-- Template 1: Admin (ACM VNIT System Administrator)
-- Scale: duplicate and change v_login_id (e.g. 'admin-01', 'admin-02') to add more admins.
-- Prerequisite:
--   1. Migration 20261208000001_allow_role_account_domain.sql has been applied.
--   2. Auth user exists in Supabase Authentication -> Users with email '<v_login_id>@roles.collegebuddy.vnit'.

DO $$
DECLARE
    v_login_id   TEXT := 'admin-01';
    v_full_name  TEXT := 'System Admin';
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

    -- Mark password as set so Role login skips CreatePasswordScreen
    UPDATE auth.users
    SET raw_user_meta_data = coalesce(raw_user_meta_data, '{}'::jsonb) || '{"has_password": true}'::jsonb,
        email_confirmed_at = coalesce(email_confirmed_at, now())
    WHERE id = v_user_id;

    -- Ensure profile exists and is onboarded
    INSERT INTO public.profiles (id, email, full_name, department_id, is_onboarded)
    VALUES (v_user_id, v_email, v_full_name, v_dept_id, true)
    ON CONFLICT (id) DO UPDATE SET
        full_name     = EXCLUDED.full_name,
        department_id = coalesce(public.profiles.department_id, EXCLUDED.department_id),
        is_onboarded  = true;

    -- Assign admin role (idempotent)
    INSERT INTO public.user_roles (user_id, role, scope_id)
    SELECT v_user_id, 'admin'::public.app_role, NULL
    WHERE NOT EXISTS (
        SELECT 1 FROM public.user_roles
        WHERE user_id = v_user_id AND role = 'admin'::public.app_role AND scope_id IS NULL
    );
END $$;
