-- 20261209000003_group_posts_author_read.sql
--
-- Allows post authors to always read back their own group_posts rows,
-- regardless of is_approved status. This prevents the .select()-after-insert
-- pattern from failing when a post is inserted with is_approved = false.
--
-- Also corrects club posts: they should be is_approved = true on insert
-- (club heads are trusted posters — no separate approval step).
-- The Flutter fix handles this, but this policy is a belt-and-braces guard.

-- Allow authors to always read their own group_posts (any type, any status)
DROP POLICY IF EXISTS "Authors can read their own group_posts" ON public.group_posts;

CREATE POLICY "Authors can read their own group_posts"
    ON public.group_posts FOR SELECT
    TO authenticated
    USING (author_id = auth.uid());

-- Admins can read all group_posts
DROP POLICY IF EXISTS "Admins can read all group_posts" ON public.group_posts;

CREATE POLICY "Admins can read all group_posts"
    ON public.group_posts FOR SELECT
    TO authenticated
    USING (public.is_admin(auth.uid()));
