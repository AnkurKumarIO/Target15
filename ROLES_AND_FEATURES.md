# College Buddy — Roles & Features Guide

This document describes every position in the app, what they can see, and what actions they can take. It is the single source of truth for anyone assigning roles or building new features.

---

## The hierarchy

```
Student Council (SC)   ← institute-wide authority
├── Department Council (one per department)
│   ├── DR  — Department Representative
│   ├── ADR — Additional Department Representative
│   ├── CR  — Class Representative  (Year 2–5, under dept council)
│   ├── TNP Rep — Training & Placement Representative
│   ├── Sports Secretary
│   └── [any custom post — DR/ADR can create freely]
│       └── General Students / Classmates
│
├── Clubs  ← institute-wide, directly under SC (NOT under any dept)
│   ├── Club Head
│   │   ├── Core Members
│   │   └── General Club Members
│   └── Any student can follow and read any club
│
└── Student Mentors  ← appointed by department
    └── Mentees (one mentor per student)
```

Clubs span the entire institute — members come from all departments, so they report to SC directly, not through any single department council.

**First-year CRs** are a special case — they don't belong to a department council yet (1st years have just arrived). They are stored directly in `user_roles` with `role = 'class_rep'` and function identically to a year-2–5 CR for posting and adoption tracking.

---

## Governance model

| Channel | Who owns it | Student Council's role |
|---|---|---|
| **Campus Feed** (`posts` table) | Student Council | Reviews and approves/rejects every submission |
| **Class group feed** | CR of that class | None — CR posts directly |
| **Department group feed** | General department council posters; TNP/Sports-only reps use their dedicated feeds | None |
| **TNP feed** | TNP Rep of that department; visible to that department | None |
| **Sports feed** | Sports Secretary of that department; visible to that department | None |
| **Intramural feed** | Admin only; visible to first-year students | None |
| **Club feed** | Club head and core members | SC assigns club heads — after that, clubs are self-managed |
| **Common Feed** | Appointed third-year mentors for Year 1 and fourth-year mentors for Year 2 | All departments in the corresponding year and their mentors |
| **Mentor feed** | Student Mentor (for their assigned mentees) | DR or delegated ADR assigns mentors within the department |

SC governs **only** the common campus feed. Every sub-channel is self-governed by its own role holders. Clubs are institute-wide bodies that answer to SC for their initial setup (SC assigns the head), but their internal posting and membership is managed by the head independently.

---

## Position-by-position breakdown

---

### General Student

Every registered user starts here. Auto-assigned on signup.

**Can do:**
- Sign in with `@students.vnit.ac.in` or `@vnit.ac.in` email via OTP
- Choose a department, year and section during onboarding. A single section is preselected. If none are configured, the student can continue temporarily. Returning students with a missing or mismatched section must confirm a valid section when choices are available.
- Use **Profile → Request section change** to request another section within the same department and year. Students keep their current section until approved, can withdraw a pending request and receive the decision in their inbox.
- Browse the campus feed — approved events, notices, recruitment drives
- Search campus announcements by keyword, club, author or venue. Combine search with filters for event, notice, recruitment, club or date.
- Search within each academic, TNP, sports, club or mentor feed. Words can match across titles, messages, authors, filenames and links. Search covers filenames only for attached documents.
- RSVP to events and get notified of venue/time changes
- Read class announcements for their own class
- Read department news for their own department
- Read TNP and Sports notices for their own department
- Read intramural notices (first-year students only)
- Search clubs by name, description or category. Combine **Following** with a category to narrow the alphabetical list.
- Bookmark a post, attached file or link. Open **Saved Items** from the student drawer and filter by type, source or date saved. Only the owner can see their bookmarks. Access follows the original post, and deleting a post removes its bookmarks. Files still require an internet connection.
- Read posts from clubs they follow
- Submit a post to the campus feed — lands in `pending`, awaits SC approval
- View own submitted posts and their approval status ("My Posts")
- Edit a rejected post and resubmit
- Browse, search, and report lost & found items with photos
- Receive in-app notifications (post approved, post rejected with reason, event updated, L&F match)

