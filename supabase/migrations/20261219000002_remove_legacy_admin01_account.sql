-- 20261219000002_remove_legacy_admin01_account.sql
-- Removes the legacy standalone 'admin-01@roles.collegebuddy.vnit' system account
-- and its admin role assignment now that admins sign in with their official
-- student Google accounts.

BEGIN;

DELETE FROM public.user_roles
WHERE user_id IN (
    SELECT id
    FROM auth.users
    WHERE lower(email) = 'admin-01@roles.collegebuddy.vnit'
);

DELETE FROM public.profiles
WHERE lower(email) = 'admin-01@roles.collegebuddy.vnit';

DELETE FROM auth.users
WHERE lower(email) = 'admin-01@roles.collegebuddy.vnit';

COMMIT;
