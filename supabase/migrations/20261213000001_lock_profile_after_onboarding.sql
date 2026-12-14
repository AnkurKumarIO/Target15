-- 20261213000001_lock_profile_after_onboarding.sql
-- Prevents students from changing their name, roll number, department, year, or
-- class after initial onboarding completes (`is_onboarded = true`).
-- System admins retain update access for administrative corrections.
-- Idempotent: safe to run multiple times.

DROP POLICY IF EXISTS "Allow users to update own profile" ON public.profiles;
DROP POLICY IF EXISTS "Allow users to update own profile before onboarding" ON public.profiles;

CREATE POLICY "Allow users to update own profile before onboarding"
    ON public.profiles FOR UPDATE
    TO authenticated
    USING (
        (id = auth.uid() AND is_onboarded = false)
        OR public.is_admin(auth.uid())
    )
    WITH CHECK (
        id = auth.uid()
        OR public.is_admin(auth.uid())
    );
