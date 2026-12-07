-- 20261206000001_department_council_members.sql
-- Introduces the Department Council layer: a flexible membership table that sits
-- between the Student Council (institute-level) and class-level roles.
--
-- Hierarchy:
--   Student Council (institute-wide)
--   ├── Department Council (DR + ADR + their sub-posts, one per department)
--   │   ├── TNP Rep          (post = 'tnp_rep',           under each dept council)
--   │   ├── Sports Secretary (post = 'sports_secretary',  under each dept council)
--   │   ├── CR               (post = 'cr',                under dept council, except 1st-year CRs)
--   │   └── [any custom post name — DR/ADR inserts freely, no migration needed]
--   │       └── General Students (student role, auto-assigned on signup)
--   │
--   └── Clubs (institute-wide, directly under SC — NOT under any dept council)
--       ├── Club Head  (club_members.role = 'head')
--       │   ├── Core Members  (club_members.role = 'core_member')
--       │   └── General Club Members  (club_members.role = 'member')
--       └── All students can follow/read clubs regardless of department
--
-- Depends on: core_schema.sql, role_helpers_and_rls.sql, class_dr_and_adoption.sql

-- ─────────────────────────────────────────────────────────────────────────────
-- 1. department_council_members table
-- ─────────────────────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.department_council_members (
    id              UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
    department_id   UUID        NOT NULL REFERENCES public.departments(id) ON DELETE CASCADE,
    user_id         UUID        NOT NULL REFERENCES public.profiles(id)    ON DELETE CASCADE,

    -- Free-text post name. Well-known values: 'dr', 'adr', 'tnp_rep',
    -- 'sports_secretary', 'cr'. Any custom string is valid.
    post            TEXT        NOT NULL CHECK (length(trim(post)) BETWEEN 1 AND 100),

    -- For post='cr' this must be non-null; for all other posts it stays null.
    class_id        UUID        REFERENCES public.classes(id) ON DELETE SET NULL,

    -- Posting rights: can this member publish to the department's group feed?
    can_post        BOOLEAN     NOT NULL DEFAULT true,

    -- Management rights: can this member add/remove other dept council members?
    -- DR and ADR get this by default; everyone else does not.
    can_manage_members BOOLEAN  NOT NULL DEFAULT false,

    -- Audit: who assigned this membership
    granted_by      UUID        REFERENCES public.profiles(id) ON DELETE SET NULL,

    created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),

    -- A person can hold the same post only once per department
    CONSTRAINT unique_dept_council_post UNIQUE (department_id, user_id, post)
);

-- ─────────────────────────────────────────────────────────────────────────────
-- 2. Indexes
-- ─────────────────────────────────────────────────────────────────────────────
CREATE INDEX IF NOT EXISTS idx_dcm_department ON public.department_council_members(department_id);
CREATE INDEX IF NOT EXISTS idx_dcm_user       ON public.department_council_members(user_id);
CREATE INDEX IF NOT EXISTS idx_dcm_post       ON public.department_council_members(post);
CREATE INDEX IF NOT EXISTS idx_dcm_class      ON public.department_council_members(class_id)
    WHERE class_id IS NOT NULL;

-- ─────────────────────────────────────────────────────────────────────────────
-- 3. Add flexibility columns to club_members
--    can_post           – explicit posting right (derived from role today, but
--                         now overrideable by the club head)
--    can_manage_members – right to add/remove club members
--    granted_by         – audit trail
-- ─────────────────────────────────────────────────────────────────────────────
ALTER TABLE public.club_members
    ADD COLUMN IF NOT EXISTS can_post            BOOLEAN NOT NULL DEFAULT false,
    ADD COLUMN IF NOT EXISTS can_manage_members  BOOLEAN NOT NULL DEFAULT false,
    ADD COLUMN IF NOT EXISTS granted_by          UUID    REFERENCES public.profiles(id) ON DELETE SET NULL;

-- Back-fill from the existing role column so nothing breaks
UPDATE public.club_members
    SET can_post = true
    WHERE role IN ('head', 'core_member');

UPDATE public.club_members
    SET can_manage_members = true
    WHERE role = 'head';

-- ─────────────────────────────────────────────────────────────────────────────
-- 4. Enable RLS
-- ─────────────────────────────────────────────────────────────────────────────
ALTER TABLE public.department_council_members ENABLE ROW LEVEL SECURITY;

-- ─────────────────────────────────────────────────────────────────────────────
-- 5. RLS policies for department_council_members
-- ─────────────────────────────────────────────────────────────────────────────

-- Everyone on campus can see who holds which dept council post
CREATE POLICY "Authenticated users can read dept council members"
    ON public.department_council_members FOR SELECT
    TO authenticated
    USING (true);

