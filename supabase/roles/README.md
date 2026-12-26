# Role Account Templates (`supabase/roles`)

> **All role login templates are DEPRECATED.**
> - Everyone — students, CRs, DRs, TNP Reps, Sports Secretaries, Club Heads,
>   SC members, and Admins — signs in with their official VNIT Google account
>   (`@students.vnit.ac.in` / `@vnit.ac.in`).
> - Admin access belongs to four verified Auth UUIDs. Profile edits cannot grant it.
>
> **Deprecated (do not use for new setups):** `02_student_council_member.sql`,
> `03_tnp_head.sql`, `04_club_head.sql`, `05_dr.sql`, `06_cr.sql`,
> `07_sports_head.sql`. They are kept only for historical reference.

## Administrator setup

The live project already has four protected admins. Do not run setup again.
The manual lock_existing_admins.sql script is only for legacy databases that
still have the original four-person helper and the four existing assignments.
It checks Google identity data before removing that helper.

For a fresh project, apply the migrations before opening registrations.
The final protection trigger allows normal representative appointments and
starts with no administrators. Have the four authorised developers sign in with
college Google accounts. Independently check their confirmed Auth identities
and UUIDs against the approved college roster. Never use profile fields.

A database owner can then use one reviewed transaction on that fresh project.
Lock user_roles against other writes, confirm there are no admins, temporarily
disable only protect_admin_membership on user_roles, insert exactly four
admin rows for the verified UUIDs, then enable the trigger again. Check the
four distinct IDs and the enabled trigger before committing. Roll back on any
mismatch. Keep the real UUID list outside source control. Account replacements
or deletion require a separately reviewed database change.

Existing environments should reconcile migration history before applying any
files. The ACR helper formerly shared version 20261212000001 with the department
migration and now uses 20261212000004. The old profile grant step is retired.

## Historical Template Index

| # | Role | Template File | Status |
|---|---|---|---|
| 1 | Student Council Member (non-student) | [02_student_council_member.sql](./02_student_council_member.sql) | Deprecated |
| 2 | TnP Head | [03_tnp_head.sql](./03_tnp_head.sql) | Deprecated |
| 3 | Club Head | [04_club_head.sql](./04_club_head.sql) | Deprecated |
| 4 | DR (Dept Rep) | [05_dr.sql](./05_dr.sql) | Deprecated |
| 5 | CR (Class Rep) | [06_cr.sql](./06_cr.sql) | Deprecated |
| 6 | Sports Head | [07_sports_head.sql](./07_sports_head.sql) | Deprecated |
