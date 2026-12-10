-- 20261210000001_club_head_management.sql
-- Club Head experience (per AUTH_AND_ROLES_GUIDE.md — one account per person).
--
-- The club head is a regular student who signs in with their college email.
-- Their powers come from a club_members row (role='head') assigned by SC.
-- This migration makes the member-management layer fully self-serve:
--
--   1. can_manage_club honors delegated can_manage_members (deputy core
--      members), not just the head role label.
--   2. RLS lets the Student Council bootstrap heads (the old policy allowed
--      only admin / existing head, so SC could never insert the first head).
--   3. A club head can only ADD members among the club's followers
--      (enforced in RLS, not just the app).
--   4. club_members joins the Realtime publication so role changes reflect
--      instantly in the app (Stream on club_members).
-- Depends on: 20261206000002_dept_council_helpers.sql

-- ─────────────────────────────────────────────────────────────────────────────
-- 1. can_manage_club: head OR delegated member OR admin
-- ─────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.can_manage_club(user_uuid UUID, check_club_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT public.is_admin(user_uuid)
        OR EXISTS (
            SELECT 1 FROM public.club_members
            WHERE club_id = check_club_id
              AND user_id = user_uuid
              AND (
                    role = 'head'
                    OR (can_manage_members = true AND role = 'core_member')
              )
        );
$$;

-- ─────────────────────────────────────────────────────────────────────────────
-- 2. club_members RLS — per-action policies
--    • SC / Admin can insert (bootstrap & annual handover of heads)
--    • Head / delegated core member can insert, but only followers of the
--      club (the head adds members from the students who follow the club)
--    • Head / delegated member / SC / Admin can update & delete
-- ─────────────────────────────────────────────────────────────────────────────
DROP POLICY IF EXISTS "Allow authenticated read for club_members" ON public.club_members;
DROP POLICY IF EXISTS "Club head and admin can manage club_members" ON public.club_members;

CREATE POLICY "Authenticated users can read club members"
    ON public.club_members FOR SELECT
    TO authenticated
    USING (true);

CREATE POLICY "Admin SC or club managers can insert club members"
    ON public.club_members FOR INSERT
    TO authenticated
    WITH CHECK (
        public.is_admin(auth.uid())
        OR public.is_council_member(auth.uid())
        OR (
            public.can_manage_club(auth.uid(), club_id)
            -- A club manager may only add students who follow the club.
            AND EXISTS (
                SELECT 1 FROM public.club_follows cf
                WHERE cf.club_id = club_members.club_id
                  AND cf.user_id = club_members.user_id
            )
            AND club_members.role IN ('member', 'core_member')
        )
    );

CREATE POLICY "Admin SC or club managers can update club members"
    ON public.club_members FOR UPDATE
    TO authenticated
    USING (
        public.is_admin(auth.uid())
        OR public.is_council_member(auth.uid())
        OR public.can_manage_club(auth.uid(), club_id)
    )
    WITH CHECK (
        public.is_admin(auth.uid())
        OR public.is_council_member(auth.uid())
        OR public.can_manage_club(auth.uid(), club_id)
    );

CREATE POLICY "Admin SC or club managers can delete club members"
    ON public.club_members FOR DELETE
    TO authenticated
    USING (
        public.is_admin(auth.uid())
        OR public.is_council_member(auth.uid())
        OR public.can_manage_club(auth.uid(), club_id)
    );

-- ─────────────────────────────────────────────────────────────────────────────
-- 3. Realtime: stream club_members for instant role updates
-- ─────────────────────────────────────────────────────────────────────────────
DO $$
BEGIN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.club_members;
EXCEPTION
    WHEN duplicate_object THEN
        NULL; -- already in the publication
    WHEN undefined_object THEN
        RAISE NOTICE 'supabase_realtime publication not found; enable Realtime for club_members in the dashboard.';
END $$;

-- ─────────────────────────────────────────────────────────────────────────────
-- 4. Trigger: keep a legacy user_roles mirror in sync so the profile badge
--    and role names still show club membership. (The app reads club_members
--    directly now; this mirror is a convenience for older queries.)
-- ─────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.sync_club_member_user_role()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    -- Remove any stale club_member mirror rows for this (user, club)
    DELETE FROM public.user_roles
    WHERE user_id = COALESCE(NEW.user_id, OLD.user_id)
      AND role  = 'club_member'
      AND scope_id = COALESCE(NEW.club_id, OLD.club_id);

    IF TG_OP <> 'DELETE' THEN
        INSERT INTO public.user_roles (user_id, role, scope_id)
        VALUES (NEW.user_id, 'club_member', NEW.club_id);
    END IF;
    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_sync_club_member_user_role ON public.club_members;
CREATE TRIGGER trg_sync_club_member_user_role
    AFTER INSERT OR UPDATE OR DELETE ON public.club_members
    FOR EACH ROW
    EXECUTE FUNCTION public.sync_club_member_user_role();
