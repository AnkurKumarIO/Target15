-- 20261217000001_student_mentor_enums.sql
-- Adds enum values required for the Student Mentor feature in a committed
-- migration before tables, policies, and functions reference them.

ALTER TYPE public.app_role ADD VALUE IF NOT EXISTS 'student_mentor';
ALTER TYPE public.group_type ADD VALUE IF NOT EXISTS 'mentor';
