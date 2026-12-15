-- Replace the adoption summary RPC with honest stats.
-- No more hardcoded total_enrolled = 68.
-- Shows only what we actually know from the profiles table.
CREATE OR REPLACE FUNCTION public.get_class_adoption_summary(p_class_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    total_registered   INT;
    joined_this_week   INT;
    joined_this_month  INT;
    latest_join        TIMESTAMPTZ;
    cls_name           TEXT;
    dept_code          TEXT;
    yr                 INT;
    sec                TEXT;
BEGIN
    SELECT d.code, c.year, c.section
    INTO dept_code, yr, sec
    FROM public.classes c
    JOIN public.departments d ON d.id = c.department_id
    WHERE c.id = p_class_id;

    SELECT
        count(*)                                                     INTO total_registered
    FROM public.profiles
    WHERE class_id = p_class_id AND is_onboarded = true;

    SELECT
        count(*) INTO joined_this_week
    FROM public.profiles
    WHERE class_id = p_class_id
      AND is_onboarded = true
      AND created_at >= now() - interval '7 days';

    SELECT
        count(*) INTO joined_this_month
    FROM public.profiles
    WHERE class_id = p_class_id
      AND is_onboarded = true
      AND created_at >= now() - interval '30 days';

    SELECT max(created_at) INTO latest_join
    FROM public.profiles
    WHERE class_id = p_class_id AND is_onboarded = true;

    RETURN jsonb_build_object(
        'class_id',          p_class_id,
        'class_name',        coalesce(dept_code || ' ' || yr || '-' || sec, 'Section'),
        'department_code',   coalesce(dept_code, ''),
        'year',              coalesce(yr, 1),
        'section',           coalesce(sec, 'A'),
        'total_registered',  total_registered,
        'joined_this_week',  joined_this_week,
        'joined_this_month', joined_this_month,
        'latest_join',       latest_join
    );
END;
$$;
