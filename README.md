# College Buddy — VNIT Nagpur Campus App

Official campus communication platform for VNIT Nagpur. Replaces ad-hoc WhatsApp group chains with a structured, role-governed app covering campus announcements, academics, clubs, sports, placements, and lost & found.

Built and maintained by **Student Council VNIT** in collaboration with **ACM VNIT**.

---

## Table of Contents

1. [What it does](#what-it-does)
2. [Tech stack](#tech-stack)
3. [Project structure](#project-structure)
4. [Role & permission system](#role--permission-system)
5. [Getting started (development)](#getting-started-development)
6. [Database migrations](#database-migrations)
7. [Running the app](#running-the-app)
8. [Testing](#testing)
9. [Building a release APK](#building-a-release-apk)
10. [Environment variables](#environment-variables)
11. [Docs](#docs)

---

## What it does

| Screen | What it is |
|---|---|
| **Home / Campus Feed** | Institute-wide notices, events, and recruitment drives. All posts go through a Student Council approval queue. |
| **Set reminders** | Private, editable on-device reminders with local alerts 24 hours, 10 hours, 5 hours, and 1 hour before, plus at the reminder time. |
| **Academics** | Class announcements (CR-only), department news, TNP placement notices — each channel governed by its own role holders. |
| **Clubs** | Per-club post feeds. Club heads and core members post directly; members follow and read. |
| **Sports** | Sports Secretary posts trials, selections, results. First-year students also see an Intramural tab. |
| **Lost & Found** | Any student can report or search for lost/found items. The DB automatically matches and notifies owners. |
| **Notifications** | In-app bell for submission decisions, event changes, community notices and possible Lost & Found matches. [Android submission push setup](NOTIFICATIONS.md). |
| **Adoption Dashboard** | CRs and DRs track how many students in their class have joined the app and generate WhatsApp nudge messages. |
| **Council Approvals** | Student Council review queue for pending campus feed posts — approve or reject with a mandatory reason. |

---

## Tech stack

| Layer | Technology |
|---|---|
| Framework | Flutter 3.27+, Dart 3.6+ |
| State management | `flutter_riverpod` 2.6 |
| Navigation | `go_router` 14.6 — auth + onboarding + role guards |
| Backend | Supabase (PostgreSQL, Auth, Realtime, Storage, RLS) |
| Image picking | `image_picker` 1.2 |
| URL launching | `url_launcher` 6.3 |
| Config | `flutter_dotenv` 5.2 — `.env` file or `--dart-define` |
| Target platform | Android (primary), iOS ready |

---

## Project structure

```
lib/
├── core/
│   ├── constants/        # Design tokens: AppColors, AppSpacing, AppTextStyles
│   ├── env/              # AppEnv — reads .env / --dart-define
│   ├── models/           # Shared models: PostAttachment, PostLink
│   ├── router/           # GoRouter config, AppRoutes constants
│   ├── supabase/         # Supabase client provider
│   ├── theme/            # Material 3 light + dark themes, ThemeProvider
│   ├── utils/            # Validators (email domain, roll number, OTP)
│   └── widgets/          # Reusable UI: AppButton, AppTextField, EmptyView, etc.
│
├── features/
│   ├── adoption/         # Class adoption dashboard (CR / DR / Council)
│   ├── auth/             # Student OTP/password & hidden Admin system login, password creation, sign-out
│   ├── communities/      # Clubs, Academics (Class / Dept / TNP), Sports, Intramural
│   ├── main_page/        # Campus feed, Council approvals, My Posts, Event detail
│   ├── study_buddy/      # Private on-device quiz and assignment reminders
│   ├── notifications/    # Notification centre
│   ├── profile/          # Onboarding, profile view/edit
│   ├── roles/            # AppRole enum, DeptCouncilMemberModel, UserRolesState,
│   │                     # RoleGate widget, role_provider (combined Realtime stream)
│   └── shell/            # AppShell (5-tab bottom nav), Settings
│
├── screens/lf/           # Lost & Found feed + create post screens
└── main.dart             # App bootstrap (env → supabase → runApp)

supabase/
├── migrations/           # 15 ordered SQL migration files
└── seed.sql              # Dev seed data (departments, classes, clubs, test users)
```

---

## Role & permission system

The app uses a **two-tier governance model**.

### Tier 1 — Institute level (`user_roles` table)

| Role | Description |
|---|---|
| `admin` | ACM VNIT system admin. Super-user. Bypasses all permission checks. |
| `council_member` | Student Council (14 members). Governs the common campus feed, clubs, and Student Mentors. |
| `student_mentor` | Student Mentor. Appointed by Student Council; manually selects mentees and posts mentorship updates. |
| `student` | Every registered user. Auto-assigned on signup. |
| `club_member` | Belongs to a club. Scoped to a club UUID. Clubs report directly to SC. |

### Tier 2 — Department level (`department_council_members` table)

Each department has its own council. The `post` field is a free-text string — DR/ADR can create any sub-post without a schema change.

| `post` value | Role | Managed by |
|---|---|---|
| `dr` | Department Representative | Student Council / Admin |
| `adr` | Additional Department Representative | Student Council / Admin |
| `cr` | Class Representative | DR or ADR of that department |
| `tnp_rep` | TNP / Placement Representative | DR or ADR |
| `sports_secretary` | Sports Secretary | DR or ADR |
| *(any string)* | Custom dept council sub-post | DR or ADR |

First-year CRs (who have no department council above them yet) are stored in `user_roles` with `role = 'class_rep'` instead.

### Tier 3 — Club level (`club_members` table)

Clubs are **institute-wide** bodies reporting directly to the Student Council — not to any individual department.

| `role` | `can_post` | `can_manage_members` |
|---|---|---|
| `head` | ✓ | ✓ |
| `core_member` | ✓ | ✗ (upgradeable by head) |
| `member` | ✗ | ✗ |

A club head can delegate `can_post` or `can_manage_members` to any member without changing their `role` label.

### Who governs what

| Channel | Governed by | SC involved? |
|---|---|---|
| Campus feed (`posts`) | Student Council approves/rejects all submissions | ✓ SC only |
| Class group feed | CR of that class posts directly | ✗ |
| Department group feed | General department council posters (TNP/Sports-only reps use dedicated feeds) | ✗ |
| TNP feed | TNP Rep of that dept; visible within that dept | ✗ |
| Sports feed | Sports Secretary of that dept; visible within that dept | ✗ |
| Intramural feed | Admin posts; visible to first-year students | ✗ |
| Club feed | Club head or core_member | ✗ |
| Mentor feed | Student Mentor posts directly to their manually selected mentees | ✗ |

### How roles are assigned on launch day

```
Step 1 (manual, Supabase Studio)
  → Insert one row into user_roles: (admin_uuid, 'admin', NULL)
  → This is the only manual DB step ever needed.

Step 2 (Admin in-app)
  → Assign 'council_member' to the 14 SC members.

Step 3 (SC in-app)
  → Assign DR and ADR for each department via department_council_members.
  → Assign club heads to club_members (clubs report directly to SC).
  → Assign Student Mentors via user_roles (role = 'student_mentor').

Step 4 (DR / ADR in-app)
  → Assign TNP Rep, Sports Secretary, CR for their own department.
  → Each gets can_post = true; DR/ADR also get can_manage_members = true.

Step 5 (Club Heads in-app)
  → Add core members; optionally grant can_post / can_manage_members.

Step 6 (All students)
  → Sign up with @students.vnit.ac.in email → auto-assigned 'student' role.
```

---

## Getting started (development)

### Prerequisites

- Flutter SDK `>= 3.27.0` — verify with `flutter --version`
- Android Studio with Android SDK 34+ (for emulator)
- A Supabase project (free tier works) or local Supabase CLI

### 1. Clone and install

```bash
git clone <repo-url>
cd Target15
flutter pub get
```

### 2. Configure environment

```bash
cp .env.example .env
```

Edit `.env`:

```env
SUPABASE_URL=
SUPABASE_ANON_KEY=
```

Fill both values from your Supabase project's API settings before running the app.
> **Never** put the `service_role` key here. Only the public anon key belongs in the Flutter client.

### 3. Apply migrations

Run the following files in order in your Supabase SQL Editor (or `supabase db push` via CLI):

```
supabase/migrations/20261011000001_core_schema.sql
supabase/migrations/20261011000002_auth_trigger_and_domain_enforcement.sql
supabase/migrations/20261011000003_role_helpers_and_rls.sql
supabase/migrations/20261015000001_lost_found.sql
supabase/migrations/20261015000002_lost_found_contact_detail.sql
supabase/migrations/20261016000001_communities.sql
supabase/migrations/20261017000001_campus_posts_and_approvals.sql
supabase/migrations/20261018000001_campus_notifications.sql
supabase/migrations/20261019000001_class_dr_and_adoption.sql
supabase/migrations/20261201000001_media_attachments_links.sql
supabase/migrations/20261206000001_department_council_members.sql
supabase/migrations/20261206000002_dept_council_helpers.sql
supabase/migrations/20261206000003_group_posts_rls_update.sql
supabase/migrations/20261206000004_app_releases.sql
supabase/migrations/20261208000001_allow_role_account_domain.sql
supabase/migrations/20261210000001_club_head_management.sql
...
supabase/migrations/20261217000001_student_mentor_enums.sql
supabase/migrations/20261217000002_student_mentors.sql
```

### 4. Seed dev data

Run `supabase/seed.sql` to populate:
- 9 VNIT departments (CSE, ECE, EEE, MECH, CIVIL, CHEM, MME, MINING, ARCH)
- Sample class sections (year 1–4)
- 5 active clubs (ACM VNIT, IEEE, E-Cell, Octaves, Halla Bol)
- Test users with admin, council, CR, sports_secretary, and student roles

### 5. Login & Role Assignment (per AUTH_AND_ROLES_GUIDE.md)

Every person — student, CR, DR, Club Head, SC member — has **one account** and signs in on the **Student tab** with their college email (`@students.vnit.ac.in` / `@vnit.ac.in`) via OTP + password. Nothing special happens at signup: everyone starts as a plain student.

**Position powers are added to the same identity after onboarding:**

1. Admin/SC opens the Council Dashboard, finds the person, and assigns their post (DR, ADR, CR, TNP Rep, Sports Sec) or Club Head.
2. That inserts one row in `department_council_members` / `club_members` / `user_roles`.
3. The app's Realtime streams pick it up instantly — the Compose button, dashboards, and role badges appear without re-login. Removing the row removes the powers just as instantly.

**Role tab (hidden "Admin / System login"):** used only by the ACM VNIT admin system account (`@roles.collegebuddy.vnit`) and the rare SC member who is not an enrolled student. If a teammate asks "should I use the Role tab?" the answer is almost always no.

A **Student** view toggle on role dashboards (and the Roles sheet in the app bar) lets position holders browse the app as a plain student with no elevated post or delete controls (local UI only, no server change).

### 6. Dev mode login

The app has a built-in dev bypass. Use these credentials on the login screen:

```
Email:    testuser@students.vnit.ac.in
Password: TestUser@123
```

This skips Supabase auth entirely and loads a hardcoded dev profile. The `isCouncilMemberProvider` forces `true` in dev mode so the full council UI is testable.

---

## Running the app

```bash
flutter devices          # List connected devices / emulators
flutter run              # Run on the first available device
flutter run -d emulator  # Run on a specific emulator
```

---

## Testing

```bash
flutter test             # Run all unit + widget tests
flutter analyze          # Static analysis
```

Tests cover:
- `UserRolesState` permission helpers
- `RoleIdMapper` normalization/validation & Role vs. Student sign-in isolation
- Role login UI states (loading, generic error, connection error)
- Profile loading/ensuring on Supabase auth state changes and `/profile/edit` flow
- Route redirect logic (unauthenticated → login, pre-onboarding → onboarding)
- Role-gated widget rendering via `RoleGate`

---

## Building a release APK

### 1. Generate a keystore (one-time)

```bash
keytool -genkey -v \
  -keystore ~/vnit-college-buddy.jks \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -alias vnitkey
```

Store the `.jks` file and passwords in a secure vault — never commit them.

### 2. Create `android/key.properties`

```properties
storePassword=your_keystore_password
keyPassword=your_key_password
keyAlias=vnitkey
storeFile=/path/to/vnit-college-buddy.jks
```

### 3. Build

```bash
flutter pub get
flutter build apk --release
# Output: build/app/outputs/flutter-apk/app-release.apk

# Or split by ABI for smaller per-device downloads (~18 MB each)
flutter build apk --split-per-abi
```

---

## Environment variables

| Variable | Required | Description |
|---|---|---|
| `SUPABASE_URL` | ✓ | Your Supabase project URL |
| `SUPABASE_ANON_KEY` | ✓ | Supabase public anon key (safe for client) |

Can also be passed at build/run time:

```bash
flutter run \
  --dart-define=SUPABASE_URL="$SUPABASE_URL" \
  --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY"
```

---

## Docs

| Document | Description |
|---|---|
| [`ROLES_AND_FEATURES.md`](./ROLES_AND_FEATURES.md) | Complete per-role feature guide — what every position can see and do |
| [`LAUNCH_GUIDE_AND_USER_MANUAL.md`](./LAUNCH_GUIDE_AND_USER_MANUAL.md) | Pre-launch checklist, APK build & signing, Supabase production setup |
| [`College_Buddy_PRD.md`](./College_Buddy_PRD.md) | Original product requirements document |
