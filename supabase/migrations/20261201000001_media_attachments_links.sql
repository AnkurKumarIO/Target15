-- 20261201000001_media_attachments_links.sql
-- Adds rich media, file attachments, external links, and club cover branding across
-- Main Page posts, Communities (Class, Dept, TNP, Sports, Intramural, Clubs), and Clubs.

-- 1. Club cover banner support + allow club heads/admins to update club branding
ALTER TABLE public.clubs
    ADD COLUMN IF NOT EXISTS cover_url TEXT;

DO $$ BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'public'
          AND tablename = 'clubs'
          AND policyname = 'Club heads and admins can update club branding'
    ) THEN
        CREATE POLICY "Club heads and admins can update club branding"
            ON public.clubs FOR UPDATE TO authenticated
            USING (
                public.is_admin(auth.uid())
                OR EXISTS (
                    SELECT 1 FROM public.club_members cm
                    WHERE cm.club_id = clubs.id
                      AND cm.user_id = auth.uid()
                      AND cm.role = 'head'
                )
            )
            WITH CHECK (
                public.is_admin(auth.uid())
                OR EXISTS (
                    SELECT 1 FROM public.club_members cm
                    WHERE cm.club_id = clubs.id
                      AND cm.user_id = auth.uid()
                      AND cm.role = 'head'
                )
            );
    END IF;
END $$;

-- 2. Add attachments and links JSONB arrays to group_posts and posts
-- attachments item shape: {"name": "...", "url": "...", "mime_type": "...", "size_bytes": 12345}
-- links item shape:       {"label": "...", "url": "https://..."}
ALTER TABLE public.group_posts
    ADD COLUMN IF NOT EXISTS attachments JSONB NOT NULL DEFAULT '[]'::jsonb,
    ADD COLUMN IF NOT EXISTS links JSONB NOT NULL DEFAULT '[]'::jsonb;

ALTER TABLE public.posts
    ADD COLUMN IF NOT EXISTS attachments JSONB NOT NULL DEFAULT '[]'::jsonb,
    ADD COLUMN IF NOT EXISTS links JSONB NOT NULL DEFAULT '[]'::jsonb;

-- 3. Ensure 'posters' storage bucket exists for Main Page event/notice posters
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'posters',
    'posters',
    true,
    10485760,
    ARRAY['image/jpeg', 'image/png', 'image/webp', 'image/gif']
)
ON CONFLICT (id) DO UPDATE SET
    public = EXCLUDED.public,
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

DO $$ BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'storage'
          AND tablename = 'objects'
          AND policyname = 'Anyone can read posters'
    ) THEN
        CREATE POLICY "Anyone can read posters"
            ON storage.objects FOR SELECT TO public
            USING (bucket_id = 'posters');
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'storage'
          AND tablename = 'objects'
          AND policyname = 'Authenticated users can upload posters'
    ) THEN
        CREATE POLICY "Authenticated users can upload posters"
            ON storage.objects FOR INSERT TO authenticated
            WITH CHECK (bucket_id = 'posters');
    END IF;
END $$;

-- 4. Expand 'communities' bucket to allow club banners/logos, images, and PDFs/docs (15 MB)
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'communities',
    'communities',
    true,
    15728640,
    ARRAY[
        'image/jpeg',
        'image/png',
        'image/webp',
        'image/gif',
        'application/pdf',
        'text/plain',
        'text/csv',
        'application/msword',
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'application/vnd.ms-excel',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        'application/vnd.ms-powerpoint',
        'application/vnd.openxmlformats-officedocument.presentationml.presentation',
        'application/zip'
    ]
)
ON CONFLICT (id) DO UPDATE SET
    public = EXCLUDED.public,
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

-- 5. Dedicated 'attachments' bucket for general class/campus documents
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'attachments',
    'attachments',
    true,
    15728640,
    ARRAY[
        'image/jpeg',
        'image/png',
        'image/webp',
        'image/gif',
        'application/pdf',
        'text/plain',
        'text/csv',
        'application/msword',
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'application/vnd.ms-excel',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        'application/vnd.ms-powerpoint',
        'application/vnd.openxmlformats-officedocument.presentationml.presentation',
        'application/zip'
    ]
)
ON CONFLICT (id) DO UPDATE SET
    public = EXCLUDED.public,
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

DO $$ BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'storage'
          AND tablename = 'objects'
          AND policyname = 'Anyone can read attachments'
    ) THEN
        CREATE POLICY "Anyone can read attachments"
            ON storage.objects FOR SELECT TO public
            USING (bucket_id = 'attachments');
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'storage'
          AND tablename = 'objects'
          AND policyname = 'Authenticated users can upload attachments'
    ) THEN
        CREATE POLICY "Authenticated users can upload attachments"
            ON storage.objects FOR INSERT TO authenticated
            WITH CHECK (bucket_id = 'attachments');
    END IF;
END $$;
