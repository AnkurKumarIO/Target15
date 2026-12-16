-- 20261216000001_message_read_receipts.sql
-- Tracks explicit per-user "Mark as read" receipts for:
--   1. public.posts (Student Council main feed posts & direct DR/ADR council messages)
--   2. public.group_posts (CR class announcements, DR department notices, TNP/Sports/Club notices)
--
-- Keeps full read-count aggregation server-side via SECURITY DEFINER RPCs so
-- 5,000+ student reads never inflate feed payloads, and normal students only
-- receive their own is_read boolean without exposing read counts to students.

-- ─────────────────────────────────────────────────────────────────────────────
-- 1. Tables
-- ─────────────────────────────────────────────────────────────────────────────
CREATE TABLE IF NOT EXISTS public.post_reads (
    post_id UUID        NOT NULL REFERENCES public.posts(id)    ON DELETE CASCADE,
    user_id UUID        NOT NULL DEFAULT auth.uid() REFERENCES public.profiles(id) ON DELETE CASCADE,
    read_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (post_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_post_reads_user    ON public.post_reads(user_id);
CREATE INDEX IF NOT EXISTS idx_post_reads_read_at ON public.post_reads(read_at);

CREATE TABLE IF NOT EXISTS public.group_post_reads (
    group_post_id UUID        NOT NULL REFERENCES public.group_posts(id) ON DELETE CASCADE,
    user_id       UUID        NOT NULL DEFAULT auth.uid() REFERENCES public.profiles(id) ON DELETE CASCADE,
    read_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (group_post_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_group_post_reads_user    ON public.group_post_reads(user_id);
CREATE INDEX IF NOT EXISTS idx_group_post_reads_read_at ON public.group_post_reads(read_at);

-- ─────────────────────────────────────────────────────────────────────────────
-- 2. Row Level Security
-- ─────────────────────────────────────────────────────────────────────────────
ALTER TABLE public.post_reads       ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.group_post_reads ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view own post_reads" ON public.post_reads;
CREATE POLICY "Users can view own post_reads"
    ON public.post_reads FOR SELECT TO authenticated
    USING (user_id = (SELECT auth.uid()));

DROP POLICY IF EXISTS "Users can mark visible approved posts as read" ON public.post_reads;
CREATE POLICY "Users can mark visible approved posts as read"
    ON public.post_reads FOR INSERT TO authenticated
    WITH CHECK (
        user_id = (SELECT auth.uid())
        AND EXISTS (
            SELECT 1
            FROM public.posts p
            WHERE p.id = post_id
              AND p.status = 'approved'
        )
    );

DROP POLICY IF EXISTS "Users can view own group_post_reads" ON public.group_post_reads;
CREATE POLICY "Users can view own group_post_reads"
    ON public.group_post_reads FOR SELECT TO authenticated
    USING (user_id = (SELECT auth.uid()));

DROP POLICY IF EXISTS "Users can mark visible group posts as read" ON public.group_post_reads;
CREATE POLICY "Users can mark visible group posts as read"
    ON public.group_post_reads FOR INSERT TO authenticated
    WITH CHECK (
        user_id = (SELECT auth.uid())
        AND EXISTS (
            SELECT 1
            FROM public.group_posts gp
            WHERE gp.id = group_post_id
        )
    );

-- ─────────────────────────────────────────────────────────────────────────────
-- 3. Compact Batch Read-Stats RPCs
-- ─────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.get_campus_post_read_stats(p_post_ids UUID[])
RETURNS TABLE (
    post_id    UUID,
    is_read    BOOLEAN,
    read_count BIGINT
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    WITH requested AS (
        SELECT DISTINCT unnest(COALESCE(p_post_ids, '{}'::UUID[])) AS id
    ),
    caller AS (
        SELECT auth.uid() AS uid
    )
    SELECT
        p.id AS post_id,
        EXISTS (
            SELECT 1
            FROM public.post_reads pr, caller c
            WHERE pr.post_id = p.id
              AND c.uid IS NOT NULL
              AND pr.user_id = c.uid
        ) AS is_read,
        CASE
            WHEN (SELECT uid FROM caller) IS NOT NULL AND (
                public.is_admin((SELECT uid FROM caller))
                OR public.is_council_member((SELECT uid FROM caller))
                OR p.author_id = (SELECT uid FROM caller)
            ) THEN (
                SELECT COUNT(*)::BIGINT
                FROM public.post_reads pr
                WHERE pr.post_id = p.id
            )
            ELSE 0::BIGINT
        END AS read_count
    FROM requested r
    JOIN public.posts p ON p.id = r.id;
$$;

CREATE OR REPLACE FUNCTION public.get_group_post_read_stats(p_post_ids UUID[])
RETURNS TABLE (
    post_id    UUID,
    is_read    BOOLEAN,
    read_count BIGINT
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    WITH requested AS (
        SELECT DISTINCT unnest(COALESCE(p_post_ids, '{}'::UUID[])) AS id
    ),
    caller AS (
        SELECT auth.uid() AS uid
    )
    SELECT
        gp.id AS post_id,
        EXISTS (
            SELECT 1
            FROM public.group_post_reads gpr, caller c
            WHERE gpr.group_post_id = gp.id
              AND c.uid IS NOT NULL
              AND gpr.user_id = c.uid
        ) AS is_read,
        CASE
            WHEN (SELECT uid FROM caller) IS NOT NULL AND (
                gp.author_id = (SELECT uid FROM caller)
                OR public.is_admin((SELECT uid FROM caller))
                OR (
                    gp.group_type = 'class'
                    AND gp.class_id IS NOT NULL
                    AND public.is_class_cr((SELECT uid FROM caller), gp.class_id)
                )
                OR (
                    gp.group_type = 'department'
                    AND gp.department_id IS NOT NULL
                    AND public.is_dept_council_member((SELECT uid FROM caller), gp.department_id)
                )
                OR (
                    gp.group_type = 'tnp'
                    AND gp.department_id IS NOT NULL
                    AND (
                        public.is_dept_tnp_rep((SELECT uid FROM caller), gp.department_id)
                        OR public.is_dept_council_lead((SELECT uid FROM caller), gp.department_id)
                    )
                )
                OR (
                    gp.group_type = 'sports'
                    AND gp.department_id IS NOT NULL
                    AND (
                        public.is_dept_sports_sec((SELECT uid FROM caller), gp.department_id)
                        OR public.is_dept_council_lead((SELECT uid FROM caller), gp.department_id)
                    )
                )
                OR (
                    gp.group_type = 'club'
                    AND gp.club_id IS NOT NULL
                    AND (
                        public.can_manage_club((SELECT uid FROM caller), gp.club_id)
                        OR EXISTS (
                            SELECT 1
                            FROM public.club_members cm
                            WHERE cm.club_id = gp.club_id
                              AND cm.user_id = (SELECT uid FROM caller)
                              AND (cm.can_post = true OR cm.role IN ('head', 'core_member'))
                        )
                    )
                )
            ) THEN (
                SELECT COUNT(*)::BIGINT
                FROM public.group_post_reads gpr
                WHERE gpr.group_post_id = gp.id
            )
            ELSE 0::BIGINT
        END AS read_count
    FROM requested r
    JOIN public.group_posts gp ON gp.id = r.id;
$$;

REVOKE ALL ON FUNCTION public.get_campus_post_read_stats(UUID[]) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_campus_post_read_stats(UUID[]) TO authenticated;

REVOKE ALL ON FUNCTION public.get_group_post_read_stats(UUID[]) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_group_post_read_stats(UUID[]) TO authenticated;

-- ─────────────────────────────────────────────────────────────────────────────
-- 4. Automatic 30-Day Read-Receipt Retention Cleanup
--    Keeps DB usage bounded to a rolling 30-day window without needing manual
--    maintenance. Runs both via pg_cron (when enabled) and an O(1)-guarded
--    statement trigger on new inserts.
-- ─────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.purge_expired_read_receipts()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_deleted_post_reads  INTEGER := 0;
    v_deleted_group_reads INTEGER := 0;
    v_cutoff              TIMESTAMPTZ := now() - interval '30 days';
BEGIN
    IF EXISTS (
        SELECT 1 FROM public.post_reads
        WHERE read_at < v_cutoff
        LIMIT 1
    ) THEN
        DELETE FROM public.post_reads
        WHERE read_at < v_cutoff;
        GET DIAGNOSTICS v_deleted_post_reads = ROW_COUNT;
    END IF;

    IF EXISTS (
        SELECT 1 FROM public.group_post_reads
        WHERE read_at < v_cutoff
        LIMIT 1
    ) THEN
        DELETE FROM public.group_post_reads
        WHERE read_at < v_cutoff;
        GET DIAGNOSTICS v_deleted_group_reads = ROW_COUNT;
    END IF;

    RETURN v_deleted_post_reads + v_deleted_group_reads;
END;
$$;

REVOKE ALL ON FUNCTION public.purge_expired_read_receipts() FROM PUBLIC;

CREATE OR REPLACE FUNCTION public.trg_fn_purge_expired_read_receipts()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    PERFORM public.purge_expired_read_receipts();
    RETURN NULL;
END;
$$;

REVOKE ALL ON FUNCTION public.trg_fn_purge_expired_read_receipts() FROM PUBLIC;

DROP TRIGGER IF EXISTS trg_purge_expired_post_reads ON public.post_reads;
CREATE TRIGGER trg_purge_expired_post_reads
    AFTER INSERT ON public.post_reads
    FOR EACH STATEMENT
    EXECUTE FUNCTION public.trg_fn_purge_expired_read_receipts();

DROP TRIGGER IF EXISTS trg_purge_expired_group_post_reads ON public.group_post_reads;
CREATE TRIGGER trg_purge_expired_group_post_reads
    AFTER INSERT ON public.group_post_reads
    FOR EACH STATEMENT
    EXECUTE FUNCTION public.trg_fn_purge_expired_read_receipts();

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_cron') THEN
        PERFORM cron.schedule(
            'purge-expired-read-receipts',
            '0 4 * * *',
            'SELECT public.purge_expired_read_receipts();'
        );
    END IF;
EXCEPTION
    WHEN OTHERS THEN
        NULL;
END;
$$;
