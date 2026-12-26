-- One-time, manual operation. Review the four Auth users before applying.
-- This freezes existing admin UUIDs. It never grants or removes a role.
-- Use only after the four developers have signed in through college Google.
-- To replace or delete a protected account, plan a separate reviewed migration.
BEGIN;
SET LOCAL lock_timeout = '5s';
LOCK TABLE public.profiles, public.user_roles IN SHARE ROW EXCLUSIVE MODE;

DO $verify$
DECLARE
  approved_count integer;
  distinct_emails integer;
BEGIN
  SELECT count(DISTINCT u.id), count(DISTINCT lower(u.email))
    INTO approved_count, distinct_emails
  FROM public.user_roles r
  JOIN auth.users u ON u.id = r.user_id
  WHERE r.role = 'admin'
    AND u.email_confirmed_at IS NOT NULL
    AND u.deleted_at IS NULL
    AND lower(u.email) ~ '^[^@]+@students[.]vnit[.]ac[.]in$'
    -- One-time cross-check against the existing four-person roster.
    -- Never read a student-editable profile field.
    AND public.is_designated_admin_roll(NULL, u.email)
    AND EXISTS (
      SELECT 1 FROM auth.identities i
      WHERE i.user_id = u.id AND i.provider = 'google'
        AND lower(i.identity_data->>'email') = lower(u.email)
        AND i.identity_data->>'email_verified' = 'true'
    );
  IF approved_count <> 4 OR distinct_emails <> 4 OR
     (SELECT count(*) FROM public.user_roles WHERE role = 'admin') <> 4 THEN
    RAISE EXCEPTION 'Expected exactly four existing admins with matching verified college Google accounts. Check Auth and roles before retrying.';
  END IF;
END;
$verify$;

DROP TRIGGER IF EXISTS trg_grant_designated_admins_on_profile ON public.profiles;
DROP FUNCTION public.grant_designated_admin_on_profile();
DROP FUNCTION public.is_designated_admin_roll(text, text);

-- The existing four user_roles.user_id values are the complete admin list.
-- Preserve edits to unrelated metadata and all ordinary role operations.
CREATE FUNCTION public.protect_admin_membership()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path = ''
AS $guard$
BEGIN
  IF TG_OP = 'INSERT' THEN
    IF NEW.role <> 'admin' THEN RETURN NEW; END IF;
  ELSIF TG_OP = 'DELETE' THEN
    IF OLD.role <> 'admin' THEN RETURN OLD; END IF;
  ELSIF (OLD.role <> 'admin' AND NEW.role <> 'admin')
     OR (NEW.role = OLD.role AND NEW.user_id = OLD.user_id) THEN
    RETURN NEW;
  END IF;
  RAISE EXCEPTION 'Administrator membership is fixed' USING ERRCODE = '42501';
END;
$guard$;
REVOKE ALL ON FUNCTION public.protect_admin_membership() FROM PUBLIC, anon, authenticated;
CREATE TRIGGER protect_admin_membership
  BEFORE INSERT OR UPDATE OR DELETE ON public.user_roles
  FOR EACH ROW EXECUTE FUNCTION public.protect_admin_membership();
COMMIT;
