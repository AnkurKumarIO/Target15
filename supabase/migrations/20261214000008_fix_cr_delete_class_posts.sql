-- 20261214000008_fix_cr_delete_class_posts.sql
-- Ensures any CR or ACR of a class can both read (required for
-- `DELETE ... RETURNING id` in PostgREST when profiles.class_id is NULL or
-- differs) and delete any class announcement (`group_type = 'class'`) in their
-- class, regardless of who originally authored the post.
--
-- Self-contained & idempotent: safe to run in the Supabase SQL Editor even if
-- earlier CR/ACR deletion migrations were skipped.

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
            WHERE user_id           = user_uuid
              AND lower(trim(post)) IN ('cr', 'acr')
              AND class_id          = check_class_id
        )
        -- First-year / legacy CRs in user_roles
        OR EXISTS (
            SELECT 1 FROM public.user_roles
            WHERE user_id  = user_uuid
              AND role     = 'class_rep'::app_role
              AND scope_id = check_class_id
        );
$$;

GRANT EXECUTE ON FUNCTION public.is_class_cr(UUID, UUID) TO authenticated;

-- Allow class CRs/ACRs to SELECT class posts for their assigned class even if
-- their own profiles.class_id is NULL or points elsewhere (needed by
-- `.delete().eq('id', postId).select('id').single()`).
DROP POLICY IF EXISTS "Class CRs can read their class group_posts" ON public.group_posts;

CREATE POLICY "Class CRs can read their class group_posts"
    ON public.group_posts FOR SELECT
    TO authenticated
    USING (
        group_type = 'class'
        AND class_id IS NOT NULL
        AND public.is_class_cr(auth.uid(), class_id)
    );

-- Allow authors, admins, and any CR/ACR of that class to delete class posts.
DROP POLICY IF EXISTS "Authors and admins can delete group posts" ON public.group_posts;
DROP POLICY IF EXISTS "Authors, admins, and class CRs can delete group posts" ON public.group_posts;

CREATE POLICY "Authors, admins, and class CRs can delete group posts"
    ON public.group_posts FOR DELETE
    TO authenticated
    USING (
        author_id = auth.uid()
        OR public.is_admin(auth.uid())
        OR (
            group_type = 'class'
            AND class_id IS NOT NULL
            AND public.is_class_cr(auth.uid(), class_id)
        )
    );