-- Only admins or existing DR/ADR of that department can manage members.
-- SC assigns the DR/ADR via user_roles (council_member level). Once the
-- dept council exists, the DR/ADR own their roster without SC involvement.
CREATE POLICY "SC and dept leads can insert dept council members"
    ON public.department_council_members FOR INSERT
    TO authenticated
    WITH CHECK (
        -- System admin
        public.is_admin(auth.uid())
        -- Student Council can bootstrap a new dept council (assign first DR/ADR)
        OR public.is_council_member(auth.uid())
        -- Existing DR or ADR of this department manages further members
        OR EXISTS (
            SELECT 1 FROM public.department_council_members existing
            WHERE existing.user_id       = auth.uid()
              AND existing.department_id = department_council_members.department_id
              AND existing.post          IN ('dr', 'adr')
              AND existing.can_manage_members = true
        )
    );

CREATE POLICY "SC and dept leads can update dept council members"
    ON public.department_council_members FOR UPDATE
    TO authenticated
    USING (
        public.is_admin(auth.uid())
        OR public.is_council_member(auth.uid())
        OR EXISTS (
            SELECT 1 FROM public.department_council_members existing
            WHERE existing.user_id       = auth.uid()
              AND existing.department_id = department_council_members.department_id
              AND existing.post          IN ('dr', 'adr')
              AND existing.can_manage_members = true
        )
    )
    WITH CHECK (
        public.is_admin(auth.uid())
        OR public.is_council_member(auth.uid())
        OR EXISTS (
            SELECT 1 FROM public.department_council_members existing
            WHERE existing.user_id       = auth.uid()
              AND existing.department_id = department_council_members.department_id
              AND existing.post          IN ('dr', 'adr')
              AND existing.can_manage_members = true
        )
    );

CREATE POLICY "SC and dept leads can delete dept council members"
    ON public.department_council_members FOR DELETE
    TO authenticated
    USING (
        public.is_admin(auth.uid())
        OR public.is_council_member(auth.uid())
        OR EXISTS (
            SELECT 1 FROM public.department_council_members existing
            WHERE existing.user_id       = auth.uid()
              AND existing.department_id = department_council_members.department_id
              AND existing.post          IN ('dr', 'adr')
              AND existing.can_manage_members = true
        )
    );

-- ─────────────────────────────────────────────────────────────────────────────
-- 6. Migrate existing data from user_roles into department_council_members
--    Existing class_dr rows: post = 'dr', department derived from profile
--    Existing class_rep rows (year > 1): post = 'cr', class_id preserved
--    Existing sports_secretary rows: post = 'sports_secretary'
-- ─────────────────────────────────────────────────────────────────────────────
DO $$
BEGIN
    -- 6a. Migrate class_dr → post='dr' scoped to the user's department
    INSERT INTO public.department_council_members
        (department_id, user_id, post, class_id, can_post, can_manage_members, granted_by)
    SELECT
        p.department_id,
        ur.user_id,
        'dr',
        NULL,
        true,
        true,
        NULL
    FROM public.user_roles ur
    JOIN public.profiles p ON p.id = ur.user_id
    WHERE ur.role = 'class_dr'
      AND p.department_id IS NOT NULL
    ON CONFLICT (department_id, user_id, post) DO NOTHING;

    -- 6b. Migrate non-first-year class_rep → post='cr' with class_id
    INSERT INTO public.department_council_members
        (department_id, user_id, post, class_id, can_post, can_manage_members, granted_by)
    SELECT
        p.department_id,
        ur.user_id,
        'cr',
        ur.scope_id,  -- scope_id = class_id on old class_rep rows
        true,
        false,
        NULL
    FROM public.user_roles ur
    JOIN public.profiles p ON p.id = ur.user_id
    WHERE ur.role = 'class_rep'
      AND p.year > 1
      AND p.department_id IS NOT NULL
      AND ur.scope_id IS NOT NULL
    ON CONFLICT (department_id, user_id, post) DO NOTHING;

    -- 6c. Migrate sports_secretary → post='sports_secretary' scoped to user's department
    INSERT INTO public.department_council_members
        (department_id, user_id, post, class_id, can_post, can_manage_members, granted_by)
    SELECT
        p.department_id,
        ur.user_id,
        'sports_secretary',
        NULL,
        true,
        false,
        NULL
    FROM public.user_roles ur
    JOIN public.profiles p ON p.id = ur.user_id
    WHERE ur.role = 'sports_secretary'
      AND p.department_id IS NOT NULL
    ON CONFLICT (department_id, user_id, post) DO NOTHING;

    RAISE NOTICE 'department_council_members: data migration complete';
END $$;

-- ─────────────────────────────────────────────────────────────────────────────
-- 7. Comment the deprecated app_role values
--    We keep them in the enum for backwards compatibility with existing rows in
--    user_roles and any older app versions still in use.
--    New code should read from department_council_members instead.
-- ─────────────────────────────────────────────────────────────────────────────
COMMENT ON COLUMN public.user_roles.role IS
    'app_role enum. Values class_dr, class_rep (year>1), sports_secretary are DEPRECATED '
    'as of migration 20261206000001 — use department_council_members instead. '
    'class_rep for year=1 students is still active here (first-year CRs have no dept council).';
