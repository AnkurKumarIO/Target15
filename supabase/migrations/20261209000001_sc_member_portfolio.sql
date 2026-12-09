-- Migration: add portfolio column to user_roles
-- Stores an optional role label for Student Council members,
-- e.g. "President", "Secretary", "Joint Secretary".
-- NULL means no portfolio set — perfectly valid for regular members.

ALTER TABLE public.user_roles
  ADD COLUMN IF NOT EXISTS portfolio text;

COMMENT ON COLUMN public.user_roles.portfolio IS
  'Optional SC portfolio label, e.g. President, Secretary. NULL = unset.';
