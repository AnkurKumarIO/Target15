-- 20261209000002_sc_club_management_rls.sql
--
-- Grants Student Council members write access to `clubs` and `club_members`
-- so they can create clubs and assign/remove club heads from the SC dashboard.
--
-- Problem this solves:
--   1. `clubs` INSERT fails for SC — the existing policy only allows admin.
--   2. `club_members` INSERT/DELETE fails for SC when assigning a club head —
--      `can_manage_club()` returns false because SC aren't in club_members,
--      and when a club has no head yet there is no existing head row to match.
--
-- Governance rule:
--   • Admin + SC → can create/update clubs and assign/remove any club head
--   • Club head  → can manage their own club's members (unchanged)
--   • Everyone else → read only (unchanged)

-- ─────────────────────────────────────────────────────────────────────────────
-- 1. clubs table — allow SC to create and update clubs
-- ─────────────────────────────────────────────────────────────────────────────

DROP POLICY IF EXISTS "Allow admin manage clubs" ON public.clubs;

CREATE POLICY "Admin and SC can manage clubs"
    ON public.clubs FOR ALL
    TO authenticated
    USING (
        public.is_admin(auth.uid())
        OR public.is_council_member(auth.uid())
    )
    WITH CHECK (
        public.is_admin(auth.uid())
        OR public.is_council_member(auth.uid())
    );

-- ─────────────────────────────────────────────────────────────────────────────
-- 2. club_members table — allow SC to assign/remove club heads
--
-- The existing "Club head and admin can manage club_members" policy covers
-- club heads managing their own members. We add a separate policy so SC
-- can also INSERT/UPDATE/DELETE any club_members row (for head assignment).
-- ─────────────────────────────────────────────────────────────────────────────

DROP POLICY IF EXISTS "SC can manage club head assignments" ON public.club_members;

CREATE POLICY "SC can manage club head assignments"
    ON public.club_members FOR ALL
    TO authenticated
    USING (public.is_council_member(auth.uid()))
    WITH CHECK (public.is_council_member(auth.uid()));
