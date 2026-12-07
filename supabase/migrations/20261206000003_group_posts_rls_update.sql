-- 20261206000003_group_posts_rls_update.sql
-- Rewrites group_posts INSERT policies to match the correct ownership model:
--
--   Each group channel is SELF-GOVERNED by its own role holders.
--   Student Council does NOT govern group channels — SC only governs the
--   common campus feed (public.posts table).
--
--   Channel ownership:
--     club        → club head or core_member (can_post = true in club_members)
--     class       → CR of that class (dept_council_members post='cr' OR user_roles for 1st-year)
--     department  → any dept council member with can_post = true (DR, ADR, or delegated)
--     tnp         → TNP Rep of any dept (dept_council_members post='tnp_rep', can_post = true)
--     sports      → Sports Sec of any dept (dept_council_members post='sports_secretary', can_post = true)
--     intramural  → Sports Sec of any dept (same as sports)
--
--   Admin can always post anywhere.
--   SC cannot post to group channels (they have the campus feed for that).
--
-- Depends on: 20261206000002_dept_council_helpers.sql

-- ─────────────────────────────────────────────────────────────────────────────
-- 1. Club channel
-- ─────────────────────────────────────────────────────────────────────────────
DROP POLICY IF EXISTS "Club heads can post to their club" ON public.group_posts;

CREATE POLICY "Club members with can_post can post to their club"
    ON public.group_posts FOR INSERT
    TO authenticated
    WITH CHECK (
        group_type = 'club'
        AND author_id = auth.uid()
        AND club_id IS NOT NULL
        AND (
            public.is_admin(auth.uid())
            OR EXISTS (
                SELECT 1 FROM public.club_members cm
                WHERE cm.club_id  = group_posts.club_id
                  AND cm.user_id  = auth.uid()
                  AND cm.can_post = true
            )
        )
    );

-- ─────────────────────────────────────────────────────────────────────────────
-- 2. Class channel
-- ─────────────────────────────────────────────────────────────────────────────
DROP POLICY IF EXISTS "Class reps can post class announcements" ON public.group_posts;

CREATE POLICY "CR of that class can post class announcements"
    ON public.group_posts FOR INSERT
    TO authenticated
    WITH CHECK (
        group_type = 'class'
        AND author_id = auth.uid()
        AND class_id IS NOT NULL
        AND (
            public.is_admin(auth.uid())
            -- is_class_cr checks both dept_council_members (year 2–5)
            -- and user_roles (year 1 first-year CRs)
            OR public.is_class_cr(auth.uid(), class_id)
        )
    );

-- ─────────────────────────────────────────────────────────────────────────────
-- 3. Department channel
--    Any dept council member with can_post = true for that department.
--    SC is intentionally excluded — the dept council owns their feed.
-- ─────────────────────────────────────────────────────────────────────────────
DROP POLICY IF EXISTS "Council can post department news" ON public.group_posts;

CREATE POLICY "Dept council members can post department news"
    ON public.group_posts FOR INSERT
    TO authenticated
    WITH CHECK (
        group_type = 'department'
        AND author_id = auth.uid()
        AND department_id IS NOT NULL
        AND (
            public.is_admin(auth.uid())
            OR public.can_post_to_dept(auth.uid(), department_id)
        )
    );

-- ─────────────────────────────────────────────────────────────────────────────
-- 4. TNP channel
--    TNP Rep of any department. SC excluded.
-- ─────────────────────────────────────────────────────────────────────────────
DROP POLICY IF EXISTS "Authorised users can post TNP notices" ON public.group_posts;

CREATE POLICY "TNP reps can post TNP notices"
    ON public.group_posts FOR INSERT
    TO authenticated
    WITH CHECK (
        group_type = 'tnp'
        AND author_id = auth.uid()
        AND (
            public.is_admin(auth.uid())
            OR EXISTS (
                SELECT 1 FROM public.department_council_members
                WHERE user_id = auth.uid()
                  AND post    = 'tnp_rep'
                  AND can_post = true
            )
        )
    );

-- ─────────────────────────────────────────────────────────────────────────────
-- 5. Sports + Intramural channels
--    Sports Secretary of any department. SC excluded.
-- ─────────────────────────────────────────────────────────────────────────────
DROP POLICY IF EXISTS "Sports secretary can post sports notices" ON public.group_posts;

CREATE POLICY "Sports secs can post sports and intramural notices"
    ON public.group_posts FOR INSERT
    TO authenticated
    WITH CHECK (
        group_type IN ('sports', 'intramural')
        AND author_id = auth.uid()
        AND (
            public.is_admin(auth.uid())
            OR EXISTS (
                SELECT 1 FROM public.department_council_members
                WHERE user_id = auth.uid()
                  AND post    = 'sports_secretary'
                  AND can_post = true
            )
        )
    );

-- ─────────────────────────────────────────────────────────────────────────────
-- 6. Update can_post_to_group() DB function to match the new rules.
--    This function is called from Flutter via RPC to check posting permission
--    before showing the post button in the UI.
-- ─────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.can_post_to_group(
    p_group_type  group_type,
    p_scope_id    UUID DEFAULT NULL   -- club_id, class_id, department_id as appropriate
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT CASE p_group_type

        -- Club: head or core_member (can_post flag)
        WHEN 'club' THEN
            public.is_admin(auth.uid())
            OR EXISTS (
                SELECT 1 FROM public.club_members
                WHERE club_id  = p_scope_id
                  AND user_id  = auth.uid()
                  AND can_post = true
            )

        -- Class: CR of that specific class (year-1 or year 2–5)
        WHEN 'class' THEN
            public.is_admin(auth.uid())
            OR public.is_class_cr(auth.uid(), p_scope_id)

        -- Department: any dept council member with can_post = true
        -- (SC excluded — they use the campus feed)
        WHEN 'department' THEN
            public.is_admin(auth.uid())
            OR public.can_post_to_dept(auth.uid(), p_scope_id)

        -- TNP: TNP rep of any department
        WHEN 'tnp' THEN
            public.is_admin(auth.uid())
            OR EXISTS (
                SELECT 1 FROM public.department_council_members
                WHERE user_id = auth.uid()
                  AND post    = 'tnp_rep'
                  AND can_post = true
            )

        -- Sports & Intramural: Sports Sec of any department
        WHEN 'sports' THEN
            public.is_admin(auth.uid())
            OR EXISTS (
                SELECT 1 FROM public.department_council_members
                WHERE user_id = auth.uid()
                  AND post    = 'sports_secretary'
                  AND can_post = true
            )

        WHEN 'intramural' THEN
            public.is_admin(auth.uid())
            OR EXISTS (
                SELECT 1 FROM public.department_council_members
                WHERE user_id = auth.uid()
                  AND post    = 'sports_secretary'
                  AND can_post = true
            )

        ELSE false
    END;
$$;

GRANT EXECUTE ON FUNCTION public.can_post_to_group(group_type, UUID) TO authenticated;

-- ─────────────────────────────────────────────────────────────────────────────
-- 7. UPDATE policy for group_posts
--    Authors can edit their own posts. Admins can edit anything.
--    SC cannot override group posts.
-- ─────────────────────────────────────────────────────────────────────────────
DROP POLICY IF EXISTS "Authors and admins can delete group posts" ON public.group_posts;

CREATE POLICY "Authors and admins can delete group posts"
    ON public.group_posts FOR DELETE
    TO authenticated
    USING (
        author_id = auth.uid()
        OR public.is_admin(auth.uid())
    );
