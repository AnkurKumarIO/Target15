# College Buddy – Phase 1: Core Platform

Official VNIT Nagpur campus mobile application built to replace WhatsApp announcements for clubs, academics, sports, and official council notices.

Collaboratively designed and delivered by **Student Council VNIT** & **ACM VNIT**.

---

## 📱 Tech Stack

- **Framework:** Flutter (3.47+ stable), Dart (3.13+)
- **Architecture:** Feature-first layered architecture with Riverpod & GoRouter
- **State Management:** `flutter_riverpod` (v2.6)
- **Navigation:** `go_router` (v14.6) with authentication & onboarding redirects
- **Backend / Database:** Supabase (PostgreSQL with Row Level Security, Auth OTP, Functions & Triggers)
- **Target Platform:** Android first (Mobile only)

---

## 🏗️ Architecture & Folder Conventions

```text
lib/
├── core/                         # Shared foundation reused across features
│   ├── constants/                # Design tokens: app_colors, app_spacing, app_text_styles
│   ├── env/                      # AppEnv reader (.env / --dart-define)
│   ├── router/                   # GoRouter config with auth & onboarding redirects
│   ├── supabase/                 # Supabase client provider & auth streams
│   ├── theme/                    # Material 3 light & dark themes, ThemeProvider
│   ├── utils/                    # Validators (email domain, roll number, OTP)
│   └── widgets/                  # Shared UI widgets (AppButton, AppTextField, LoadingView, etc.)
│
├── features/                     # Domain modules
│   ├── auth/                     # Official email OTP login, verification, and logout
│   ├── profile/                  # Mandatory onboarding & profile view/edit
│   ├── roles/                    # AppRole enum, user_roles state, and RoleGate widget
│   ├── shell/                    # AppShell (3 bottom nav tabs + top bar) & Settings
│   ├── main_page/                # [Phase 2 placeholder] Official notices & approval queue
│   ├── communities/              # [Phase 3 placeholder] Clubs, Academics, Sports
│   └── lost_found/               # [Phase 4 placeholder] Lost & Found item reports
│
└── main.dart                     # App bootstrap
```

---

## 🚀 Getting Started

### 1. Prerequisites
- **Flutter SDK**: `>= 3.27.0` (Verify with `flutter --version`)
- **Android SDK / Emulator**: Android Studio installed with Android SDK 34+
- **Supabase**: A free Supabase cloud project or local Supabase CLI

### 2. Configure Environment Variables
Copy the example environment file:
```bash
cp .env.example .env
```
Open `.env` and fill in your Supabase credentials:
```env
SUPABASE_URL=https://your-project.supabase.co
SUPABASE_ANON_KEY=your-anon-public-key
ALLOWED_EMAIL_DOMAIN=vnit.ac.in
```
> **Security Notice**: Never put the `service_role` key in `.env` or anywhere in the Flutter client code!

You can also pass environment variables at build/run time via `--dart-define`:
```bash
flutter run \
  --dart-define=SUPABASE_URL=https://your-project.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=your-anon-key \
  --dart-define=ALLOWED_EMAIL_DOMAIN=vnit.ac.in
```

### 3. Apply Supabase Database Migrations
Execute the migrations in order in your Supabase SQL Editor or via Supabase CLI (`supabase db push`):

1. `supabase/migrations/20261011000001_core_schema.sql`:
   - Creates `departments`, `classes`, `profiles`, `clubs`, `club_members`, and `user_roles`.
2. `supabase/migrations/20261011000002_auth_trigger_and_domain_enforcement.sql`:
   - Enforces the allowed college email domain (`@vnit.ac.in`) before signup.
   - Automatically provisions `profiles` and assigns default `'student'` role upon successful signup.
3. `supabase/migrations/20261011000003_role_helpers_and_rls.sql`:
   - Role functions: `has_role()`, `is_council_member()`, `is_class_rep_of()`, `is_admin()`.
   - Enables Row Level Security (RLS) on all tables.

### 4. Seed Development Data
Run `supabase/seed.sql` in your SQL Editor to populate:
- VNIT Departments (CSE, ECE, EEE, MECH, CIVIL, CHEM, MME, MINING, ARCH)
- Sample year 1–4 class sections
- Active campus clubs (ACM VNIT, IEEE, E-Cell, Octaves, Halla Bol)
- Sample test roles

---

## 🧪 Testing & Code Quality

Run tests:
```bash
flutter test
```
- Includes unit tests for `UserRolesState` helper methods (`hasRole`, `isCouncilMember`, `isClassRepOf`, `isAdmin`).
- Includes widget tests verifying unauthenticated route redirection to `LoginScreen`.

Run static analysis:
```bash
flutter analyze
```

---

## 🏃 Run on Device / Emulator

Ensure an Android emulator or USB-connected Android device is running:
```bash
flutter devices
flutter run
```
