-- 20261212000003_dept_council_dept_notice_permission.sql
-- Adds a dedicated `can_post_dept_notices` flag on public.department_council_members
-- so the DR can control, per member/post (and per year for CR/ACR), who can publish
-- notices under the department notices feed (`group_type = 'department'`), without
-- interfering with `can_post` used by TNP (`group_type = 'tnp'`) or Sports
-- (`group_type = 'sports'`) feeds.
--
-- Idempotent: safe to re-run in the Supabase SQL Editor.

ALTER TABLE public.department_council_members
    ADD COLUMN IF NOT EXISTS can_post_dept_notices BOOLEAN NOT NULL DEFAULT false;

-- Backfill existing DR and ADR leads so they always retain Department Notices rights.
UPDATE public.department_council_members
SET can_post_dept_notices = true
WHERE lower(trim(post)) IN ('dr', 'adr')
  AND can_post_dept_notices = false;

-- Update can_post_to_dept() so:
--   • Admin always passes.
--   • DR and ADR always pass.
--   • Any other department council member (CR, ACR, TnP, Sports, Tech, custom posts)
--     can post to department notices ONLY when can_post_dept_notices = true.
CREATE OR REPLACE FUNCTION public.can_post_to_dept(user_uuid UUID, dept_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT public.is_admin(user_uuid)
        OR EXISTS (
            SELECT 1 FROM public.department_council_members
            WHERE user_id = user_uuid
              AND department_id = dept_id
              AND (
                  lower(trim(post)) IN ('dr', 'adr')
                  OR can_post_dept_notices = true
              )
        );
$$;

GRANT EXECUTE ON FUNCTION public.can_post_to_dept(UUID, UUID)
    TO authenticated;
