-- supabase/seed.sql
-- Seed script for VNIT Nagpur Campus App (College Buddy)

-- 1. Departments
INSERT INTO public.departments (id, name, code) VALUES
    ('11111111-1111-1111-1111-111111111101', 'Computer Science and Engineering', 'CSE'),
    ('11111111-1111-1111-1111-111111111102', 'Electronics and Communication Engineering', 'ECE'),
    ('11111111-1111-1111-1111-111111111103', 'Electrical and Electronics Engineering', 'EEE'),
    ('11111111-1111-1111-1111-111111111104', 'Mechanical Engineering', 'MECH'),
    ('11111111-1111-1111-1111-111111111105', 'Civil Engineering', 'CIVIL'),
    ('11111111-1111-1111-1111-111111111106', 'Chemical Engineering', 'CHEM'),
    ('11111111-1111-1111-1111-111111111107', 'Metallurgical and Materials Engineering', 'MME'),
    ('11111111-1111-1111-1111-111111111108', 'Mining Engineering', 'MINING'),
    ('11111111-1111-1111-1111-111111111109', 'Architecture and Planning', 'ARCH')
ON CONFLICT (code) DO NOTHING;

-- 2. Classes (Sample classes for CSE & ECE across years 1-4)
INSERT INTO public.classes (id, department_id, year, section) VALUES
    -- CSE Classes
    ('22222222-2222-2222-2222-222222222201', '11111111-1111-1111-1111-111111111101', 1, 'A'),
    ('22222222-2222-2222-2222-222222222202', '11111111-1111-1111-1111-111111111101', 1, 'B'),
    ('22222222-2222-2222-2222-222222222203', '11111111-1111-1111-1111-111111111101', 2, 'A'),
    ('22222222-2222-2222-2222-222222222204', '11111111-1111-1111-1111-111111111101', 2, 'B'),
    ('22222222-2222-2222-2222-222222222205', '11111111-1111-1111-1111-111111111101', 3, 'A'),
    ('22222222-2222-2222-2222-222222222206', '11111111-1111-1111-1111-111111111101', 3, 'B'),
    ('22222222-2222-2222-2222-222222222207', '11111111-1111-1111-1111-111111111101', 4, 'A'),
    ('22222222-2222-2222-2222-222222222208', '11111111-1111-1111-1111-111111111101', 4, 'B'),
    -- ECE Classes
    ('22222222-2222-2222-2222-222222222209', '11111111-1111-1111-1111-111111111102', 3, 'A'),
    ('22222222-2222-2222-2222-222222222210', '11111111-1111-1111-1111-111111111102', 3, 'B')
ON CONFLICT (department_id, year, section) DO NOTHING;

-- 3. Clubs
INSERT INTO public.clubs (id, name, description, logo_url, status) VALUES
    ('33333333-3333-3333-3333-333333333301', 'ACM VNIT', 'Association for Computing Machinery Student Chapter', 'https://vnit.ac.in/acm/logo.png', 'active'),
    ('33333333-3333-3333-3333-333333333302', 'IEEE VNIT', 'Institute of Electrical and Electronics Engineers Student Branch', 'https://vnit.ac.in/ieee/logo.png', 'active'),
    ('33333333-3333-3333-3333-333333333303', 'E-Cell VNIT', 'Entrepreneurship Cell VNIT', 'https://vnit.ac.in/ecell/logo.png', 'active'),
    ('33333333-3333-3333-3333-333333333304', 'Octaves', 'The Official Music Club of VNIT', 'https://vnit.ac.in/octaves/logo.png', 'active'),
    ('33333333-3333-3333-3333-333333333305', 'Halla Bol', 'Dramatics Society of VNIT', 'https://vnit.ac.in/hallabol/logo.png', 'active')
ON CONFLICT (name) DO NOTHING;

-- 4. Test Seed Users in auth.users (Optional for local Supabase emulator)
-- Passwords / OTP will be simulated or registered during dev testing.
-- Below creates corresponding profile and role seed data when test users sign up or exist.

DO $$
DECLARE
    admin_id UUID := 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
    council_id UUID := 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';
    cr_id UUID := 'cccccccc-cccc-cccc-cccc-cccccccccccc';
    sports_sec_id UUID := 'dddddddd-dddd-dddd-dddd-dddddddddddd';
    student_id UUID := 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee';
    club_head_id UUID := 'ffffffff-ffff-ffff-ffff-ffffffffffff';
    cse_dept UUID := '11111111-1111-1111-1111-111111111101';
    cse_3a_class UUID := '22222222-2222-2222-2222-222222222205';
    acm_club UUID := '33333333-3333-3333-3333-333333333301';
