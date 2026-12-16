# Auth & Role Assignment Guide

This document explains how authentication works, how role-based access is managed, and how to assign positions to students. Read this before touching anything related to login, roles, or dashboards.

---

## The Core Idea

Every person in the app — student, CR, DR, Club Head, SC member — has **one account**. There is no separate "role login" for position holders. A CR is still a student. They sign up once with their college email, and their CR powers are added to that same identity by an admin or SC member after the fact.

This means:
- No one ever needs two accounts
- No one needs to log out and log back in to use their role features
- Removing someone from a position is instant and clean — they go back to being a plain student, no re-registration needed

---

## Step 1 — Everyone Signs Up the Same Way

Every student, CR, DR, Club Head — all of them use the **Student tab** on the login screen.

```
Open app → Student tab → enter college email (@students.vnit.ac.in)
        ↓
OTP sent to email → verify → set password
        ↓
Complete onboarding: pick Department, Year, Section
        ↓
They are now in the system as a plain student
```

Nothing special happens at signup. Everyone starts as a student. Extra powers come later, in Step 2.

---

## Step 2 — Admin or SC Assigns Their Position

After the person has signed up and completed onboarding, an admin or SC member finds them in the app and assigns their position.

**In-app flow (Council Dashboard):**

```
Admin / SC opens Council Dashboard
        ↓
Goes to Departments tab → selects the department (e.g. CSE)
        ↓
Taps "Add Member" → searches by name or email
        ↓
Selects the user → picks their post (DR / ADR / CR / TNP Rep / Sports Sec)
        ↓
If CR → also selects which class section (e.g. CSE Year 3 Section A)
        ↓
Confirm
```

That's one database row inserted. No SQL, no Supabase Studio, no technical knowledge needed from SC.

**What gets written to the database:**

```
department_council_members table
──────────────────────────────────────────────────────
user_id        = <their UUID from when they signed up>
department_id  = <CSE UUID>
post           = 'cr'
class_id       = <CSE Year 3 Section A UUID>   ← only for CRs
can_post       = true
can_manage_members = false
granted_by     = <UUID of whoever assigned them>
```

---

## Step 3 — Their Powers Appear Automatically

The app runs a live Realtime stream on `department_council_members` filtered to the logged-in user. The moment that row is inserted:

- If their app is **open**: the stream fires, `UserRolesState` updates, and their UI changes instantly — Compose button appears, Adoption Dashboard unlocks, CR badge shows on profile. No reload needed.
- If their app is **closed**: happens the next time they open it.

They never need to log out or take any action.

---

## Switching Between Student and Role Views

Position holders use the role shortcuts in the app bar to open their dashboard or feed. For example, TNP Reps and Sports Secretaries can tap **TNP** or **Sports** to go straight to their department feed, where the posting button is available when permitted.

- The **Student** shortcut returns a role holder (Council, DR, CR, Club Head, Student Mentor, TNP Rep, Sports Secretary, Admin) to the regular student view.
- Every role dashboard screen provides a **Student** toggle in the app bar, and the **Roles** pill in the student shell lets you switch back into your role dashboard anytime.
- Switching to Student view masks all elevated permissions locally (no compose, no moderation, no post deletion except your own Lost & Found posts) without changing authentication or server-side roles.
- Plain students do not see role shortcuts.
- In the campus post composer, audience targeting is available only when an SC member selects **Council Member** under **Post as**. They can choose a campus-wide audience, one or more specific DRs/ADRs, all DRs/ADRs, or students in year 1, 2, or 3 across departments. Approved posts sent to specific or all DRs/ADRs also appear in the DR/ADR Dashboard's **Council Messages** tab with a **COUNCIL MESSAGE** highlight. Database access rules enforce the selected audience, and targeted DR/ADR posts stop being visible if a recipient loses that role.

---

## Who Assigns What — The Hierarchy

Admin only handles the top layer. Everything below cascades down.

```
ADMIN
  ├── Creates departments and class sections
  ├── Assigns Student Council (SC) members
  └── Assigns DRs and ADRs for each department

STUDENT COUNCIL (SC)
  ├── Assigns Club Heads
  │   (clubs are institute-wide, they report to SC, not to any dept)
  └── Assigns Student Mentors
      (mentors manually select their own mentees and post mentor updates)

DR / ADR  (after being assigned by Admin/SC)
  ├── Assigns CRs for each class in their department
  ├── Assigns TNP Rep for their department
  └── Assigns Sports Secretary for their department

CLUB HEAD  (after being assigned by SC)
  ├── Adds Core Members to their club
  └── Grants posting rights to members
```

