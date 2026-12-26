-- 20261212000004_allow_acr_class_posts.sql
-- Extends public.is_class_cr() so Assistant Class Representatives (post = 'acr')
-- appointed by a Department Representative (DR) can publish class announcements
-- to group_posts under the same class-level RLS checks as CRs (post = 'cr').
--
-- Idempotent: safe to re-run in the Supabase SQL Editor.

CREATE OR REPLACE FUNCTION public.is_class_cr(user_uuid UUID, check_class_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT public.is_admin(user_uuid)
        -- CRs and ACRs appointed in department_council_members
        OR EXISTS (
            SELECT 1 FROM public.department_council_members
            WHERE user_id  = user_uuid
              AND post     IN ('cr', 'acr')
              AND class_id = check_class_id
        )
        -- Legacy / first-year CRs in user_roles
        OR EXISTS (
            SELECT 1 FROM public.user_roles
            WHERE user_id  = user_uuid
              AND role     = 'class_rep'::app_role
              AND scope_id = check_class_id
        );
$$;
