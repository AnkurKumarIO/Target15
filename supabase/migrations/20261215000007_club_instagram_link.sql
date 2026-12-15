-- 20261215000007_club_instagram_link.sql
-- Adds optional Instagram link support to public.clubs so club heads can
-- add or edit their club's Instagram page URL (readable by all authenticated
-- students on ClubDetailScreen).
-- Note: Existing UPDATE RLS policies on public.clubs ("Club heads and admins
-- can update club branding" / "Admin and SC can manage clubs") already permit
-- club heads (role = 'head'), SC members, and admins to update club rows.

ALTER TABLE public.clubs
    ADD COLUMN IF NOT EXISTS instagram_url TEXT;

COMMENT ON COLUMN public.clubs.instagram_url IS
    'Optional Instagram profile URL or normalized https://www.instagram.com/... link managed by the club head.';
