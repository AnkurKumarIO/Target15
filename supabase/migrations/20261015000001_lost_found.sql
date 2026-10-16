-- Persist Lost & Found posts, interactions, and user notifications.

CREATE TABLE IF NOT EXISTS public.lost_found_posts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    user_name TEXT NOT NULL,
    type TEXT NOT NULL CHECK (type IN ('lost', 'found')),
    title TEXT NOT NULL CHECK (length(trim(title)) BETWEEN 1 AND 70),
    description TEXT NOT NULL CHECK (length(trim(description)) BETWEEN 1 AND 500),
    category TEXT NOT NULL,
    location TEXT NOT NULL,
    image_urls TEXT[] NOT NULL DEFAULT '{}',
    status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'resolved')),
    matched_post_id UUID REFERENCES public.lost_found_posts(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.lost_found_post_likes (
    post_id UUID NOT NULL REFERENCES public.lost_found_posts(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (post_id, user_id)
);

CREATE TABLE IF NOT EXISTS public.lost_found_post_comments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    post_id UUID NOT NULL REFERENCES public.lost_found_posts(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    user_name TEXT NOT NULL,
    text TEXT NOT NULL CHECK (length(trim(text)) BETWEEN 1 AND 500),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.lost_found_notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    post_id UUID REFERENCES public.lost_found_posts(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    body TEXT NOT NULL,
    type TEXT NOT NULL CHECK (type = 'match'),
    read_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_lost_found_posts_feed
    ON public.lost_found_posts (created_at DESC) WHERE status = 'open';
CREATE INDEX IF NOT EXISTS idx_lost_found_posts_owner
    ON public.lost_found_posts (user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_lost_found_comments_post
    ON public.lost_found_post_comments (post_id, created_at);
CREATE INDEX IF NOT EXISTS idx_lost_found_notifications_owner
    ON public.lost_found_notifications (user_id, created_at DESC);

ALTER TABLE public.lost_found_posts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.lost_found_post_likes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.lost_found_post_comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.lost_found_notifications ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Authenticated users can read lost found posts"
    ON public.lost_found_posts FOR SELECT TO authenticated USING (true);
CREATE POLICY "Users can create their own lost found posts"
    ON public.lost_found_posts FOR INSERT TO authenticated
    WITH CHECK (user_id = auth.uid());
CREATE POLICY "Users can update their own lost found posts"
    ON public.lost_found_posts FOR UPDATE TO authenticated
    USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "Users can delete their own lost found posts"
    ON public.lost_found_posts FOR DELETE TO authenticated
    USING (user_id = auth.uid());

CREATE POLICY "Authenticated users can read lost found likes"
    ON public.lost_found_post_likes FOR SELECT TO authenticated USING (true);
CREATE POLICY "Users can like posts as themselves"
    ON public.lost_found_post_likes FOR INSERT TO authenticated
    WITH CHECK (user_id = auth.uid());
CREATE POLICY "Users can remove their own likes"
    ON public.lost_found_post_likes FOR DELETE TO authenticated
    USING (user_id = auth.uid());

CREATE POLICY "Authenticated users can read lost found comments"
    ON public.lost_found_post_comments FOR SELECT TO authenticated USING (true);
CREATE POLICY "Users can comment as themselves"
    ON public.lost_found_post_comments FOR INSERT TO authenticated
    WITH CHECK (user_id = auth.uid());
CREATE POLICY "Users can delete their own comments"
    ON public.lost_found_post_comments FOR DELETE TO authenticated
    USING (user_id = auth.uid());

CREATE POLICY "Users can read their own lost found notifications"
    ON public.lost_found_notifications FOR SELECT TO authenticated
    USING (user_id = auth.uid());
CREATE POLICY "Users can mark their own notifications read"
    ON public.lost_found_notifications FOR UPDATE TO authenticated
    USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE OR REPLACE FUNCTION public.notify_lost_found_match(
    p_new_post_id UUID,
    p_matched_post_id UUID
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    new_owner UUID;
    new_title TEXT;
    new_type TEXT;
    matched_owner UUID;
    matched_title TEXT;
    matched_type TEXT;
    lost_owner UUID;
    lost_post_id UUID;
BEGIN
    SELECT user_id, title, type INTO new_owner, new_title, new_type
    FROM public.lost_found_posts
    WHERE id = p_new_post_id AND status = 'open';
    SELECT user_id, title, type INTO matched_owner, matched_title, matched_type
    FROM public.lost_found_posts
    WHERE id = p_matched_post_id AND status = 'open';

    IF new_owner IS DISTINCT FROM auth.uid()
       OR matched_owner IS NULL
       OR matched_owner = new_owner
       OR new_type = matched_type THEN
        RAISE EXCEPTION 'Invalid Lost & Found match';
    END IF;

    UPDATE public.lost_found_posts
        SET matched_post_id = p_matched_post_id
        WHERE id = p_new_post_id;
    UPDATE public.lost_found_posts
        SET matched_post_id = p_new_post_id
        WHERE id = p_matched_post_id;

    IF new_type = 'lost' THEN
        lost_owner := new_owner;
        lost_post_id := p_new_post_id;
    ELSE
        lost_owner := matched_owner;
        lost_post_id := p_matched_post_id;
    END IF;

    INSERT INTO public.lost_found_notifications (user_id, post_id, title, body, type)
    VALUES (lost_owner, lost_post_id, 'Your item was found',
            'Your item was found', 'match');
END;
$$;

REVOKE ALL ON FUNCTION public.notify_lost_found_match(UUID, UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.notify_lost_found_match(UUID, UUID) TO authenticated;

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'lost-found-images',
    'lost-found-images',
    true,
    10485760,
    ARRAY['image/jpeg', 'image/png', 'image/webp', 'image/heic']
)
ON CONFLICT (id) DO UPDATE SET
    public = EXCLUDED.public,
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

CREATE POLICY "Users can upload their own lost found images"
    ON storage.objects FOR INSERT TO authenticated
    WITH CHECK (
        bucket_id = 'lost-found-images'
        AND (storage.foldername(name))[1] = auth.uid()::text
    );
CREATE POLICY "Users can delete their own lost found images"
    ON storage.objects FOR DELETE TO authenticated
    USING (
        bucket_id = 'lost-found-images'
        AND (storage.foldername(name))[1] = auth.uid()::text
    );