-- 20261208000001_allow_role_account_domain.sql
-- Idempotent migration: extend auth.users email domain enforcement to also allow
-- official role-holder accounts ending in @roles.collegebuddy.vnit, while
-- preserving @students.vnit.ac.in (from platform_settings) and @vnit.ac.in.
-- Does not weaken RLS or modify any other tables.

CREATE OR REPLACE FUNCTION public.validate_user_email_domain()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    allowed_domain TEXT;
    user_email_domain TEXT;
BEGIN
    allowed_domain := public.get_allowed_email_domain();
    user_email_domain := lower(split_part(NEW.email, '@', 2));

    -- Allow student subdomain, institutional domain, or role account domain
    IF user_email_domain <> lower(allowed_domain)
        AND user_email_domain <> 'vnit.ac.in'
        AND user_email_domain <> 'roles.collegebuddy.vnit' THEN
        RAISE EXCEPTION 'Access denied: Only official college emails ending in @%, @vnit.ac.in, or @roles.collegebuddy.vnit are allowed to register. Received: %',
            allowed_domain, NEW.email;
    END IF;

    RETURN NEW;
END;
$$;
