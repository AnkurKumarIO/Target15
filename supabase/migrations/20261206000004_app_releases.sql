-- 20261206000004_app_releases.sql
-- APK release metadata table for in-app self-update system.
-- When a new APK is built and uploaded to Supabase Storage, an admin
-- inserts a row here. The app checks this table on every launch and
-- prompts users to download if a newer version exists.

CREATE TABLE IF NOT EXISTS public.app_releases (
    id            UUID        PRIMARY KEY DEFAULT gen_random_uuid(),

    -- Integer version code (matches versionCode in pubspec.yaml, e.g. 2).
    -- The app compares this against its own compiled versionCode.
    version_code  INT         NOT NULL,

    -- Human-readable version string (e.g. '1.0.1'). Shown in the dialog.
    version_name  TEXT        NOT NULL,

    -- Public URL to the APK in Supabase Storage (app-releases bucket).
    apk_url       TEXT        NOT NULL,

    -- What changed. Shown in the update dialog so students know what's new.
    release_notes TEXT        NOT NULL DEFAULT '',

    -- If true, the app blocks access entirely until the update is installed.
    -- Use for critical security fixes or breaking DB schema changes.
    is_mandatory  BOOLEAN     NOT NULL DEFAULT false,

    created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Index so the app can quickly fetch just the latest release
CREATE INDEX IF NOT EXISTS idx_app_releases_version_code
    ON public.app_releases(version_code DESC);

-- Enable RLS
ALTER TABLE public.app_releases ENABLE ROW LEVEL SECURITY;

-- All authenticated users can read releases
CREATE POLICY "Authenticated users can read app releases"
    ON public.app_releases FOR SELECT
    TO authenticated
    USING (true);

-- Only admins can insert / update / delete releases
CREATE POLICY "Only admin can manage app releases"
    ON public.app_releases FOR ALL
    TO authenticated
    USING (public.is_admin(auth.uid()))
    WITH CHECK (public.is_admin(auth.uid()));

-- ── Storage bucket for APK files ──────────────────────────────────────────────
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'app-releases',
    'app-releases',
    true,          -- public: the download URL must work without auth
    104857600,     -- 100 MB limit per file
    ARRAY['application/vnd.android.package-archive', 'application/octet-stream']
)
ON CONFLICT (id) DO UPDATE SET
    public             = EXCLUDED.public,
    file_size_limit    = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

-- Storage RLS: anyone can download APKs (public bucket)
DO $$ BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'storage' AND tablename = 'objects'
          AND policyname = 'Anyone can download APKs'
    ) THEN
        CREATE POLICY "Anyone can download APKs"
            ON storage.objects FOR SELECT TO public
            USING (bucket_id = 'app-releases');
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_policies
        WHERE schemaname = 'storage' AND tablename = 'objects'
          AND policyname = 'Only admin can upload APKs'
    ) THEN
        CREATE POLICY "Only admin can upload APKs"
            ON storage.objects FOR INSERT TO authenticated
            WITH CHECK (
                bucket_id = 'app-releases'
                AND public.is_admin(auth.uid())
            );
    END IF;
END $$;
