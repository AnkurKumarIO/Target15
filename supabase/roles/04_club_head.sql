-- Template 4: Club Head (club_members.role = 'head')
-- Scale: duplicate and change v_login_id & v_club_name (e.g. 'club-01' for 'ACM VNIT', 'club-02' for 'IEEE VNIT').
-- Prerequisite:
--   1. Migration 20261208000001_allow_role_account_domain.sql has been applied.
--   2. Target club exists in public.clubs (see supabase/seed.sql).
--   3. Auth user exists in Supabase Authentication -> Users with email '<v_login_id>@roles.collegebuddy.vnit'.

DO $$
DECLARE
    v_login_id   TEXT := 'club-01';
    v_full_name  TEXT := 'Club Head (ACM VNIT)';
    v_club_name  TEXT := 'ACM VNIT';
    v_email      TEXT := lower(trim(v_login_id)) || '@roles.collegebuddy.vnit';
    v_user_id    UUID;
    v_club_id    UUID;
BEGIN
    SELECT id INTO v_user_id FROM auth.users WHERE lower(email) = v_email LIMIT 1;
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Auth user % not found. Create it in Supabase Dashboard -> Authentication -> Users first.', v_email;
    END IF;

    SELECT id INTO v_club_id FROM public.clubs WHERE name = v_club_name LIMIT 1;
    IF v_club_id IS NULL THEN
        RAISE EXCEPTION 'Club "%" not found in public.clubs.', v_club_name;
    END IF;

    UPDATE auth.users
    SET raw_user_meta_data = coalesce(raw_user_meta_data, '{}'::jsonb) || '{"has_password": true}'::jsonb,
        email_confirmed_at = coalesce(email_confirmed_at, now())
    WHERE id = v_user_id;

    INSERT INTO public.profiles (id, email, full_name, is_onboarded)
    VALUES (v_user_id, v_email, v_full_name, true)
    ON CONFLICT (id) DO UPDATE SET
        full_name    = EXCLUDED.full_name,
        is_onboarded = true;

    INSERT INTO public.club_members
        (club_id, user_id, role, can_post, can_manage_members)
    VALUES
        (v_club_id, v_user_id, 'head', true, true)
    ON CONFLICT (club_id, user_id) DO UPDATE SET
        role               = 'head',
        can_post           = true,
        can_manage_members = true;

    -- Also attach club_member role badge scoped to this club
    INSERT INTO public.user_roles (user_id, role, scope_id)
    SELECT v_user_id, 'club_member'::public.app_role, v_club_id
    WHERE NOT EXISTS (
        SELECT 1 FROM public.user_roles
        WHERE user_id = v_user_id
          AND role = 'club_member'::public.app_role
          AND scope_id IS NOT DISTINCT FROM v_club_id
    );
END $$;
