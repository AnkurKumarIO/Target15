-- 20261011000003_role_helpers_and_rls.sql
-- Role helper functions and Row Level Security (RLS) policies

-- 1. Helper Functions (SECURITY DEFINER to avoid recursive RLS checks)
CREATE OR REPLACE FUNCTION public.has_role(user_uuid UUID, role_name app_role)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.user_roles
        WHERE user_id = user_uuid
          AND role = role_name
    );
$$;

CREATE OR REPLACE FUNCTION public.is_admin(user_uuid UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT public.has_role(user_uuid, 'admin'::app_role);
$$;

CREATE OR REPLACE FUNCTION public.is_council_member(user_uuid UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT public.has_role(user_uuid, 'council_member'::app_role)
        OR public.is_admin(user_uuid);
$$;

CREATE OR REPLACE FUNCTION public.is_class_rep_of(user_uuid UUID, check_class_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.user_roles
        WHERE user_id = user_uuid
          AND role = 'class_rep'::app_role
          AND (scope_id = check_class_id OR scope_id IS NULL)
    );
$$;

-- 2. Enable RLS on all tables
ALTER TABLE public.departments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.classes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.clubs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.club_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.platform_settings ENABLE ROW LEVEL SECURITY;

-- 3. RLS: Departments
CREATE POLICY "Allow authenticated read for departments"
    ON public.departments FOR SELECT
    TO authenticated
    USING (true);

CREATE POLICY "Allow admin manage departments"
    ON public.departments FOR ALL
    TO authenticated
    USING (public.is_admin(auth.uid()))
    WITH CHECK (public.is_admin(auth.uid()));

-- 4. RLS: Classes
CREATE POLICY "Allow authenticated read for classes"
    ON public.classes FOR SELECT
    TO authenticated
    USING (true);

CREATE POLICY "Allow admin manage classes"
    ON public.classes FOR ALL
    TO authenticated
    USING (public.is_admin(auth.uid()))
    WITH CHECK (public.is_admin(auth.uid()));

-- 5. RLS: Profiles
-- Users can view basic public profile info of all campus members
CREATE POLICY "Allow authenticated read profiles"
    ON public.profiles FOR SELECT
    TO authenticated
    USING (true);

-- Users can only update their own profile
CREATE POLICY "Allow users to update own profile"
    ON public.profiles FOR UPDATE
    TO authenticated
    USING (id = auth.uid())
    WITH CHECK (id = auth.uid());

-- Insert handled via auth trigger, but allow service/user fallback
CREATE POLICY "Allow users to insert own profile"
    ON public.profiles FOR INSERT
    TO authenticated
    WITH CHECK (id = auth.uid());

-- 6. RLS: Clubs
CREATE POLICY "Allow authenticated read for clubs"
    ON public.clubs FOR SELECT
    TO authenticated
    USING (true);

CREATE POLICY "Allow admin manage clubs"
    ON public.clubs FOR ALL
    TO authenticated
    USING (public.is_admin(auth.uid()))
    WITH CHECK (public.is_admin(auth.uid()));

-- 7. RLS: Club Members
CREATE POLICY "Allow authenticated read for club_members"
    ON public.club_members FOR SELECT
    TO authenticated
    USING (true);

CREATE POLICY "Allow admin or club head to manage club_members"
    ON public.club_members FOR ALL
    TO authenticated
    USING (
        public.is_admin(auth.uid()) OR
        EXISTS (
            SELECT 1 FROM public.club_members cm
            WHERE cm.club_id = club_members.club_id
              AND cm.user_id = auth.uid()
              AND cm.role = 'head'
        )
    )
    WITH CHECK (
        public.is_admin(auth.uid()) OR
        EXISTS (
            SELECT 1 FROM public.club_members cm
            WHERE cm.club_id = club_members.club_id
              AND cm.user_id = auth.uid()
              AND cm.role = 'head'
        )
    );

-- 8. RLS: User Roles
-- Users can see their own assigned roles; admins can see all roles
CREATE POLICY "Allow users to read own roles"
    ON public.user_roles FOR SELECT
    TO authenticated
    USING (user_id = auth.uid() OR public.is_admin(auth.uid()));

-- Only admins can assign or modify roles
CREATE POLICY "Only admin can write to user_roles"
    ON public.user_roles FOR ALL
    TO authenticated
    USING (public.is_admin(auth.uid()))
    WITH CHECK (public.is_admin(auth.uid()));

-- 9. RLS: Platform Settings
CREATE POLICY "Allow authenticated read settings"
    ON public.platform_settings FOR SELECT
    TO authenticated
    USING (true);

CREATE POLICY "Only admin can update settings"
    ON public.platform_settings FOR ALL
    TO authenticated
    USING (public.is_admin(auth.uid()))
    WITH CHECK (public.is_admin(auth.uid()));
