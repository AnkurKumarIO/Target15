-- Allow Student Council to target campus posts to one audience at a time.

ALTER TABLE public.posts
    ADD COLUMN audience TEXT NOT NULL DEFAULT 'everyone'
    CHECK (audience IN ('everyone', 'year_1', 'year_2', 'year_3', 'department_council'));

CREATE INDEX IF NOT EXISTS idx_posts_audience_status_created
    ON public.posts(audience, status, created_at DESC);

CREATE OR REPLACE FUNCTION public.enforce_campus_post_audience()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
BEGIN
    IF NEW.audience <> 'everyone'
       AND NOT public.has_role(auth.uid(), 'council_member'::app_role) THEN
        RAISE EXCEPTION 'Only Student Council members can target campus post audiences';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER enforce_campus_post_audience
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
                ELSE false
            END
        )
    );
