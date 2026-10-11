-- 20261011000002_auth_trigger_and_domain_enforcement.sql
-- Enforce allowed college email domain on signup and auto-create profile

-- Table to store configurable platform settings like allowed email domain
CREATE TABLE IF NOT EXISTS public.platform_settings (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL,
    description TEXT,
    updated_at TIMESTAMPTZ DEFAULT now()
);

-- Default allowed domain is students.vnit.ac.in
INSERT INTO public.platform_settings (key, value, description)
VALUES ('allowed_email_domain', 'students.vnit.ac.in', 'Allowed student email domain for user registrations')
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;

-- Helper function to fetch the allowed domain
CREATE OR REPLACE FUNCTION public.get_allowed_email_domain()
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
AS $$
    SELECT coalesce(
        (SELECT value FROM public.platform_settings WHERE key = 'allowed_email_domain' LIMIT 1),
        'students.vnit.ac.in'
    );
$$;

-- Trigger Function: Validate email domain BEFORE INSERT on auth.users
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
    
    -- Extract domain from email (case-insensitive)
    user_email_domain := lower(split_part(NEW.email, '@', 2));

    IF user_email_domain <> lower(allowed_domain) THEN
        RAISE EXCEPTION 'Access denied: Only official college emails ending in @% are allowed to register. Received: %',
            allowed_domain, NEW.email;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_user_email_domain ON auth.users;
CREATE TRIGGER trg_validate_user_email_domain
    BEFORE INSERT ON auth.users
    FOR EACH ROW
    EXECUTE FUNCTION public.validate_user_email_domain();

-- Trigger Function: Auto-create Profile and assign default 'student' role AFTER INSERT on auth.users
CREATE OR REPLACE FUNCTION public.handle_new_user_signup()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    -- 1. Create Profile row
    INSERT INTO public.profiles (id, email, is_onboarded)
    VALUES (
        NEW.id,
        NEW.email,
        false
    )
    ON CONFLICT (id) DO NOTHING;

    -- 2. Grant default 'student' role
    INSERT INTO public.user_roles (user_id, role)
    VALUES (
        NEW.id,
        'student'::app_role
    )
    ON CONFLICT DO NOTHING;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_handle_new_user_signup ON auth.users;
CREATE TRIGGER trg_handle_new_user_signup
    AFTER INSERT ON auth.users
    FOR EACH ROW
    EXECUTE FUNCTION public.handle_new_user_signup();