**Cannot do:**
- Post directly to any group channel
- Skip the approval queue on the campus feed
- Access the Council Approvals screen
- Access the Adoption Dashboard
- Manage any roles or club members

---

### Class Representative (CR)

Sits under the Department Council. Owns the class group feed.

**CR Dashboard → Overview → Sections** lists students missing a section for each department and year represented by the CR. Correction requests go to the CR of the requested section. Verify the student belongs in that section before approving. CRs cannot approve their own requests. The student can withdraw a request while it is pending. If the destination has no CR yet, requests remain pending until a CR is appointed or the student withdraws. ACR, DR, SC and Admin roles do not grant access to the review queue.

Stored in: `department_council_members` with `post = 'cr'` and `class_id` set (year 2–5), or `user_roles` with `role = 'class_rep'` (year 1).

**Everything a Student can do, plus:**

**Class feed**
- Tap **Compose (+)** on the Class tab in Academics
- Posts publish immediately to their class — no SC approval needed
- Only students in that specific class section can read class posts (enforced by RLS)
- Can attach files (PDF, images) and links to class posts

**Adoption tracking**
- Access the **Adoption Dashboard** from Settings or the class feed banner
- See the count of enrolled vs joined students for their class (e.g. 52 / 68 joined)
- Tap **"Copy WhatsApp Nudge"** to copy a pre-formatted reminder message to paste into the class group

**Campus feed**
- Can submit posts to the campus feed (lands in `pending`, goes through SC approval like any student)

---

### DR — Department Representative

Leads the department council. Has the most authority within a department.

Stored in: `department_council_members` with `post = 'dr'`.

**Everything a CR can do, plus:**

**Department feed**
- Post directly to the department's group feed — no SC approval needed
- Posts are visible to all students in that department

**Campus feed**
- Can submit posts to the campus feed (lands `pending`, goes through SC approval like any student)
- Does **not** get auto-approve — the campus feed is SC-governed only

**Department council management**
- Add or remove any sub-post from their department's council (TNP Rep, Sports Secretary, CR, or custom posts)
- Grant or revoke `can_post` for any dept council member
- Grant `can_manage_members` to their ADR

**Adoption tracking**
- Access the Adoption Dashboard for all classes in their department
- See enrollment vs adoption metrics for every class section

---

### ADR — Additional Department Representative

Second-in-command of the department council. Same authority as DR within the department.

Stored in: `department_council_members` with `post = 'adr'`.

**Everything a DR can do:**
- Post to the department group feed
- Manage department council membership (if `can_manage_members = true`, set by the DR)
- Access the Adoption Dashboard for their department

**Campus feed**
- Can submit posts to the campus feed (lands `pending`, goes through SC approval)
- Does **not** get auto-approve — the campus feed is SC-governed only

The DR can optionally grant the ADR `can_manage_members` to deputise them fully. By default only `can_post` is set to true.

---

### TNP Representative

Handles placement and internship communications for one department.

Stored in: `department_council_members` with `post = 'tnp_rep'` and `can_post = true`.

**Everything a Student can do, plus:**

**TNP feed**
- Post directly to their department's **TNP notices** feed
- No SC approval needed — TNP Rep owns this channel
- Can attach files (placement brochures, eligibility PDFs) and links
- Posts are visible to students in that department only

**Cannot do:**
- Post to the general Department feed or another department's TNP feed

**Campus feed**
- Can submit posts to the campus feed (goes through SC approval like any student)
- Does **not** get auto-approve

**Note:** The TNP Rep can be assigned to any student by the DR or ADR of their department. A department can have multiple TNP Reps if needed (each is a separate row in `department_council_members`).

---

### Sports Secretary

Handles sports communications and session scheduling for one department.

Stored in: `department_council_members` with `post = 'sports_secretary'` and `can_post = true`.

**Everything a Student can do, plus:**

**Sports feed**
- Post directly to their department's **Sports feed** — no SC approval needed
- Posts are visible to students in that department only
- Can attach images and links to sports posts

**Cannot do:**
- Post to the general Department feed
- Post to another department's Sports feed
- Post to the first-year **Intramural** feed (admin-only)
- Post to other departments' feeds

**Campus feed**
- Can submit posts to the campus feed (goes through SC approval)
- Does **not** get auto-approve

