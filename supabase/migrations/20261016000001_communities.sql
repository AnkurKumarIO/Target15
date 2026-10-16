-- 20261016000001_communities.sql
-- Communities: group posts (class, department, TNP, sports, clubs), club follows.
-- Depends on: core_schema (clubs, club_members, user_roles, profiles, classes, departments)

-- 1. Group-type enum
CREATE TYPE group_type AS ENUM (
    'club',
    'class',
    'department',
    'tnp',
    'sports',
    'intramural'
);

-- 2. Club follows (follow / unfollow)
CREATE TABLE IF NOT EXISTS public.club_follows (
    club_id  UUID NOT NULL REFERENCES public.clubs(id) ON DELETE CASCADE,
    user_id  UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (club_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_club_follows_user  ON public.club_follows(user_id);
CREATE INDEX IF NOT EXISTS idx_club_follows_club  ON public.club_follows(club_id);

-- 3. Group posts
CREATE TABLE IF NOT EXISTS public.group_posts (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    author_id   UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    group_type  group_type NOT NULL,
    club_id        UUID REFERENCES public.clubs(id) ON DELETE CASCADE,
    class_id       UUID REFERENCES public.classes(id) ON DELETE CASCADE,
    department_id  UUID REFERENCES public.departments(id) ON DELETE CASCADE,
    title       TEXT,
    body        TEXT NOT NULL CHECK (length(trim(body)) BETWEEN 1 AND 2000),
    image_urls  TEXT[] NOT NULL DEFAULT '{}',
    is_approved BOOLEAN NOT NULL DEFAULT false,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_group_posts_club       ON public.group_posts(club_id, created_at DESC)        WHERE group_type = 'club';
CREATE INDEX IF NOT EXISTS idx_group_posts_class      ON public.group_posts(class_id, created_at DESC)       WHERE group_type = 'class';
CREATE INDEX IF NOT EXISTS idx_group_posts_dept       ON public.group_posts(department_id, created_at DESC)  WHERE group_type = 'department';
CREATE INDEX IF NOT EXISTS idx_group_posts_tnp        ON public.group_posts(created_at DESC)                 WHERE group_type = 'tnp';
CREATE INDEX IF NOT EXISTS idx_group_posts_sports     ON public.group_posts(created_at DESC)                 WHERE group_type = 'sports';
CREATE INDEX IF NOT EXISTS idx_group_posts_intramural ON public.group_posts(created_at DESC)                 WHERE group_type = 'intramural';
CREATE INDEX IF NOT EXISTS idx_group_posts_author     ON public.group_posts(author_id, created_at DESC);

-- 4. Enable RLS
ALTER TABLE public.club_follows  ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.group_posts   ENABLE ROW LEVEL SECURITY;

-- 5. RLS: club_follows
CREATE POLICY "Authenticated users can view club follows"
    ON public.club_follows FOR SELECT TO authenticated USING (true);

CREATE POLICY "Users can follow clubs as themselves"
    ON public.club_follows FOR INSERT TO authenticated
    WITH CHECK (user_id = auth.uid());

CREATE POLICY "Users can unfollow their own follows"
    ON public.club_follows FOR DELETE TO authenticated
    USING (user_id = auth.uid());

-- 6. RLS: group_posts SELECT
CREATE POLICY "Club posts readable by authenticated"
    ON public.group_posts FOR SELECT TO authenticated
    USING (group_type = 'club' AND is_approved = true);

CREATE POLICY "Class posts visible to class members only"
    ON public.group_posts FOR SELECT TO authenticated
    USING (
        group_type = 'class'
        AND class_id IS NOT NULL
        AND EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = auth.uid()
              AND p.class_id = group_posts.class_id
        )
    );

CREATE POLICY "Department posts visible to department members"
    ON public.group_posts FOR SELECT TO authenticated
    USING (
        group_type = 'department'
        AND department_id IS NOT NULL
        AND EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = auth.uid()
              AND p.department_id = group_posts.department_id
        )
    );

CREATE POLICY "TNP posts readable by authenticated"
    ON public.group_posts FOR SELECT TO authenticated
    USING (group_type = 'tnp');

CREATE POLICY "Sports posts readable by authenticated"
    ON public.group_posts FOR SELECT TO authenticated
    USING (group_type = 'sports');

CREATE POLICY "Intramural posts visible to first years"
    ON public.group_posts FOR SELECT TO authenticated
    USING (
        group_type = 'intramural'
        AND EXISTS (
            SELECT 1 FROM public.profiles p
            WHERE p.id = auth.uid()
              AND p.year = 1
        )
    );

-- 7. RLS: group_posts INSERT
CREATE POLICY "Club heads can post to their club"
    ON public.group_posts FOR INSERT TO authenticated
    WITH CHECK (
        group_type = 'club'
        AND author_id = auth.uid()
        AND club_id IS NOT NULL
        AND (
            public.is_admin(auth.uid())
            OR EXISTS (
                SELECT 1 FROM public.club_members cm
                WHERE cm.club_id = group_posts.club_id
                  AND cm.user_id = auth.uid()
                  AND cm.role IN ('head', 'core_member')
            )
        )
    );

CREATE POLICY "Class reps can post class announcements"
    ON public.group_posts FOR INSERT TO authenticated
    WITH CHECK (
        group_type = 'class'
        AND author_id = auth.uid()
        AND class_id IS NOT NULL
        AND (
            public.is_admin(auth.uid())
            OR public.is_class_rep_of(auth.uid(), class_id)
        )
    );

CREATE POLICY "Council can post department news"
    ON public.group_posts FOR INSERT TO authenticated
    WITH CHECK (
        group_type = 'department'
        AND author_id = auth.uid()
        AND (
            public.is_admin(auth.uid())
            OR public.is_council_member(auth.uid())
        )
    );

CREATE POLICY "Authorised users can post TNP notices"
    ON public.group_posts FOR INSERT TO authenticated
    WITH CHECK (
        group_type = 'tnp'
        AND author_id = auth.uid()
        AND (
            public.is_admin(auth.uid())
            OR public.is_council_member(auth.uid())
        )
    );

CREATE POLICY "Sports secretary can post sports notices"
    ON public.group_posts FOR INSERT TO authenticated
    WITH CHECK (
        group_type IN ('sports', 'intramural')
        AND author_id = auth.uid()
        AND (
            public.is_admin(auth.uid())
            OR public.has_role(auth.uid(), 'sports_secretary'::app_role)
        )
    );

-- 8. RLS: group_posts DELETE
CREATE POLICY "Authors and admins can delete group posts"
    ON public.group_posts FOR DELETE TO authenticated
    USING (author_id = auth.uid() OR public.is_admin(auth.uid()));

-- 9. Helper: can current user post to a group?
CREATE OR REPLACE FUNCTION public.can_post_to_group(
    p_group_type  group_type,
    p_scope_id    UUID DEFAULT NULL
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
                SELECT 1 FROM public.club_members cm
                WHERE cm.club_id = p_scope_id
                  AND cm.user_id = auth.uid()
                  AND cm.role IN ('head', 'core_member')
            )
        WHEN 'class' THEN
            public.is_admin(auth.uid()) OR
            public.is_class_rep_of(auth.uid(), p_scope_id)
        WHEN 'department' THEN
            public.is_admin(auth.uid()) OR
            public.is_council_member(auth.uid())
        WHEN 'tnp' THEN
            public.is_admin(auth.uid()) OR
            public.is_council_member(auth.uid())
        WHEN 'sports' THEN
            public.is_admin(auth.uid()) OR
            public.has_role(auth.uid(), 'sports_secretary'::app_role)
        WHEN 'intramural' THEN
            public.is_admin(auth.uid()) OR
            public.has_role(auth.uid(), 'sports_secretary'::app_role)
        ELSE false
    END;
$$;

GRANT EXECUTE ON FUNCTION public.can_post_to_group(group_type, UUID) TO authenticated;

-- 10. Helper: approve a club post
CREATE OR REPLACE FUNCTION public.approve_club_post(p_post_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    UPDATE public.group_posts
    SET is_approved = true
    WHERE id = p_post_id
      AND group_type = 'club'
      AND (
            public.is_admin(auth.uid())
            OR EXISTS (
                SELECT 1 FROM public.club_members cm
                JOIN public.group_posts gp ON gp.club_id = cm.club_id
                WHERE gp.id = p_post_id
                  AND cm.user_id = auth.uid()
                  AND cm.role = 'head'
            )
      );
END;
$$;

GRANT EXECUTE ON FUNCTION public.approve_club_post(UUID) TO authenticated;

-- 11. Storage bucket for communities images
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'communities',
    'communities',
    true,
    5242880,
    ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO UPDATE SET
    public = EXCLUDED.public,
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

CREATE POLICY "Anyone can read community images"
    ON storage.objects FOR SELECT TO authenticated
    USING (bucket_id = 'communities');

CREATE POLICY "Authenticated users can upload community images"
    ON storage.objects FOR INSERT TO authenticated
    WITH CHECK (bucket_id = 'communities');
