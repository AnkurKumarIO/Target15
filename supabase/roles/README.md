# Role Account Templates (`supabase/roles`)

This folder contains **7 reusable, idempotent SQL provisioning templates**—one for each official position in College Buddy. Students do **not** use these templates; students sign in with their `@students.vnit.ac.in` email on the **Student** tab.

## Template Index

| # | Role | Template File | Default Login ID | Mapped Supabase Auth Email | Target Table |
|---|---|---|---|---|---|
| 1 | Admin | [01_admin.sql](./01_admin.sql) | `admin-01` | `admin-01@roles.collegebuddy.vnit` | `public.user_roles` (`admin`) |
| 2 | Student Council Member | [02_student_council_member.sql](./02_student_council_member.sql) | `sc-01` | `sc-01@roles.collegebuddy.vnit` | `public.user_roles` (`council_member`) |
| 3 | TnP Head | [03_tnp_head.sql](./03_tnp_head.sql) | `tnp-01` | `tnp-01@roles.collegebuddy.vnit` | `public.department_council_members` (`tnp_rep`) |
| 4 | Club Head | [04_club_head.sql](./04_club_head.sql) | `club-01` | `club-01@roles.collegebuddy.vnit` | `public.club_members` (`head`) + `public.user_roles` (`club_member`) |
| 5 | DR (Dept Rep) | [05_dr.sql](./05_dr.sql) | `dr-01` | `dr-01@roles.collegebuddy.vnit` | `public.department_council_members` (`dr`) |
| 6 | CR (Class Rep) | [06_cr.sql](./06_cr.sql) | `cr-01` | `cr-01@roles.collegebuddy.vnit` | `public.department_council_members` (`cr`) or `user_roles` (`class_rep` for Year 1) |
| 7 | Sports Head | [07_sports_head.sql](./07_sports_head.sql) | `sports-01` | `sports-01@roles.collegebuddy.vnit` | `public.department_council_members` (`sports_secretary`) |

## One-Time Setup in Supabase

1. Run migration `supabase/migrations/20261208000001_allow_role_account_domain.sql` in **Supabase SQL Editor** so `auth.users` accepts `@roles.collegebuddy.vnit`.
2. Make sure departments, classes, and clubs exist (`supabase/seed.sql` sections 1–3).
3. In **Supabase Dashboard → Authentication → Users → Add user → Create new user**:
   - Enter `<login-id>@roles.collegebuddy.vnit` as the **Email**.
   - Enter a strong **Password** and check **Auto Confirm User**.
4. Paste and run the matching `supabase/roles/0X_*.sql` template in **Supabase SQL Editor**.
   - Each script marks `has_password: true` in `raw_user_meta_data`, ensures a `profiles` row exists, and inserts the role row idempotently.

## Scaling (Adding a 2nd CR, Club Head, DR, etc.)

Never hardcode IDs or roles in Flutter. To add another role holder (for example, a second CR for CSE Year 3 Section B):
1. Create `cr-02@roles.collegebuddy.vnit` (or `cr-cse-3b@roles.collegebuddy.vnit`) in **Authentication → Users**.
2. Copy `06_cr.sql`, change `v_login_id`, `v_full_name`, `v_dept_code`, `v_year`, and `v_section`, and run it in **SQL Editor**.
3. The user signs in on the app's **Role** tab with `cr-02` and their password.
