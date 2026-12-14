-- 20261214000007_allow_delete_own_notifications.sql
-- Allows authenticated users to delete their own notifications (for swipe-to-delete,
-- multi-select delete, and clear-all notifications). Idempotent.

DROP POLICY IF EXISTS "Users can delete their own notifications" ON public.notifications;

CREATE POLICY "Users can delete their own notifications"
    ON public.notifications FOR DELETE TO authenticated
    USING (auth.uid() = user_id);
