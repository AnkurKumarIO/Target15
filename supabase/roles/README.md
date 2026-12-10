# Role Account Templates (`supabase/roles`)

> **Most of these templates are DEPRECATED.** Per `AUTH_AND_ROLES_GUIDE.md`,
> position holders (TnP Reps, Club Heads, DRs, CRs, Sports Secretaries) do
> **not** get role accounts — they sign up as regular students and receive
> their powers via role rows assigned in the Council Dashboard.
>
> **Still valid:**
> - `01_admin.sql` — the admin system account (uses the Admin / System login)
> - `02_student_council_member.sql` — edge case: SC members who are not
>   currently enrolled students
>
> **Deprecated (do not use for new setups):** `03_tnp_head.sql`,
> `04_club_head.sql`, `05_dr.sql`, `06_cr.sql`, `07_sports_head.sql`.
> They are kept only for reference and older environments.

This folder contains SQL provisioning templates for the special system
accounts that still exist under the one-account-per-person model.

## Template Index

| # | Role | Template File | Default Login ID | Mapped Supabase Auth Email | Status |
|---|---|---|---|---|---|
| 1 | Admin | [01_admin.sql](./01_admin.sql) | `admin-01` | `admin-01@roles.collegebuddy.vnit` | **Active** |
| 2 | Student Council Member (non-student) | [02_student_council_member.sql](./02_student_council_member.sql) | `sc-01` | `sc-01@roles.collegebuddy.vnit` | **Active** (edge case) |
| 3 | TnP Head | [03_tnp_head.sql](./03_tnp_head.sql) | `tnp-01` | `tnp-01@roles.collegebuddy.vnit` | Deprecated |
| 4 | Club Head | [04_club_head.sql](./04_club_head.sql) | `club-01` | `club-01@roles.collegebuddy.vnit` | Deprecated |
| 5 | DR (Dept Rep) | [05_dr.sql](./05_dr.sql) | `dr-01` | `dr-01@roles.collegebuddy.vnit` | Deprecated |
| 6 | CR (Class Rep) | [06_cr.sql](./06_cr.sql) | `cr-01` | `cr-01@roles.collegebuddy.vnit` | Deprecated |
| 7 | Sports Head | [07_sports_head.sql](./07_sports_head.sql) | `sports-01` | `sports-01@roles.collegebuddy.vnit` | Deprecated |

## One-Time Setup in Supabase (admin only)

1. Run migration `supabase/migrations/20261208000001_allow_role_account_domain.sql` in **Supabase SQL Editor** so `auth.users` accepts `@roles.collegebuddy.vnit`.
2. In **Supabase Dashboard → Authentication → Users → Add user → Create new user**:
   - Enter `<login-id>@roles.collegebuddy.vnit` as the **Email**.
   - Enter a strong **Password** and check **Auto Confirm User**.
3. Paste and run `01_admin.sql` in **Supabase SQL Editor**.
   - The script marks `has_password: true` in `raw_user_meta_data`, ensures a `profiles` row exists, and inserts the role row idempotently.
4. The admin signs in on the app's hidden **Admin / System login** with `admin-01` and their password.

## Everyone else

Students, CRs, DRs, TNP Reps, Sports Secretaries, and Club Heads sign up
with their `@students.vnit.ac.in` email on the **Student** tab. Their
positions are assigned in-app (Council Dashboard) and stored in
`department_council_members` / `club_members` — never as extra accounts.
