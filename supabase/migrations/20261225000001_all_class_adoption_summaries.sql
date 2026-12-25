-- Batch RPC to fetch adoption summaries for every class section in a single query.
-- Avoids the N+1 sequential RPC storm when loading Institute Adoption in SC / Admin.
CREATE OR REPLACE FUNCTION public.get_all_class_adoption_summaries()
RETURNS JSONB
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT coalesce(
        jsonb_agg(
            jsonb_build_object(
                'class_id',          c.id,
                'class_name',        coalesce(d.code || ' ' || c.year || '-' || c.section, 'Section'),
                'department_code',   coalesce(d.code, ''),
                'year',              coalesce(c.year, 1),
                'section',           coalesce(c.section, 'A'),
                'total_registered',  coalesce(p.total_registered, 0),
                'joined_this_week',  coalesce(p.joined_this_week, 0),
                'joined_this_month', coalesce(p.joined_this_month, 0),
                'latest_join',       p.latest_join
            )
            ORDER BY d.code, c.year, c.section
        ),
        '[]'::jsonb
    )
    FROM public.classes c
    JOIN public.departments d ON d.id = c.department_id
    LEFT JOIN (
        SELECT
            class_id,
            count(*) FILTER (WHERE is_onboarded = true) AS total_registered,
            count(*) FILTER (WHERE is_onboarded = true AND created_at >= now() - interval '7 days') AS joined_this_week,
            count(*) FILTER (WHERE is_onboarded = true AND created_at >= now() - interval '30 days') AS joined_this_month,
            max(created_at) FILTER (WHERE is_onboarded = true) AS latest_join
        FROM public.profiles
        WHERE class_id IS NOT NULL
        GROUP BY class_id
    ) p ON p.class_id = c.id;
$$;

GRANT EXECUTE ON FUNCTION public.get_all_class_adoption_summaries() TO authenticated;