---

### Club Head

Leads a campus club. Clubs are **institute-wide** — they report directly to the Student Council, not to any department. A club head is assigned by SC or Admin.

Stored in: `club_members` with `role = 'head'`, `can_post = true`, `can_manage_members = true`.

**Everything a Student can do, plus:**

**Club feed**
- Post directly to the club's group feed
- Posts appear as `is_approved = true` immediately — no separate club approval step
- Club feed is visible to all authenticated students (not just club members)
- Can attach images, files, and links

**Club member management**
- Add or remove members from the club (via club management screen, to be built)
- Change a member's `role` between `member` and `core_member`
- Grant `can_post = true` to any member (even without promoting to core_member)
- Grant `can_manage_members = true` to a core member to deputise them

**Club branding**
- Update the club's logo URL and cover banner image

**Campus feed**
- Submit posts to the campus feed (lands `pending`, goes through SC approval)
- Receives a notification when their post is approved or rejected with the reason
- Can edit and resubmit a rejected post

---

### Core Member

An active club member with posting rights, below the head.

Stored in: `club_members` with `role = 'core_member'`, `can_post = true`.

**Everything a Student can do, plus:**

**Club feed**
- Post directly to the club's group feed (same as club head for posting)

**Cannot do by default:**
- Manage club membership (unless the club head has granted `can_manage_members = true`)

---

### General Club Member

A club member with no posting rights by default.

Stored in: `club_members` with `role = 'member'`, `can_post = false`.

**Everything a Student can do.**

Can be promoted by the club head to have `can_post = true` without changing their `role` label.

---

### Student Mentor

In **DR Dashboard → Mentorship**, select a cohort and appoint mentors in the same department. First years get third-year mentors and second years get fourth-year mentors. Use **Distribute** after appointing the mentors or when new students join. It fills vacancies using the smallest groups first. **Change** moves one student. Removing a mentor distributes their students if another eligible mentor is available.

Only a DR can grant or revoke **ADR permissions** here. Delegation ends when either appointment ends. General department management rights do not include mentorship.

When profile years change, pairs continue into years two and four. During staggered promotions the pair waits for both updates. Completed pairs are archived. The app does not advance profile years itself.

Stored in: `user_roles` with `role = 'student_mentor'`. Mentees are stored in `mentor_mentees` (`mentor_id`, `mentee_id`).

**Everything a Student can do, plus:**

**Mentor Dashboard (`/mentor/dashboard`)**
- **Overview** tab: metrics for assigned mentees and published mentor posts, plus quick actions
- **Members** tab: search the assigned roster by name, roll number or email
- **Posts** tab: publish mentorship updates, schedules, attachments, and links directly to assigned mentees, track read counts, and delete own mentor posts
- **Common Feed** lets appointed mentors publish across departments and delete their own posts. Third-year mentors share with Year 1 and fourth-year mentors share with Year 2. Students can read their year’s feed in **Mentorship → Common Feed** even without an assigned mentor. **My Mentor** keeps personal updates separate.
- **Student view toggle**: switch to normal student view at any time to browse with zero extra permissions

---

### Student Council Member

One of the 14 Student Council members. Governs the campus feed.

Stored in: `user_roles` with `role = 'council_member'`.

**Everything a Student can do, plus:**

**Campus feed — trusted poster**
- Posts to the campus feed auto-approve and go live immediately
- No review queue needed for their own posts

**Council Approvals (`/council/approvals`)**
- See all pending campus feed posts from clubs, students, CRs, etc.
- **Approve** — one tap publishes the post and notifies the author
- **Reject** — must write a reason; author receives a notification with the feedback
- Authors can edit and resubmit rejected posts

**Department council bootstrapping**
- Assign DR and ADR to any department via `department_council_members`
- Remove or reassign DR/ADR if needed

**Club heads and mentor directory**
- SC and Admin can choose a category when creating a club or tap the category under a club name to change it. Existing clubs start in **Others**.
- Assign club heads to `club_members` (clubs report directly to SC)
- SC and Admin can view mentor names by department on the **Mentors** tab. They cannot see rosters or make assignments through these roles.
- SC owns this — no department is involved

