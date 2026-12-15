-- Expand Student Council targeted posts to support multiple DR/ADR recipients.

ALTER TABLE public.posts
    ADD COLUMN IF NOT EXISTS audience_target_ids UUID[] NOT NULL DEFAULT '{}';

-- The previous policy references the column being retired. The old
-- validation trigger also requires a signed-in author during the backfill.
DROP TRIGGER IF EXISTS enforce_campus_post_audience ON public.posts;
DROP TRIGGER IF EXISTS zzz_enforce_campus_post_audience ON public.posts;
DROP POLICY IF EXISTS "Allow read approved posts or own or council" ON public.posts;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM information_schema.columns
        WHERE table_schema = 'public'
          AND table_name = 'posts'
          AND column_name = 'audience_target_id'
    ) THEN
        EXECUTE $migration$
            UPDATE public.posts
            SET audience_target_ids = ARRAY(
                SELECT DISTINCT target_id
                FROM unnest(
                    audience_target_ids || ARRAY[audience_target_id]
                ) AS target_id
            )
            WHERE audience_target_id IS NOT NULL
        $migration$;
    END IF;
END;
$$;

ALTER TABLE public.posts
    DROP CONSTRAINT IF EXISTS posts_audience_target_check,
    DROP CONSTRAINT IF EXISTS posts_audience_targets_check;

DROP INDEX IF EXISTS public.idx_posts_audience_target_status_created;

ALTER TABLE public.posts
    DROP COLUMN IF EXISTS audience_target_id,
    ADD CONSTRAINT posts_audience_targets_check
        CHECK (
            (audience = 'specific_dr' AND cardinality(audience_target_ids) > 0)
            OR (audience <> 'specific_dr' AND cardinality(audience_target_ids) = 0)
        );

CREATE INDEX IF NOT EXISTS idx_posts_audience_targets
    ON public.posts USING GIN (audience_target_ids)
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
       AND EXISTS (
           SELECT 1
           FROM unnest(NEW.audience_target_ids) AS target(user_id)
           WHERE NOT EXISTS (
               SELECT 1
               FROM public.department_council_members dcm
               WHERE dcm.user_id = target.user_id
                 AND lower(trim(dcm.post)) IN ('dr', 'adr')
           )
       ) THEN
        RAISE EXCEPTION 'Every selected audience member must be a current DR or ADR';
    END IF;

    RETURN NEW;
END;
$$;

-- Run after stamp_author so NEW.author_role reflects the selected Post as role.
CREATE TRIGGER zzz_enforce_campus_post_audience
    BEFORE INSERT OR UPDATE ON public.posts
    FOR EACH ROW
    EXECUTE FUNCTION public.enforce_campus_post_audience();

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
                WHEN 'specific_dr' THEN auth.uid() = ANY(audience_target_ids)
                    AND EXISTS (
                        SELECT 1 FROM public.department_council_members dcm
                        WHERE dcm.user_id = auth.uid()
                          AND lower(trim(dcm.post)) IN ('dr', 'adr')
                    )
                ELSE false
            END
        )
    );
