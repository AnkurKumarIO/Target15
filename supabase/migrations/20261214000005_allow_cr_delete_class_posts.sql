-- 20261214000005_allow_cr_delete_class_posts.sql
-- Allows any CR or ACR of a class (via public.is_class_cr) to delete any
-- class announcement (group_type = 'class') in their class, not just posts
-- they authored themselves. Authors and admins retain their delete rights.
-- Idempotent: safe to run multiple times.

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