Admin does not need to manage CRs, TNP Reps, or Club Members. Once DRs and Club Heads are in place, they handle their own domains.

---

## Removing a Role

Same in-app flow, just tap Remove instead of Add.

```
Admin finds the person in Council Dashboard → taps Remove
        ↓
Row deleted from department_council_members (or club_members)
        ↓
Their Realtime stream fires → UserRolesState drops the role
        ↓
Compose button disappears, Adoption Dashboard locks, badge gone
        ↓
They are back to being a plain student
```

Instant, reversible, no re-registration.

---

## The Role Tab on the Login Screen

The Role tab on the login screen is **not for students with positions**. It exists for two cases only:

| Who | Why |
|---|---|
| **Admin** | Has a system account (`admin@roles.collegebuddy.vnit`) with no student identity — needs the role tab to sign in |
| **SC members who are not currently enrolled students** | Edge case — alumni or external coordinators |

If a teammate asks "should I use the Role tab?" — the answer is almost always **no**. Sign in as a student.

---

## What the Database Looks Like After Full Setup

```
user_roles
─────────────────────────────────────────────
bt22ecs056  →  student          (auto on signup)
sc-member   →  council_member   (assigned by admin)
admin       →  admin            (bootstrap, once only)

department_council_members
─────────────────────────────────────────────
bt22ecs010  →  CSE, post='dr',  can_post=true, can_manage_members=true
bt22ecs022  →  CSE, post='adr', can_post=true, can_manage_members=true
bt22ecs056  →  CSE, post='cr',  class_id=CSE-3A, can_post=true
bt22ecs031  →  CSE, post='tnp_rep', can_post=true
bt22ecs044  →  CSE, post='sports_secretary', can_post=true

club_members
─────────────────────────────────────────────
bt22ecs078  →  ACM club, role='head', can_post=true, can_manage_members=true
bt22ecs091  →  ACM club, role='core_member', can_post=true
```

Every one of those users signed up once as a student. The rows above are what give them extra powers on top of that.

---

## Annual Handover (Year Rollover)

At the start of each academic year, positions rotate to new students. The process:

1. New DRs, CRs etc. sign up (or are already in the system as students)
2. Admin/SC **removes** the old rows for outgoing position holders
3. Admin/SC **adds** new rows for incoming position holders
4. Old holders instantly lose access, new holders instantly gain it

No accounts are deleted. No re-registration. The student identity persists — only the position row changes.

---

## Summary

| Question | Answer |
|---|---|
| How does a CR sign in? | Same as any student — Student tab, college email |
| When do their CR powers appear? | The moment admin adds their row to `department_council_members` |
| Do they need to log out and back in? | No — Realtime stream updates the UI automatically |
| What if they want to browse as a normal student? | Use the View Mode toggle on the profile screen |
| Who creates role accounts? | Nobody — there are no separate role accounts for position holders |
| What is the Role tab for? | Admin system account only |
| How is a role removed? | Delete the row — powers vanish instantly |

---
## College Google sign-in

**Continue with Google** opens the Google account chooser. Students and
staff can use @students.vnit.ac.in and @vnit.ac.in addresses. Role ID
accounts still use the separate password form.

- Android and iOS return to `collegebuddy://login-callback/`. The app
  exchanges the code once through Supabase PKCE. On web, the Supabase
  SDK handles the return to the deployed origin.
- Accounts with a Google identity, including existing email accounts linked
  to Google, skip app password setup. New students complete their profile.
  Returning users follow the existing dashboard selection rules.
- Cancelling Google consent returns to sign-in. If a provider gives only a
  generic rejection, the message reminds users which accounts are accepted.
- The database registration trigger remains responsible for enforcing
  college domains. The Google-specific app check only controls navigation.

### Configuration checklist

1. In Google Cloud, use a Web application OAuth client. Authorize the
   exact HTTPS callback URL shown by Supabase under Authentication → Providers
   → Google (normally `https://<project-ref>.supabase.co/auth/v1/callback`).
2. Enable Google in Supabase Auth with that client's ID and secret.
3. Under Authentication → URL Configuration → Redirect URLs, allow
   `collegebuddy://login-callback/` including the final slash. For a web
   deployment also allow its exact origin and set the production Site URL.
4. Check that the Google consent audience includes the intended VNIT users.
   Test with a new college account, a returning account and a cancelled prompt.
