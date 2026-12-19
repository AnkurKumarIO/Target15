-- 20261219000001_grant_four_admins_preserve_roles.sql
-- Grants 'admin' role in public.user_roles to the four designated roll numbers:
--   BT25CSE006, BT25ECE085, BT25CSE023, BT25CSE053
-- Additive & non-destructive: preserves every existing role across user_roles,
-- department_council_members, and club_members (DR, ADR, CR, Club Head, SC, etc.).

BEGIN;

CREATE OR REPLACE FUNCTION public.is_designated_admin_roll(
    p_roll_no TEXT,
    p_email   TEXT
)
RETURNS BOOLEAN
LANGUAGE sql
IMMUTABLE
AS $$
    SELECT upper(trim(COALESCE(p_roll_no, ''))) IN (
        'BT25CSE006',
        'BT25ECE085',
        'BT25CSE023',
        'BT25CSE053'
    )
    OR upper(trim(split_part(COALESCE(p_email, ''), '@', 1))) IN (
        'BT25CSE006',
        'BT25ECE085',
        'BT25CSE023',
        'BT25CSE053'
    );
$$;

-- 1. Immediate backfill for already-registered / onboarded accounts.
INSERT INTO public.user_roles (user_id, role)
SELECT p.id, 'admin'::app_role
FROM public.profiles p
WHERE public.is_designated_admin_roll(p.roll_no, p.email)
  AND NOT EXISTS (
      SELECT 1
      FROM public.user_roles ur
      WHERE ur.user_id = p.id
        AND ur.role = 'admin'::app_role
  );

-- 2. Auto-grant on future signup / onboarding if any of the four accounts
--    registers or sets roll_no after this migration runs.
CREATE OR REPLACE FUNCTION public.grant_designated_admin_on_profile()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    IF public.is_designated_admin_roll(NEW.roll_no, NEW.email)
       AND (
           TG_OP = 'INSERT'
           OR NOT public.is_designated_admin_roll(OLD.roll_no, OLD.email)
       ) THEN
        INSERT INTO public.user_roles (user_id, role)
        SELECT NEW.id, 'admin'::app_role
        WHERE NOT EXISTS (
            SELECT 1
            FROM public.user_roles ur
            WHERE ur.user_id = NEW.id
              AND ur.role = 'admin'::app_role
        );
    END IF;
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.grant_designated_admin_on_profile() FROM PUBLIC;

DROP TRIGGER IF EXISTS trg_grant_designated_admins_on_profile ON public.profiles;
CREATE TRIGGER trg_grant_designated_admins_on_profile
    AFTER INSERT OR UPDATE OF roll_no, email ON public.profiles
    FOR EACH ROW
    EXECUTE FUNCTION public.grant_designated_admin_on_profile();

COMMIT;
