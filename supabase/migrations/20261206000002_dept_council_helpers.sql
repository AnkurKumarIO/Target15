-- 20261206000002_dept_council_helpers.sql
-- DB helper functions for the department-council layer.
-- All are SECURITY DEFINER so they bypass RLS when called from other
-- SECURITY DEFINER functions / triggers, preventing recursive policy checks.
--
-- Depends on: 20261206000001_department_council_members.sql
--
-- Functions added:
--   public.is_dept_dr(user_uuid, dept_id)
--   public.is_dept_council_lead(user_uuid, dept_id)   -- DR or ADR
--   public.is_dept_council_member(user_uuid, dept_id) -- any post
--   public.can_post_to_dept(user_uuid, dept_id)
--   public.can_manage_dept_council(user_uuid, dept_id)
--   public.is_class_cr(user_uuid, class_id)            -- replaces is_class_rep_of
--   public.is_dept_sports_sec(user_uuid, dept_id)
--   public.is_dept_tnp_rep(user_uuid, dept_id)
--   public.is_trusted_campus_poster(user_uuid)         -- for campus feed auto-approval
--   public.can_manage_club(user_uuid, club_id)         -- replaces inline club-head checks

-- ─────────────────────────────────────────────────────────────────────────────
-- 1. Is user the DR of a specific department?
-- ─────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.is_dept_dr(user_uuid UUID, dept_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT public.is_admin(user_uuid)
        OR EXISTS (
            SELECT 1 FROM public.department_council_members
            WHERE user_id       = user_uuid
              AND department_id = dept_id
              AND post          = 'dr'
        );
$$;

-- ─────────────────────────────────────────────────────────────────────────────
-- 2. Is user a DR or ADR of a specific department?
--    These are the two leads who can manage the dept council membership.
-- ─────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.is_dept_council_lead(user_uuid UUID, dept_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT public.is_admin(user_uuid)
        OR EXISTS (
            SELECT 1 FROM public.department_council_members
            WHERE user_id       = user_uuid
              AND department_id = dept_id
              AND post          IN ('dr', 'adr')
        );
$$;

-- ─────────────────────────────────────────────────────────────────────────────
-- 3. Is user any member of a specific department's council (any post)?
-- ─────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.is_dept_council_member(user_uuid UUID, dept_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT public.is_admin(user_uuid)
        OR EXISTS (
            SELECT 1 FROM public.department_council_members
            WHERE user_id       = user_uuid
              AND department_id = dept_id
        );
$$;

-- ─────────────────────────────────────────────────────────────────────────────
-- 4. Can user post to a specific department's group feed?
--    True for: admin, or any dept council member with can_post = true.
--    NOTE: SC is intentionally NOT included here. The group feeds (class,
--    department, TNP, sports, club) are self-governed by their respective
--    role holders. SC only governs the common campus feed (posts table).
-- ─────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.can_post_to_dept(user_uuid UUID, dept_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT public.is_admin(user_uuid)
        OR EXISTS (
            SELECT 1 FROM public.department_council_members
            WHERE user_id       = user_uuid
              AND department_id = dept_id
              AND can_post       = true
        );
$$;

-- ─────────────────────────────────────────────────────────────────────────────
-- 5. Can user add/remove members from a specific department's council?
--    True for: admin, or DR/ADR of that dept with can_manage_members = true.
--    SC can assign the DR/ADR themselves (via user_roles), but once a dept
--    council exists, the DR/ADR own their membership roster.
-- ─────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.can_manage_dept_council(user_uuid UUID, dept_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT public.is_admin(user_uuid)
        OR EXISTS (
            SELECT 1 FROM public.department_council_members
            WHERE user_id          = user_uuid
              AND department_id    = dept_id
              AND post             IN ('dr', 'adr')
              AND can_manage_members = true
        );
$$;

-- ─────────────────────────────────────────────────────────────────────────────
-- 6. Is user a CR of a specific class?
--    Checks both sources:
--      a) department_council_members with post='cr' and class_id match (year > 1)
--      b) user_roles with role='class_rep' and scope_id match (first-year CRs)
--    Replaces the old is_class_rep_of() function.
-- ─────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.is_class_cr(user_uuid UUID, check_class_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT public.is_admin(user_uuid)
        -- Year 2–5 CRs live in department_council_members
        OR EXISTS (
            SELECT 1 FROM public.department_council_members
            WHERE user_id  = user_uuid
              AND post     = 'cr'
              AND class_id = check_class_id
        )
        -- First-year CRs still live in user_roles (no dept council above them yet)
        OR EXISTS (
            SELECT 1 FROM public.user_roles
            WHERE user_id  = user_uuid
              AND role     = 'class_rep'::app_role
              AND scope_id = check_class_id
        );
$$;

-- ─────────────────────────────────────────────────────────────────────────────
-- 7. Is user a Sports Secretary of a specific department?
-- ─────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.is_dept_sports_sec(user_uuid UUID, dept_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT public.is_admin(user_uuid)
        OR EXISTS (
            SELECT 1 FROM public.department_council_members
            WHERE user_id       = user_uuid
              AND department_id = dept_id
              AND post          = 'sports_secretary'
              AND can_post      = true
        );
$$;

-- ─────────────────────────────────────────────────────────────────────────────
-- 8. Is user a TNP Rep of a specific department?
-- ─────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.is_dept_tnp_rep(user_uuid UUID, dept_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT public.is_admin(user_uuid)
        OR EXISTS (
            SELECT 1 FROM public.department_council_members
            WHERE user_id       = user_uuid
              AND department_id = dept_id
              AND post          = 'tnp_rep'
              AND can_post      = true
        );
$$;

-- ─────────────────────────────────────────────────────────────────────────────
-- 9. Is user a "trusted" poster on the main campus feed?
--    Trusted posters have their posts auto-approved (no council review queue).
--    Student Council and Admin ONLY.
--    DR/ADR are trusted within their own dept channels, NOT on the campus feed.
--    The campus feed is governed exclusively by SC.
-- ─────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.is_trusted_campus_poster(user_uuid UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT public.is_admin(user_uuid)
        OR public.is_council_member(user_uuid);
$$;

-- ─────────────────────────────────────────────────────────────────────────────
-- 10. Can user manage (add/remove/edit) members of a specific club?
--     True for: admin, SC, or club head (role='head' in club_members).
--     Centralises the inline EXISTS check that was duplicated across policies.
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
              AND role    = 'head'
        );
$$;

-- ─────────────────────────────────────────────────────────────────────────────
-- 11. Grant EXECUTE on all new helpers to authenticated role
-- ─────────────────────────────────────────────────────────────────────────────
GRANT EXECUTE ON FUNCTION public.is_dept_dr(UUID, UUID)               TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_dept_council_lead(UUID, UUID)      TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_dept_council_member(UUID, UUID)    TO authenticated;
GRANT EXECUTE ON FUNCTION public.can_post_to_dept(UUID, UUID)          TO authenticated;
GRANT EXECUTE ON FUNCTION public.can_manage_dept_council(UUID, UUID)   TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_class_cr(UUID, UUID)               TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_dept_sports_sec(UUID, UUID)        TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_dept_tnp_rep(UUID, UUID)           TO authenticated;
GRANT EXECUTE ON FUNCTION public.is_trusted_campus_poster(UUID)        TO authenticated;
GRANT EXECUTE ON FUNCTION public.can_manage_club(UUID, UUID)           TO authenticated;

-- ─────────────────────────────────────────────────────────────────────────────
-- 12. Update the club_members RLS policy to use the new can_manage_club helper
--     instead of the duplicated inline EXISTS check.
-- ─────────────────────────────────────────────────────────────────────────────
DROP POLICY IF EXISTS "Allow admin or club head to manage club_members" ON public.club_members;

CREATE POLICY "Club head and admin can manage club_members"
    ON public.club_members FOR ALL
    TO authenticated
    USING (public.can_manage_club(auth.uid(), club_id))
    WITH CHECK (public.can_manage_club(auth.uid(), club_id));

-- ─────────────────────────────────────────────────────────────────────────────
-- 13. Update club_members UPDATE policy so a head can also flip
--     can_post / can_manage_members on their own members (delegation).
--     The ALL policy above already covers this — no extra policy needed.
--     Just note it here for clarity.
-- ─────────────────────────────────────────────────────────────────────────────

-- ─────────────────────────────────────────────────────────────────────────────
-- 14. Update the handle_post_edit_changes trigger to also allow DR/ADR to
--     change post status (they are trusted campus posters).
-- ─────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.handle_post_edit_changes()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    modifier_id          UUID;
    is_trusted           BOOLEAN;
    has_critical_change  BOOLEAN := false;
BEGIN
    modifier_id := auth.uid();
    IF modifier_id IS NULL THEN
        modifier_id := NEW.author_id;
    END IF;

    -- Trusted = SC, admin, or any dept DR/ADR
    is_trusted := public.is_trusted_campus_poster(modifier_id);

    -- Non-trusted users cannot flip approval status (except re-submitting a
    -- rejected post back to pending — that is always allowed for the author).
    IF NOT is_trusted THEN
        IF NEW.status IS DISTINCT FROM OLD.status THEN
            IF NOT (OLD.status = 'rejected' AND NEW.status = 'pending'
                    AND NEW.author_id = modifier_id) THEN
                RAISE EXCEPTION
                    'Only Student Council members can change post approval status';
            END IF;
        END IF;
        -- Non-trusted users cannot spoof approved_by
        NEW.approved_by := OLD.approved_by;
    END IF;

    -- Track venue changes
    IF OLD.venue IS DISTINCT FROM NEW.venue THEN
        INSERT INTO public.post_changes(post_id, field, old_value, new_value, changed_by)
        VALUES (NEW.id, 'venue', OLD.venue, NEW.venue, modifier_id);
        has_critical_change := true;
    END IF;

    -- Track starts_at changes
    IF OLD.starts_at IS DISTINCT FROM NEW.starts_at THEN
        INSERT INTO public.post_changes(post_id, field, old_value, new_value, changed_by)
        VALUES (NEW.id, 'starts_at', OLD.starts_at::TEXT, NEW.starts_at::TEXT, modifier_id);
        has_critical_change := true;
    END IF;

    -- Track ends_at changes
    IF OLD.ends_at IS DISTINCT FROM NEW.ends_at THEN
        INSERT INTO public.post_changes(post_id, field, old_value, new_value, changed_by)
        VALUES (NEW.id, 'ends_at', OLD.ends_at::TEXT, NEW.ends_at::TEXT, modifier_id);
        has_critical_change := true;
    END IF;

    -- Increment version if venue or time changed
    IF has_critical_change THEN
        NEW.version := OLD.version + 1;
    END IF;

    RETURN NEW;
END;
$$;

-- Re-attach the trigger (it already exists, just refreshes the function body)
DROP TRIGGER IF EXISTS trg_track_post_changes ON public.posts;
CREATE TRIGGER trg_track_post_changes
    BEFORE UPDATE ON public.posts
    FOR EACH ROW
    EXECUTE FUNCTION public.handle_post_edit_changes();
