-- 20261018000001_campus_notifications.sql
-- Unified campus notifications schema with automated triggers for post approvals/rejections and event edits.

CREATE TABLE IF NOT EXISTS public.notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    body TEXT NOT NULL,
    type TEXT NOT NULL, -- 'post_approved', 'post_rejected', 'event_updated', 'lost_found_match', 'general'
    target_route TEXT,  -- e.g. '/post/123' or '/my-posts' or '/lost-found'
    is_read BOOLEAN NOT NULL DEFAULT false,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_notifications_user_created 
    ON public.notifications(user_id, created_at DESC);

ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can read their own notifications"
    ON public.notifications FOR SELECT TO authenticated
    USING (auth.uid() = user_id);

CREATE POLICY "Users can update their own notifications"
    ON public.notifications FOR UPDATE TO authenticated
    USING (auth.uid() = user_id);

-- Trigger: When a campus post status changes to 'approved' or 'rejected', notify the author automatically.
CREATE OR REPLACE FUNCTION public.handle_post_status_notification()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF OLD.status = 'pending' AND NEW.status = 'approved' THEN
        INSERT INTO public.notifications (user_id, title, body, type, target_route)
        VALUES (
            NEW.author_id,
            'Post Approved 🎉',
            'Your post "' || NEW.title || '" has been approved by the Student Council and is now live on the campus feed.',
            'post_approved',
            '/post/' || NEW.id
        );
    ELSIF OLD.status = 'pending' AND NEW.status = 'rejected' THEN
        INSERT INTO public.notifications (user_id, title, body, type, target_route)
        VALUES (
            NEW.author_id,
            'Post Needs Changes ⚠️',
            COALESCE('Council feedback: ' || NEW.rejection_reason, 'Your submission "' || NEW.title || '" was not approved. Tap to edit and resubmit.'),
            'post_rejected',
            '/my-posts'
        );
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS tr_post_status_notification ON public.posts;
CREATE TRIGGER tr_post_status_notification
    AFTER UPDATE OF status ON public.posts
    FOR EACH ROW
    WHEN (OLD.status IS DISTINCT FROM NEW.status)
    EXECUTE FUNCTION public.handle_post_status_notification();