**Adoption Dashboard — institute-wide view**
- See a dropdown covering all departments and all years
- Monitor adoption rate across the entire campus

**Note:** SC members do **not** have posting rights on group channels (class, department, TNP, sports, clubs). Those channels are self-governed. If a Council member is also a CR or club head, they hold those as separate rows in the relevant tables.

---

### Admin

System administrator (ACM VNIT technical team). Super-user.

Stored in: `user_roles` with `role = 'admin'`. Always passes every permission check.

**Everything every other role can do, plus:**

- Manage departments and classes (create / update)
- Manage clubs (create / update / deactivate)
- Assign or remove any role from any user
- Read all posts regardless of status or scope
- Access all adoption data for all classes
- Manage `platform_settings` (e.g. change the allowed email domain)
- Monitor database health and configure in-app release updates

---

## Full feature matrix

| Feature | Student | CR | DR / ADR | TNP Rep | Sports Sec | Club Head | Core Member | Council | Admin |
|---|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|
| Sign in & onboarding | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Read campus feed (approved) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Submit campus feed post (pending) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — | — |
| Submit campus feed post (auto-approved) | — | — | — | — | — | — | — | ✓ | ✓ |
| Approve / reject campus feed posts | — | — | — | — | — | — | — | ✓ | ✓ |
| Read own class feed | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Post to class feed | — | ✓ (own class) | — | — | — | — | — | — | ✓ |
| Read dept feed | ✓ (own dept) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Post to dept feed | — | — | ✓ (own dept) | — | — | — | — | — | ✓ |
| Read TNP feed | ✓ (own dept) | ✓ (own dept) | ✓ (own dept) | ✓ (own dept) | ✓ (own dept) | ✓ (own dept) | ✓ (own dept) | ✓ (own dept) | ✓ |
| Post to TNP feed | — | — | — | ✓ (own dept) | — | — | — | — | ✓ |
| Read sports feed | ✓ (own dept) | ✓ (own dept) | ✓ (own dept) | ✓ (own dept) | ✓ (own dept) | ✓ (own dept) | ✓ (own dept) | ✓ (own dept) | ✓ |
| Post to sports feed | — | — | — | — | — | ✓ (own dept) | — | — | ✓ |
| Post to intramural feed | — | — | — | — | — | — | — | — | ✓ |
| Read intramural feed | ✓ (year 1 only) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Read club feed | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Post to club feed | — | — | — | — | — | ✓ (own club) | ✓ (own club) | — | ✓ |
| Manage club members | — | — | — | — | — | ✓ (own club) | ✓ (if granted) | — | ✓ |
| Adoption dashboard (own class) | — | ✓ | ✓ | — | — | — | — | — | ✓ |
| Adoption dashboard (all classes) | — | — | ✓ (own dept) | — | — | — | — | ✓ | ✓ |
| Manage dept council membership | — | — | ✓ (own dept) | — | — | — | — | ✓ | ✓ |
| Event RSVP | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Lost & Found (create / search) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Notifications | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |
| Manage departments / classes / clubs | — | — | — | — | — | — | — | — | ✓ |
| Assign institute-level roles | — | — | — | — | — | — | — | — | ✓ |

---

## How to assign roles in production

> **Prefer the in-app flow.** The normal path is the Council Dashboard (Admin/SC assign DRs, ADRs, and Club Heads; DR/ADRs assign CRs, TNP Reps, Sports Secretaries). The SQL below is the manual fallback / bootstrap path only. Whoever is assigned must already have signed up as a student (one account per person — see `AUTH_AND_ROLES_GUIDE.md`).

### Admin bootstrap (once only — Supabase Studio)

```sql
-- Replace with the actual UUID of the admin user after they sign up
INSERT INTO public.user_roles (user_id, role) 
VALUES ('xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx', 'admin');
```

### Admin assigns Student Council (in-app or Supabase Studio)

```sql
INSERT INTO public.user_roles (user_id, role)
VALUES
  ('<sc-member-1-uuid>', 'council_member'),
  ('<sc-member-2-uuid>', 'council_member');
  -- ... all 14 members
```

### SC assigns DR and ADR per department (Supabase Studio or in-app panel)

