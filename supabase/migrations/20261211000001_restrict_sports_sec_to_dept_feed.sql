-- 20261211000001_restrict_sports_sec_to_dept_feed.sql
-- Restricts department Sports Secretaries to their own department's feed
-- (`group_type = 'department'`) for now:
--   • They CAN post sports-related news and schedule trials / practice sessions
--     in their own department feed (handled by can_post_to_dept).
--   • They CANNOT post directly to the campus-wide `sports` or `intramural`
--     group channels for now.
--
-- Depends on: 20261206000003_group_posts_rls_update.sql

-- ─────────────────────────────────────────────────────────────────────────────
-- 1. Sports + Intramural channels — Admin only for now
-- ─────────────────────────────────────────────────────────────────────────────
DROP POLICY IF EXISTS "Sports secs can post sports and intramural notices" ON public.group_posts;

CREATE POLICY "Admins can post sports and intramural notices"
    ON public.group_posts FOR INSERT
    TO authenticated
    WITH CHECK (
        group_type IN ('sports', 'intramural')
        AND author_id = auth.uid()
        AND public.is_admin(auth.uid())
    );

-- ─────────────────────────────────────────────────────────────────────────────
-- 2. Update can_post_to_group() DB function to match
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
        -- Includes DR, ADR, Sports Secretary, etc. for their own department.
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

        -- Campus-wide Sports & Intramural: restricted from dept Sports Secs for now
        WHEN 'sports' THEN
            public.is_admin(auth.uid())

        WHEN 'intramural' THEN
            public.is_admin(auth.uid())

        ELSE false
    END;
$$;
