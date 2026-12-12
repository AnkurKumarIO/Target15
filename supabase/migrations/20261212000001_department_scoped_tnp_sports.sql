-- Scope TNP and Sports posts to the author's / reader's department.
-- Existing TNP and Sports posts without department_id remain unassigned and
-- are not shown in department feeds.

CREATE INDEX IF NOT EXISTS idx_group_posts_tnp_department
    ON public.group_posts(department_id, created_at DESC)
    WHERE group_type = 'tnp';

CREATE INDEX IF NOT EXISTS idx_group_posts_sports_department
    ON public.group_posts(department_id, created_at DESC)
    WHERE group_type = 'sports';

DROP POLICY IF EXISTS "TNP posts readable by authenticated" ON public.group_posts;
DROP POLICY IF EXISTS "Sports posts readable by authenticated" ON public.group_posts;

CREATE POLICY "TNP posts visible to department members"
    ON public.group_posts FOR SELECT TO authenticated
    USING (
        group_type = 'tnp'
        AND department_id IS NOT NULL
        AND (
            public.is_admin(auth.uid())
            OR EXISTS (
                SELECT 1 FROM public.profiles p
                WHERE p.id = auth.uid()
                  AND p.department_id = group_posts.department_id
            )
        )
    );

CREATE POLICY "Sports posts visible to department members"
    ON public.group_posts FOR SELECT TO authenticated
    USING (
        group_type = 'sports'
        AND department_id IS NOT NULL
        AND (
            public.is_admin(auth.uid())
            OR EXISTS (
                SELECT 1 FROM public.profiles p
                WHERE p.id = auth.uid()
                  AND p.department_id = group_posts.department_id
            )
        )
    );

DROP POLICY IF EXISTS "TNP reps can post TNP notices" ON public.group_posts;

CREATE POLICY "TNP reps can post to their department TNP feed"
    ON public.group_posts FOR INSERT TO authenticated
    WITH CHECK (
        group_type = 'tnp'
        AND author_id = auth.uid()
        AND department_id IS NOT NULL
        AND (
            public.is_admin(auth.uid())
            OR EXISTS (
                SELECT 1 FROM public.department_council_members cm
                WHERE cm.user_id = auth.uid()
                  AND cm.department_id = group_posts.department_id
                  AND cm.post = 'tnp_rep'
                  AND cm.can_post = true
            )
        )
    );

DROP POLICY IF EXISTS "Sports secs can post sports and intramural notices" ON public.group_posts;
DROP POLICY IF EXISTS "Admins can post sports and intramural notices" ON public.group_posts;

CREATE POLICY "Sports secretaries can post to their department sports feed"
    ON public.group_posts FOR INSERT TO authenticated
    WITH CHECK (
        group_type = 'sports'
        AND author_id = auth.uid()
        AND department_id IS NOT NULL
        AND (
            public.is_admin(auth.uid())
            OR EXISTS (
                SELECT 1 FROM public.department_council_members cm
                WHERE cm.user_id = auth.uid()
                  AND cm.department_id = group_posts.department_id
                  AND cm.post = 'sports_secretary'
                  AND cm.can_post = true
            )
        )
    );

CREATE POLICY "Admins can post intramural notices"
    ON public.group_posts FOR INSERT TO authenticated
    WITH CHECK (
        group_type = 'intramural'
        AND author_id = auth.uid()
        AND public.is_admin(auth.uid())
    );

CREATE OR REPLACE FUNCTION public.can_post_to_group(
    p_group_type group_type,
    p_scope_id UUID DEFAULT NULL
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT CASE p_group_type
        WHEN 'club' THEN
            public.is_admin(auth.uid()) OR EXISTS (
                SELECT 1 FROM public.club_members
                WHERE club_id = p_scope_id
                  AND user_id = auth.uid()
                  AND can_post = true
            )
        WHEN 'class' THEN
            public.is_admin(auth.uid())
            OR public.is_class_cr(auth.uid(), p_scope_id)
        WHEN 'department' THEN
            public.is_admin(auth.uid())
            OR public.can_post_to_dept(auth.uid(), p_scope_id)
        WHEN 'tnp' THEN
            p_scope_id IS NOT NULL
            AND (
                public.is_admin(auth.uid())
                OR EXISTS (
                    SELECT 1 FROM public.department_council_members
                    WHERE user_id = auth.uid()
                      AND department_id = p_scope_id
                      AND post = 'tnp_rep'
                      AND can_post = true
                )
            )
        WHEN 'sports' THEN
            p_scope_id IS NOT NULL
            AND (
                public.is_admin(auth.uid())
                OR EXISTS (
                    SELECT 1 FROM public.department_council_members
                    WHERE user_id = auth.uid()
                      AND department_id = p_scope_id
                      AND post = 'sports_secretary'
                      AND can_post = true
                )
            )
        WHEN 'intramural' THEN
            public.is_admin(auth.uid())
        ELSE false
    END;
$$;

GRANT EXECUTE ON FUNCTION public.can_post_to_group(group_type, UUID)
    TO authenticated;
