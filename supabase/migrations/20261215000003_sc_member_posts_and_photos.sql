-- 20261215000003_sc_member_posts_and_photos.sql
-- Adds profile picture support (`photo_url`), RLS policies, exclusive SC storage
-- bucket (`sc_avatars`), and automatic photo-upload inbox notifications for
-- Student Council members (used in upcoming SC directory and complaint portal).
-- Idempotent: safe to run multiple times.

-- 1. Add photo_url column to user_roles (exclusive to council_member rows)
ALTER TABLE public.user_roles
    ADD COLUMN IF NOT EXISTS photo_url TEXT;

COMMENT ON COLUMN public.user_roles.photo_url IS
    'Public URL of the Student Council member profile picture (stored in sc_avatars bucket).';

-- Ensure user_roles emits realtime updates when SC post/photo changes
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime' AND NOT puballtables)
       AND NOT EXISTS (
           SELECT 1 FROM pg_publication_tables
           WHERE pubname = 'supabase_realtime'
             AND schemaname = 'public'
             AND tablename = 'user_roles'
       ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.user_roles;
    END IF;
END $$;

-- 2. RLS policies for reading & managing Student Council roster on user_roles
-- Authenticated users can read Student Council members (posts + profile pics).
DROP POLICY IF EXISTS "Authenticated users can read Student Council roster" ON public.user_roles;
CREATE POLICY "Authenticated users can read Student Council roster"
    ON public.user_roles FOR SELECT
    TO authenticated
    USING (role = 'council_member'::app_role);

-- Existing SC members can appoint, update posts/photos, and remove SC members,
-- strictly scoped to role = 'council_member' (cannot touch admin or other roles).
DROP POLICY IF EXISTS "SC members can manage council_member roles" ON public.user_roles;
CREATE POLICY "SC members can manage council_member roles"
    ON public.user_roles FOR ALL
    TO authenticated
    USING (
        public.is_council_member(auth.uid())
        AND role = 'council_member'::app_role
    )
    WITH CHECK (
        public.is_council_member(auth.uid())
        AND role = 'council_member'::app_role
    );

-- 3. Exclusive storage bucket for Student Council profile pictures
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'sc_avatars',
    'sc_avatars',
    true,
    5242880, -- 5 MB
    ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO UPDATE SET
    public = EXCLUDED.public,
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

DROP POLICY IF EXISTS "Anyone can read SC avatars" ON storage.objects;
CREATE POLICY "Anyone can read SC avatars"
    ON storage.objects FOR SELECT
    TO public
    USING (bucket_id = 'sc_avatars');

DROP POLICY IF EXISTS "Only SC members can upload SC avatars" ON storage.objects;
CREATE POLICY "Only SC members can upload SC avatars"
    ON storage.objects FOR INSERT
    TO authenticated
    WITH CHECK (
        bucket_id = 'sc_avatars'
        AND public.is_council_member(auth.uid())
    );

DROP POLICY IF EXISTS "Only SC members can update SC avatars" ON storage.objects;
CREATE POLICY "Only SC members can update SC avatars"
    ON storage.objects FOR UPDATE
    TO authenticated
    USING (
        bucket_id = 'sc_avatars'
        AND public.is_council_member(auth.uid())
    )
    WITH CHECK (
        bucket_id = 'sc_avatars'
        AND public.is_council_member(auth.uid())
    );

DROP POLICY IF EXISTS "Only SC members can delete SC avatars" ON storage.objects;
CREATE POLICY "Only SC members can delete SC avatars"
    ON storage.objects FOR DELETE
    TO authenticated
    USING (
        bucket_id = 'sc_avatars'
        AND public.is_council_member(auth.uid())
    );

-- 4. Notify newly appointed SC members to upload their profile picture,
--    and mark the prompt as read once their photo_url is saved.
CREATE OR REPLACE FUNCTION public.notify_sc_member_photo_upload()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    post_label TEXT;
BEGIN
    IF NEW.role <> 'council_member'::app_role THEN
        RETURN NEW;
    END IF;

    IF TG_OP = 'INSERT' THEN
        IF NULLIF(TRIM(COALESCE(NEW.photo_url, '')), '') IS NULL
           AND EXISTS (SELECT 1 FROM public.profiles WHERE id = NEW.user_id) THEN
            post_label := NULLIF(TRIM(COALESCE(NEW.portfolio, '')), '');
            INSERT INTO public.notifications (
                user_id,
                title,
                body,
                type,
                target_route,
                event_key
            )
            VALUES (
                NEW.user_id,
                'Upload Your Student Council Photo',
                CASE
                    WHEN post_label IS NOT NULL THEN
                        'You have been appointed as ' || post_label || ' in the Student Council. Open the Student Council dashboard to upload your profile picture.'
                    ELSE
                        'You have been appointed to the Student Council. Open the Student Council dashboard to upload your profile picture.'
                END,
                'general',
                '/council/dashboard',
                'sc_photo_prompt:' || NEW.id
            )
            ON CONFLICT (user_id, event_key) DO NOTHING;
        END IF;
    ELSIF TG_OP = 'UPDATE' THEN
        IF NULLIF(TRIM(COALESCE(NEW.photo_url, '')), '') IS NOT NULL THEN
            UPDATE public.notifications
               SET is_read = true
             WHERE user_id = NEW.user_id
               AND event_key = 'sc_photo_prompt:' || NEW.id
               AND NOT is_read;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS tr_sc_member_photo_prompt ON public.user_roles;
CREATE TRIGGER tr_sc_member_photo_prompt
    AFTER INSERT OR UPDATE OF photo_url ON public.user_roles
    FOR EACH ROW
    EXECUTE FUNCTION public.notify_sc_member_photo_upload();

-- Backfill inbox reminder for existing SC members who have not uploaded a photo yet.
INSERT INTO public.notifications (user_id, title, body, type, target_route, event_key)
SELECT
    ur.user_id,
    'Upload Your Student Council Photo',
    CASE
        WHEN NULLIF(TRIM(COALESCE(ur.portfolio, '')), '') IS NOT NULL THEN
            'You are listed as ' || TRIM(ur.portfolio) || ' in the Student Council. Open the Student Council dashboard to upload your profile picture.'
        ELSE
            'You are a Student Council member. Open the Student Council dashboard to upload your profile picture.'
    END,
    'general',
    '/council/dashboard',
    'sc_photo_prompt:' || ur.id
FROM public.user_roles ur
JOIN public.profiles p ON p.id = ur.user_id
WHERE ur.role = 'council_member'::app_role
  AND NULLIF(TRIM(COALESCE(ur.photo_url, '')), '') IS NULL
ON CONFLICT (user_id, event_key) DO NOTHING;