```sql
INSERT INTO public.department_council_members 
  (department_id, user_id, post, can_post, can_manage_members)
VALUES
  ('<cse-dept-uuid>', '<dr-user-uuid>',  'dr',  true, true),
  ('<cse-dept-uuid>', '<adr-user-uuid>', 'adr', true, true);
```

### DR/ADR assign the rest of their council (in-app — they have can_manage_members = true)

```sql
-- TNP Rep for CSE
INSERT INTO public.department_council_members 
  (department_id, user_id, post, can_post, can_manage_members, granted_by)
VALUES ('<cse-dept-uuid>', '<tnp-user-uuid>', 'tnp_rep', true, false, '<dr-user-uuid>');

-- Sports Secretary for CSE
INSERT INTO public.department_council_members 
  (department_id, user_id, post, can_post, can_manage_members, granted_by)
VALUES ('<cse-dept-uuid>', '<sports-user-uuid>', 'sports_secretary', true, false, '<dr-user-uuid>');

-- CR for CSE 3rd Year Section A (class_id required for post='cr')
INSERT INTO public.department_council_members 
  (department_id, user_id, post, class_id, can_post, can_manage_members, granted_by)
VALUES ('<cse-dept-uuid>', '<cr-user-uuid>', 'cr', '<cse-3a-class-uuid>', true, false, '<dr-user-uuid>');
```

### First-year CRs (stored in user_roles — no dept council yet)

```sql
INSERT INTO public.user_roles (user_id, role, scope_id)
VALUES ('<yr1-cr-uuid>', 'class_rep', '<yr1-class-uuid>');
```

### Club heads — assigned by SC or Admin (clubs report directly to SC)

```sql
INSERT INTO public.club_members (club_id, user_id, role, can_post, can_manage_members)
VALUES ('<acm-club-uuid>', '<head-user-uuid>', 'head', true, true);
```

### Core members (Club head — can_manage_members = true)

```sql
INSERT INTO public.club_members (club_id, user_id, role, can_post, can_manage_members, granted_by)
VALUES ('<acm-club-uuid>', '<core-user-uuid>', 'core_member', true, false, '<head-user-uuid>');
```

---

## Role login & data flow in the app

### Login modes (`LoginScreen`)

Every person has **one account** (see `AUTH_AND_ROLES_GUIDE.md` — the single source of truth for auth):

- **College Google Sign-In**: everyone — students, CRs, DRs, TNP Reps, Sports Secretaries, Club Heads, SC members, and Admins — signs in with their `@students.vnit.ac.in` / `@vnit.ac.in` Google account. Position powers are attached to this same identity and appear/disappear instantly via Realtime.

No IDs, passwords, or role lists are hardcoded in Flutter; all permissions come from the DB tables below.

### Role data flow in the app

1. User signs in → Supabase `authStateChangesProvider` updates `currentUserProvider`
2. DB trigger fires on signup → creates `profiles` row + inserts `student` into `user_roles` (for provisioned accounts without a row yet, `CurrentProfileNotifier` auto-ensures a `profiles` row on load)
3. Flutter app starts three Supabase Realtime streams, all filtered by `user_id`:
   - `user_roles` (institute level)
   - `department_council_members` (dept council level)
   - `club_members` (club level — head / core member / posting & management flags)
4. All three streams are combined into a single `UserRolesState` object
5. All permission helpers (`isCrOf`, `canPostToDept`, `isTnpRep`, `canPostToClub`, `isClubHeadOf`, etc.) run synchronously on this object
6. When an admin/DR/SC updates roles in the DB, the stream emits a new value and the UI re-renders instantly — no app restart needed

---

## Custom dept council posts

A department council is not limited to DR, ADR, CR, TNP Rep, and Sports Secretary. Any name is valid. Example:

```sql
-- Create a "Cultural Secretary" post for the ECE dept council
INSERT INTO public.department_council_members 
  (department_id, user_id, post, can_post, can_manage_members, granted_by)
VALUES ('<ece-dept-uuid>', '<user-uuid>', 'cultural_secretary', true, false, '<dr-user-uuid>');
```

The app's `displayPost` getter converts the snake_case string to "Cultural Secretary" in the UI automatically. No Flutter code change or migration needed.
