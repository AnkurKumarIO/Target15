# College Buddy (VNIT Nagpur) – Pre-Launch & User Manual

**Owner:** Student Council VNIT & ACM VNIT  
**Version:** 1.0.0 (Phase 1–3 Complete)  
**Target Platforms:** Android APK (Direct Distribution & Self-Updating)

---

## Table of Contents
1. [Pre-Launch Requirements Checklist](#1-pre-launch-requirements-checklist)
2. [In-App Direct APK Auto-Update Architecture](#2-in-app-direct-apk-auto-update-architecture)
3. [Release APK Build & Signing Process](#3-release-apk-build--signing-process)
4. [Supabase Cloud Configuration & Production Setup](#4-supabase-cloud-configuration--production-setup)
5. [User Role Matrix & Feature Guide](#5-user-role-matrix--feature-guide)
   - [Student](#51-general-student)
   - [Class Representative (CR / ACR)](#52-class-representative-cr--acr)
   - [Class Department Representative (Class DR)](#53-class-department-representative-class-dr)
   - [Club Head / Authorized Poster](#54-club-head--authorized-club-poster)
   - [Sports Secretary](#55-sports-secretary)
   - [Student Council Member (14 Core Members)](#56-student-council-member-14-core-members)
   - [System Administrator (ACM VNIT)](#57-system-administrator-acm-vnit)
6. [Operational Safeguards & Best Practices](#6-operational-safeguards--best-practices)

---

## 1. Pre-Launch Requirements Checklist

Before sharing the APK with the general student body, ensure the following steps are completed:

- [ ] **Apply All Database Migrations:** Run all 15 SQL migrations in your live Supabase project.
- [ ] **Configure Storage Buckets:** Create `lost-found-images`, `posters`, `communities`, and `app-releases` in Supabase Storage with public read access. The `attachments` bucket is provisioned by migrations; apply `20261211000002_allow_video_attachments.sql` to enable video uploads up to 15 MB.
- [ ] **Custom SMTP Setup:** Connect VNIT / Google Workspace SMTP on Supabase to prevent the default 3 emails/hour rate limit.
- [ ] **Allowed Auth Domains:** Confirm `@students.vnit.ac.in`, `@vnit.ac.in`, and `@roles.collegebuddy.vnit` (for Role-holder accounts) are permitted in the `validate_user_email_domain()` trigger (`20261208000001_allow_role_account_domain.sql`).
- [ ] **Seed Council & DR Roles:** Assign initial Council (14 members) and CR/DR roles in `public.user_roles`.
- [ ] **Android App Icons & Permissions:** Ensure camera, internet, and storage permissions are set in `AndroidManifest.xml`.
- [ ] **Build Release Signed APK:** Compile a release-mode APK signed with a production keystore.

---

## 2. In-App Direct APK Auto-Update Architecture

When distributing the app as a direct APK rather than through the Play Store, the app needs to check for newer versions and update itself smoothly.

### Workflow Diagram

```text
┌──────────────────────┐             ┌─────────────────────────┐
│  Mobile App on Launch │             │  Supabase / Releases DB │
└──────────┬───────────┘             └────────────┬────────────┘
           │                                      │
           │ 1. Query latest release metadata     │
           │─────────────────────────────────────>│
           │                                      │
           │ 2. Return version_code, apk_url      │
           │<─────────────────────────────────────│
           │
     ┌─────┴─────────────────────────┐
     │ Is remote version > local?   │
     └─────┬─────────────────────────┘
           │
    [Yes]  ├──────────────────────────────────────────────┐
           │                                              │
           ▼                                              ▼
 3. Show Update Dialog                         [If Mandatory]
    "New version v1.0.1 available!"              Block app usage
    - Release notes displayed                    until update applied
           │
           │ 4. Tap "Update Now"
           ▼
 5. Download APK in background via Storage URL
           │
           ▼
 6. Trigger Native Android Package Installer (Intent)
```

### Database Schema for Releases

Execute in Supabase SQL Editor:

```sql
CREATE TABLE IF NOT EXISTS public.app_releases (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    version_code INT NOT NULL,            -- e.g. 2
    version_name TEXT NOT NULL,           -- e.g. '1.0.1'
    apk_url TEXT NOT NULL,                -- Public URL to the APK file
    release_notes TEXT NOT NULL,          -- What was changed/fixed
    is_mandatory BOOLEAN DEFAULT false,   -- Force update before opening app
    created_at TIMESTAMPTZ DEFAULT now()
);

-- Enable public read for all authenticated users
ALTER TABLE public.app_releases ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Anyone can read app releases"
    ON public.app_releases FOR SELECT TO authenticated USING (true);
```

---

## 3. Release APK Build & Signing Process

### Step 1: Generate an Android Release Keystore (One-Time)

Run in your terminal:
```bash
keytool -genkey -v -keystore ~/vnit-college-buddy.jks -keyalg RSA -keysize 2048 -validity 10000 -alias vnitkey
```
*(Store the keystore file and passwords in a secure vault).*

### Step 2: Configure Keystore in `android/key.properties`

Create a file named `key.properties` inside the `android/` directory:
```properties
storePassword=your_keystore_password
keyPassword=your_key_password
keyAlias=vnitkey
storeFile=/Users/ankurkumar/vnit-college-buddy.jks
```

### Step 3: Compile the Release APK

Run from the project root:
```bash
# 1. Ensure dependencies are resolved
flutter pub get

# 2. Build the universal Release APK (easiest for distribution)
flutter build apk --release

# OR 3. Build split APKs (smaller file size, ~18 MB per CPU architecture)
flutter build apk --split-per-abi
```

The output file is generated at:
```text
build/app/outputs/flutter-apk/app-release.apk
```

---

## 4. Supabase Cloud Configuration & Production Setup

### A. Apply Migrations in Chronological Order

1. `supabase/migrations/20261011000001_core_schema.sql`
2. `supabase/migrations/20261011000002_auth_trigger_and_domain_enforcement.sql`
3. `supabase/migrations/20261011000003_role_helpers_and_rls.sql`
4. `supabase/migrations/20261015000001_lost_found.sql`
5. `supabase/migrations/20261015000002_lost_found_contact_detail.sql`
6. `supabase/migrations/20261016000001_communities.sql`
7. `supabase/migrations/20261017000001_campus_posts_and_approvals.sql`
8. `supabase/migrations/20261018000001_campus_notifications.sql`
9. `supabase/migrations/20261019000001_class_dr_and_adoption.sql`
10. `supabase/migrations/20261201000001_media_attachments_links.sql`
11. `supabase/migrations/20261206000001_department_council_members.sql`
12. `supabase/migrations/20261206000002_dept_council_helpers.sql`
13. `supabase/migrations/20261206000003_group_posts_rls_update.sql`
14. `supabase/migrations/20261206000004_app_releases.sql`
15. `supabase/migrations/20261208000001_allow_role_account_domain.sql`

### B. Provisioning Role-Holder Login Accounts
Official position holders can log in via the **Role** tab on the login screen using an assigned short ID and password:
1. Ensure `20261208000001_allow_role_account_domain.sql` has been applied so `auth.users` accepts `@roles.collegebuddy.vnit`.
2. Create the user in **Supabase Dashboard → Authentication → Users** with email `<id>@roles.collegebuddy.vnit` and a password (or via Admin API). The app maps the typed ID via `RoleIdMapper` (`roles.collegebuddy.vnit`).
3. Assign their position rows in `public.user_roles`, `public.department_council_members`, and/or `public.club_members`.

### C. Configure Custom SMTP Email Provider

By default, Supabase caps OTP sign-up emails at **3 emails per hour**. For a campus rollout of 5,000+ students, you must configure a custom SMTP server:
1. Open **Supabase Dashboard** → **Project Settings** → **Authentication**.
2. Scroll to **SMTP Settings** and toggle **Enable Custom SMTP**.
3. Fill in VNIT's Google Workspace SMTP or an email delivery service (Resend, SendGrid, Amazon SES):
   - **Sender email:** `no-reply@students.vnit.ac.in`
   - **Host:** `smtp.gmail.com`
   - **Port:** `587`
   - **User:** Your Google Workspace service account
   - **Password:** App password generated from Google Security settings

---

## 5. User Role Matrix & Feature Guide

| Feature / Capability | Student | CR / ACR | Class DR | Club Head | Sports Sec | Council (14) | Admin |
|---|:---:|:---:|:---:|:---:|:---:|:---:|:---:|
| Official Email OTP Login & Profile | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| Browse Campus Announcements & Filter | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| Event RSVP & Venue Change Alerts | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| Read Own Class Announcements | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| Post Class Notices (No Council Review) | ❌ | ✅ | ❌ | ❌ | ❌ | ❌ | ✅ |
| Class Adoption Roster & Login Tracker | ❌ | ✅ | ✅ | ❌ | ❌ | ✅ | ✅ |
| One-Tap WhatsApp Reminder Nudge | ❌ | ✅ | ✅ | ❌ | ❌ | ✅ | ✅ |
| Submit Events/Recruitments to Main Feed | ❌ | ❌ | ❌ | ✅ (Pending) | ❌ | ✅ (Direct) | ✅ |
| Council Review Queue (Approve/Reject) | ❌ | ❌ | ❌ | ❌ | ❌ | ✅ | ✅ |
| Post Official Sports & Intramural Notices| ❌ | ❌ | ❌ | ❌ | ✅ | ✅ | ✅ |
| Lost & Found (Search, Report, Match) | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |
| Notification Center with Unread Badge | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |

---

### 5.1. General Student
- **Sign In & Onboarding:** Signs in with `@students.vnit.ac.in`. Verifies OTP, sets password, selects Department (CSE, ECE, Mech, etc.), Year (1–4), and Section (A/B).
- **Home Feed:** Browses verified college notices, fest events, and recruitment drives. Uses category filters (**Events**, **Notices**, **Recruitments**) and date picker. Can RSVP to events to track headcounts.
- **Academics:**
  - **Class Tab:** Views class-specific timetable shifts, lab updates, and teacher notices strictly for their section.
  - **Department Tab:** Views department fests and conferences.
  - **TNP Tab:** Views placement drives and eligibility criteria for their department.
- **Clubs:** Follows campus clubs (ACM, IEEE, Octaves, E-Cell) to populate their personalized feed.
- **Sports:** Views trials, selections, and tournament updates for their department (first-year students also see the **Intramural** tab).
- **Lost & Found:** Reports lost or found items with photos, tags custody locations, searches items, and receives auto-match alerts.
- **Notifications:** Bell icon in top bar alerts the student to venue/time changes on RSVPed events or L&F matches.

---

### 5.2. Class Representative (CR / ACR)
- **All Student Capabilities +**
- **Publish Class Announcements:**
  - Navigates to **Academics** → **Class Tab** → Taps **Compose (+)**.
  - Types the message (e.g. *"Tomorrow's DSA lab will be held in Lab 204"*).
  - **Publishes immediately** without requiring Council approval.
  - **Guaranteed Privacy:** Row Level Security ensures only students in that section can view it.
- **Track Class Adoption:**
  - Taps the **"Class Adoption & Login Tracker"** top banner on their Class feed.
  - Sees how many students in their section have logged in (e.g. 52/68 joined).
  - Taps **"Copy WhatsApp Class Nudge"** to copy a pre-formatted reminder to paste into the class WhatsApp group.

---

### 5.3. Class Department Representative (Class DR)
- **Rollout Champion:**
  - Accesses the **Class Adoption Roster** (`/adoption`) from Settings or the Class feed banner.
  - Views the complete student roster: who has created an account and completed onboarding vs who is pending.
  - Follows up with pending students until 100% of the class is on the platform.
  - Uses the **WhatsApp reminder generator** to post progress updates in batch chats.

---

### 5.4. Club Head / Authorized Club Poster
- **Submit Main Feed Announcements:**
  - Taps (+) on the Home screen.
  - Selects post type (**Event**, **Recruitment**, or **Notice**).
  - Fills in event title, venue, start/end dates, poster URL, and description.
  - Submits post → status enters `pending`.
- **Track Submissions ("My Posts"):**
  - Taps **"My Posts"** on the Home screen.
  - If approved by Council, sees post go live on the campus feed.
  - If rejected, receives an instant notification with the Council's specific feedback (e.g. *"Please add faculty advisor name"*). Can tap **Edit**, fix the issue, and resubmit without retyping.

---

### 5.5. Sports Secretary
- **Direct Sports Publishing:**
  - Opens **Sports** tab.
  - Posts directly to their department's **Sports** feed; posts are visible within that department and need no Council approval.
  - Cannot post to other departments' Sports feeds or the first-year **Intramural** feed (admin-only).

---

### 5.6. Student Council Member (14 Core Members)
- **Direct Main Feed Publishing:**
  - Any post submitted by a Council member bypasses the review queue and publishes immediately.
- **Council Approvals Queue (`/council/approvals`):**
  - When clubs submit announcements, Council members see a warning banner on the Home screen.
  - Opening the queue displays all pending submissions.
  - **Approve:** One-tap publishes to the campus feed and notifies the club head.
  - **Reject:** Prompts for a mandatory reason explaining why it was rejected or what changes are required. Automatically alerts the author with the reason.
- **Council Adoption Macro View:**
  - In the Adoption Dashboard, Council members can toggle the class dropdown across all 9 departments and years 1–4 to monitor university-wide rollout progress.

---

### 5.7. System Administrator (ACM VNIT)
- Super-user privileges across the entire application.
- Configures departments, classes, and initial role assignments in `public.user_roles`.
- Manages in-app release updates and monitors database health.

---

## 6. Operational Safeguards & Best Practices

1. **Pre-Seeding Authorized Club Posters:**
   Before opening club submissions, Council should collect the list of authorized club heads and insert them into `public.club_members` so only verified heads can submit posts.
2. **Never Distribute Service Role Keys:**
   Ensure the Supabase `service_role` key is **never** embedded in `.env` or client Dart code. Only the public `SUPABASE_ANON_KEY` should be included.
3. **Backup Database Before Launch:**
   In Supabase Dashboard → **Database** → **Backups**, take a manual snapshot before the campus-wide rollout.

