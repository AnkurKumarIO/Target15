-- Fresh installations start with zero admins. An existing installation
-- must already have verified and protected the four accounts before replay.
BEGIN;
SET LOCAL lock_timeout = '5s';
LOCK TABLE public.profiles, public.user_roles IN SHARE ROW EXCLUSIVE MODE;
DO $check$
BEGIN
  IF EXISTS (SELECT FROM public.user_roles WHERE role = 'admin')
     AND NOT EXISTS (
       SELECT FROM pg_trigger
       WHERE tgrelid = 'public.user_roles'::regclass
         AND tgname = 'protect_admin_membership' AND tgenabled = 'O'
     ) THEN
    RAISE EXCEPTION 'Verify and protect the existing admins before migrating. See supabase/roles/README.md.';
  END IF;
END;
$check$;
DROP TRIGGER IF EXISTS trg_grant_designated_admins_on_profile ON public.profiles;
DROP FUNCTION IF EXISTS public.grant_designated_admin_on_profile();
DROP FUNCTION IF EXISTS public.is_designated_admin_roll(text, text);
DROP TRIGGER IF EXISTS protect_admin_membership ON public.user_roles;
CREATE OR REPLACE FUNCTION public.protect_admin_membership()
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
