-- TNP Reps and Sports Secretaries publish only through their matching,
-- department-scoped channels; they cannot post to the general department feed.

CREATE OR REPLACE FUNCTION public.can_post_to_dept(user_uuid UUID, dept_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT public.is_admin(user_uuid)
        OR EXISTS (
            SELECT 1 FROM public.department_council_members
            WHERE user_id = user_uuid
              AND department_id = dept_id
              AND can_post = true
              AND post NOT IN ('tnp_rep', 'sports_secretary')
        );
$$;

GRANT EXECUTE ON FUNCTION public.can_post_to_dept(UUID, UUID)
    TO authenticated;
