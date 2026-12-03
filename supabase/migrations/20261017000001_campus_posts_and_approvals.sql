-- 20261017000001_campus_posts_and_approvals.sql
-- Main Page campus feed, change auditing, approvals, and RSVPs.
-- Depends on: core_schema.sql, role_helpers_and_rls.sql

-- 1. Create Enums
DO $$ BEGIN
    CREATE TYPE post_kind AS ENUM ('event', 'recruitment', 'notice');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
    CREATE TYPE post_status AS ENUM ('pending', 'approved', 'rejected');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

-- 2. Create posts table
CREATE TABLE IF NOT EXISTS public.posts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    author_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    club_id UUID REFERENCES public.clubs(id) ON DELETE SET NULL,
    kind post_kind NOT NULL,
    title TEXT NOT NULL,
    body TEXT NOT NULL,
    venue TEXT,
    starts_at TIMESTAMPTZ,
    ends_at TIMESTAMPTZ,
    poster_url TEXT,
    status post_status NOT NULL DEFAULT 'pending',
    rejection_reason TEXT,
    approved_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    version INT NOT NULL DEFAULT 1
);

-- Indexes for performance
CREATE INDEX IF NOT EXISTS idx_posts_status_created ON public.posts(status, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_posts_author ON public.posts(author_id);
CREATE INDEX IF NOT EXISTS idx_posts_club ON public.posts(club_id);
CREATE INDEX IF NOT EXISTS idx_posts_kind ON public.posts(kind);

-- 3. Create post_changes table (tracks venue and time changes)
CREATE TABLE IF NOT EXISTS public.post_changes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    post_id UUID NOT NULL REFERENCES public.posts(id) ON DELETE CASCADE,
    field TEXT NOT NULL,
    old_value TEXT,
    new_value TEXT,
    changed_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    changed_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_post_changes_post_id ON public.post_changes(post_id, changed_at DESC);

-- 4. Create rsvps table
CREATE TABLE IF NOT EXISTS public.rsvps (
    post_id UUID NOT NULL REFERENCES public.posts(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (post_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_rsvps_user_id ON public.rsvps(user_id);
CREATE INDEX IF NOT EXISTS idx_rsvps_post_id ON public.rsvps(post_id);

-- 5. Helper function: check club membership
CREATE OR REPLACE FUNCTION public.is_club_member_of(user_uuid UUID, check_club_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.club_members
        WHERE user_id = user_uuid
          AND club_id = check_club_id
    )
    OR EXISTS (
        SELECT 1
        FROM public.user_roles
        WHERE user_id = user_uuid
          AND role = 'club_member'::app_role
          AND (scope_id = check_club_id OR scope_id IS NULL)
    );
$$;

-- 6. Trigger function to record edits to venue or time and increment version
CREATE OR REPLACE FUNCTION public.handle_post_edit_changes()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    modifier_id UUID;
    has_critical_change BOOLEAN := false;
BEGIN
    modifier_id := auth.uid();
    IF modifier_id IS NULL THEN
        modifier_id := NEW.author_id;
    END IF;

    -- Prevent non-council authors from self-approving or altering approval metadata
    IF auth.uid() IS NOT NULL AND NOT public.is_council_member(auth.uid()) THEN
        IF NEW.status IS DISTINCT FROM OLD.status THEN
            IF NOT (OLD.status = 'rejected' AND NEW.status = 'pending') THEN
                RAISE EXCEPTION 'Only Council members can change post approval status';
            END IF;
        END IF;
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

DROP TRIGGER IF EXISTS trg_track_post_changes ON public.posts;
CREATE TRIGGER trg_track_post_changes
BEFORE UPDATE ON public.posts
FOR EACH ROW
EXECUTE FUNCTION public.handle_post_edit_changes();

-- 7. Enable RLS
ALTER TABLE public.posts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.post_changes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.rsvps ENABLE ROW LEVEL SECURITY;

-- 8. RLS Policies: posts
-- Select: students read approved; authors read their own; council members read all
DROP POLICY IF EXISTS "Allow read approved posts or own or council" ON public.posts;
CREATE POLICY "Allow read approved posts or own or council"
    ON public.posts FOR SELECT
    TO authenticated
    USING (
        status = 'approved'
        OR author_id = auth.uid()
        OR public.is_council_member(auth.uid())
    );

-- Insert:
-- - Council member inserts directly (approved or pending)
-- - Club members insert pending posts for their club
-- - Users insert pending posts with author_id = auth.uid()
DROP POLICY IF EXISTS "Allow insert posts by permission" ON public.posts;
CREATE POLICY "Allow insert posts by permission"
    ON public.posts FOR INSERT
    TO authenticated
    WITH CHECK (
        (public.is_council_member(auth.uid()) AND author_id = auth.uid())
        OR (
            public.has_role(auth.uid(), 'club_member'::app_role)
            AND status = 'pending'
            AND author_id = auth.uid()
            AND (club_id IS NULL OR public.is_club_member_of(auth.uid(), club_id))
        )
        OR (
            status = 'pending'
            AND author_id = auth.uid()
        )
    );

-- Update: Council members can approve/reject any post; authors can update their own posts
-- (status transition guard is enforced in handle_post_edit_changes BEFORE UPDATE trigger)
DROP POLICY IF EXISTS "Allow update posts by council or author" ON public.posts;
CREATE POLICY "Allow update posts by council or author"
    ON public.posts FOR UPDATE
    TO authenticated
    USING (
        public.is_council_member(auth.uid())
        OR author_id = auth.uid()
    )
    WITH CHECK (
        public.is_council_member(auth.uid())
        OR author_id = auth.uid()
    );

-- Delete: Council or Author
DROP POLICY IF EXISTS "Allow delete posts by council or author" ON public.posts;
CREATE POLICY "Allow delete posts by council or author"
    ON public.posts FOR DELETE
    TO authenticated
    USING (
        public.is_council_member(auth.uid())
        OR author_id = auth.uid()
    );

-- 9. RLS Policies: post_changes
DROP POLICY IF EXISTS "Allow read post changes if post readable" ON public.post_changes;
CREATE POLICY "Allow read post changes if post readable"
    ON public.post_changes FOR SELECT
    TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.posts p
            WHERE p.id = post_changes.post_id
              AND (
                  p.status = 'approved'
                  OR p.author_id = auth.uid()
                  OR public.is_council_member(auth.uid())
              )
        )
    );

DROP POLICY IF EXISTS "Allow insert post changes via trigger or council" ON public.post_changes;
CREATE POLICY "Allow insert post changes via trigger or council"
    ON public.post_changes FOR INSERT
    TO authenticated
    WITH CHECK (true);

-- 10. RLS Policies: rsvps
DROP POLICY IF EXISTS "Allow read rsvps" ON public.rsvps;
CREATE POLICY "Allow read rsvps"
    ON public.rsvps FOR SELECT
    TO authenticated
    USING (true);

DROP POLICY IF EXISTS "Allow insert own rsvp" ON public.rsvps;
CREATE POLICY "Allow insert own rsvp"
    ON public.rsvps FOR INSERT
    TO authenticated
    WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Allow delete own rsvp" ON public.rsvps;
CREATE POLICY "Allow delete own rsvp"
    ON public.rsvps FOR DELETE
    TO authenticated
    USING (auth.uid() = user_id);
