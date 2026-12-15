-- One inbox entry per recipient and post. queue_inbox_push handles devices.
CREATE OR REPLACE FUNCTION public.notify_council_message()
RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
    message_key text := 'council_message:' || NEW.id;
    recipients uuid[] := '{}';
BEGIN
    IF TG_OP = 'UPDATE' AND NEW.status IS NOT DISTINCT FROM OLD.status
       AND NEW.audience = OLD.audience
       AND NEW.audience_target_ids = OLD.audience_target_ids THEN
        RETURN NEW;
    END IF;

    IF NEW.status = 'approved' AND NEW.author_role = 'Council Member'
       AND NEW.audience IN ('department_council', 'specific_dr') THEN
        recipients := ARRAY(
            SELECT DISTINCT d.user_id
            FROM public.department_council_members d
            WHERE lower(trim(d.post)) IN ('dr', 'adr')
              AND d.user_id <> NEW.author_id
              AND (NEW.audience = 'department_council'
                   OR d.user_id = ANY(NEW.audience_target_ids))
        );
    END IF;

    -- Removing the inbox row also cancels any queued, unsent push.
    IF TG_OP = 'UPDATE' AND OLD.audience IN ('department_council', 'specific_dr') THEN
        DELETE FROM public.notifications
        WHERE event_key = message_key AND NOT (user_id = ANY(recipients));
    END IF;

    INSERT INTO public.notifications(user_id, title, body, type, post_id, target_route, event_key)
    SELECT recipient, 'Student Council', 'You have a new Council message.',
           'general', NEW.id, '/post/' || NEW.id, message_key
    FROM unnest(recipients) AS r(recipient)
    ON CONFLICT (user_id, event_key) DO NOTHING;
    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.notify_council_message() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER notify_council_message
    AFTER INSERT OR UPDATE OF status, audience, audience_target_ids ON public.posts
    FOR EACH ROW EXECUTE FUNCTION public.notify_council_message();
