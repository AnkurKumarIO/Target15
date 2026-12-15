-- Let Student Council target campus announcements to one DR/ADR.

ALTER TABLE public.posts
    ADD COLUMN IF NOT EXISTS audience_target_id UUID;

ALTER TABLE public.posts
    DROP CONSTRAINT IF EXISTS posts_audience_check,
    ADD CONSTRAINT posts_audience_check
        CHECK (audience IN (
            'everyone',
            'year_1',
            'year_2',
            'year_3',
            'department_council',
            'specific_dr'
        )),
    DROP CONSTRAINT IF EXISTS posts_audience_target_check,
    ADD CONSTRAINT posts_audience_target_check
        CHECK (
            (audience = 'specific_dr' AND audience_target_id IS NOT NULL)
            OR (audience <> 'specific_dr' AND audience_target_id IS NULL)
        );

CREATE INDEX IF NOT EXISTS idx_posts_audience_target_status_created
    ON public.posts(audience_target_id, status, created_at DESC)
    WHERE audience = 'specific_dr';

CREATE OR REPLACE FUNCTION public.enforce_campus_post_audience()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
BEGIN
    IF NEW.audience <> 'everyone'
       AND (
           NOT public.has_role(auth.uid(), 'council_member'::app_role)
           OR NEW.author_role IS DISTINCT FROM 'Council Member'
       ) THEN
        RAISE EXCEPTION 'Select Council Member to target campus post audiences';
    END IF;

    IF NEW.audience = 'specific_dr'
       AND NOT EXISTS (
           SELECT 1
           FROM public.department_council_members dcm
           WHERE dcm.user_id = NEW.audience_target_id
             AND lower(trim(dcm.post)) IN ('dr', 'adr')
       ) THEN
        RAISE EXCEPTION 'The selected audience member is not a current DR or ADR';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS enforce_campus_post_audience ON public.posts;
DROP TRIGGER IF EXISTS zzz_enforce_campus_post_audience ON public.posts;
-- Run after stamp_author so NEW.author_role reflects the selected Post as role.
CREATE TRIGGER zzz_enforce_campus_post_audience
    BEFORE INSERT OR UPDATE ON public.posts
    FOR EACH ROW
    EXECUTE FUNCTION public.enforce_campus_post_audience();

DROP POLICY IF EXISTS "Allow read approved posts or own or council" ON public.posts;
CREATE POLICY "Allow read approved posts or own or council"
    ON public.posts FOR SELECT
    TO authenticated
    USING (
        author_id = auth.uid()
        OR public.is_council_member(auth.uid())
        OR (
            status = 'approved'
            AND CASE audience
                WHEN 'everyone' THEN true
                WHEN 'year_1' THEN EXISTS (
                    SELECT 1 FROM public.profiles p
                    WHERE p.id = auth.uid() AND p.year = 1
                )
                WHEN 'year_2' THEN EXISTS (
                    SELECT 1 FROM public.profiles p
                    WHERE p.id = auth.uid() AND p.year = 2
                )
                WHEN 'year_3' THEN EXISTS (
                    SELECT 1 FROM public.profiles p
                    WHERE p.id = auth.uid() AND p.year = 3
                )
                WHEN 'department_council' THEN EXISTS (
                    SELECT 1 FROM public.department_council_members dcm
                    WHERE dcm.user_id = auth.uid()
                      AND lower(trim(dcm.post)) IN ('dr', 'adr')
                )
                WHEN 'specific_dr' THEN audience_target_id = auth.uid()
                    AND EXISTS (
                        SELECT 1 FROM public.department_council_members dcm
                        WHERE dcm.user_id = auth.uid()
                          AND lower(trim(dcm.post)) IN ('dr', 'adr')
                    )
                ELSE false
            END
        )
    );
