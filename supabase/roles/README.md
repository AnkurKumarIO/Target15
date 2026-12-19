# Role Account Templates (`supabase/roles`)

> **All role login templates are DEPRECATED.**
> - Everyone — students, CRs, DRs, TNP Reps, Sports Secretaries, Club Heads,
>   SC members, and Admins — signs in with their official VNIT Google account
>   (`@students.vnit.ac.in` / `@vnit.ac.in`).
> - Admins are assigned via `supabase/migrations/20261219000001_grant_four_admins_preserve_roles.sql`
>   and legacy `admin-01@roles.collegebuddy.vnit` is removed by
>   `supabase/migrations/20261219000002_remove_legacy_admin01_account.sql`.
>
> **Deprecated (do not use for new setups):** `02_student_council_member.sql`,
> `03_tnp_head.sql`, `04_club_head.sql`, `05_dr.sql`, `06_cr.sql`,
> `07_sports_head.sql`. They are kept only for historical reference.

## Historical Template Index

| # | Role | Template File | Status |
|---|---|---|---|
| 1 | Student Council Member (non-student) | [02_student_council_member.sql](./02_student_council_member.sql) | Deprecated |
| 2 | TnP Head | [03_tnp_head.sql](./03_tnp_head.sql) | Deprecated |
| 3 | Club Head | [04_club_head.sql](./04_club_head.sql) | Deprecated |
| 4 | DR (Dept Rep) | [05_dr.sql](./05_dr.sql) | Deprecated |
| 5 | CR (Class Rep) | [06_cr.sql](./06_cr.sql) | Deprecated |
| 6 | Sports Head | [07_sports_head.sql](./07_sports_head.sql) | Deprecated |