BEGIN
    -- Check if auth users exist before inserting profiles (safe for hosted Supabase)
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'auth' AND table_name = 'users') THEN
        -- Insert mock auth users if not existing
        INSERT INTO auth.users (id, email, encrypted_password, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
        VALUES
            (admin_id, 'admin@students.vnit.ac.in', '', now(), '{"provider":"email","providers":["email"]}', '{}', now(), now()),
            (council_id, 'council.member@students.vnit.ac.in', '', now(), '{"provider":"email","providers":["email"]}', '{}', now(), now()),
            (cr_id, 'cr.cse3a@students.vnit.ac.in', '', now(), '{"provider":"email","providers":["email"]}', '{}', now(), now()),
            (sports_sec_id, 'sports.sec@students.vnit.ac.in', '', now(), '{"provider":"email","providers":["email"]}', '{}', now(), now()),
            (student_id, 'student@students.vnit.ac.in', '', now(), '{"provider":"email","providers":["email"]}', '{}', now(), now()),
            (club_head_id, 'acm.head@students.vnit.ac.in', '', now(), '{"provider":"email","providers":["email"]}', '{}', now(), now())
        ON CONFLICT (id) DO NOTHING;
    END IF;

    -- Profiles
    INSERT INTO public.profiles (id, email, full_name, roll_no, department_id, year, class_id, is_onboarded)
    VALUES
        (admin_id, 'admin@students.vnit.ac.in', 'System Admin', 'ADMIN01', cse_dept, 4, cse_3a_class, true),
        (council_id, 'council.member@students.vnit.ac.in', 'Council Member', 'BT21CSE001', cse_dept, 4, cse_3a_class, true),
        (cr_id, 'cr.cse3a@students.vnit.ac.in', 'Class Representative', 'BT22CSE045', cse_dept, 3, cse_3a_class, true),
        (sports_sec_id, 'sports.sec@students.vnit.ac.in', 'Sports Secretary', 'BT21MME012', '11111111-1111-1111-1111-111111111107', 4, NULL, true),
        (student_id, 'student@students.vnit.ac.in', 'Test Student', 'BT22CSE099', cse_dept, 3, cse_3a_class, true),
        (club_head_id, 'acm.head@students.vnit.ac.in', 'ACM Club Head', 'BT22CSE078', cse_dept, 3, cse_3a_class, true)
    ON CONFLICT (id) DO UPDATE SET
        full_name = EXCLUDED.full_name,
        roll_no = EXCLUDED.roll_no,
        is_onboarded = EXCLUDED.is_onboarded;

    -- User Roles
    INSERT INTO public.user_roles (user_id, role, scope_id)
    VALUES
        (admin_id, 'admin', NULL),
        (council_id, 'council_member', NULL),
        (cr_id, 'class_rep', cse_3a_class),
        (sports_sec_id, 'sports_secretary', NULL),
        (student_id, 'student', NULL)
    ON CONFLICT DO NOTHING;

    -- Club Membership: the ACM head (a regular student — signs in with the
    -- Student tab, powers come from this row), a core member, and a member.
    INSERT INTO public.club_members (club_id, user_id, role, can_post, can_manage_members)
    VALUES
        (acm_club, club_head_id, 'head', true, true),
        (acm_club, student_id, 'core_member', true, false)
    ON CONFLICT (club_id, user_id) DO UPDATE SET
        role = EXCLUDED.role,
        can_post = EXCLUDED.can_post,
        can_manage_members = EXCLUDED.can_manage_members;

    -- The club head also follows their own club; the seeded core member follows
    -- so the roster/ follower flow is testable.
    INSERT INTO public.club_follows (club_id, user_id)
    VALUES
        (acm_club, club_head_id),
        (acm_club, student_id)
    ON CONFLICT (club_id, user_id) DO NOTHING;

EXCEPTION
    WHEN foreign_key_violation THEN
        -- auth.users might not allow direct insert if run in a restricted cloud environment
        RAISE NOTICE 'Skipped direct auth.users insert; run profiles insert after users sign in.';
END $$;
