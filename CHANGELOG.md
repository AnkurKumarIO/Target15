# College Buddy

## 1.0.48
- Jump to management tabs from the Student Council and Admin overviews. Role dashboards now keep Student View, notifications and Profile together. Sign out from Profile.
- Student pages and dashboards have fewer repeated headings. Campus posts, group announcements and Lost & Found now share a consistent layout.
- Search stays within reach while you scroll through Saved Items and rosters. Dashboard cards and tabs adapt to smaller screens and larger text, and feeds stay centered on tablets.

## 1.0.47
- Search from the feed heading below each introduction. Search stays within reach as you scroll, and opening it keeps the timetable and other page details available.
- Class notices now has a single heading. TNP posts appear under **Opportunities & Notices**, and the club directory shows the total number of clubs above search.

## 1.0.46
- Search campus announcements, class and department notices, TNP, sports, club posts and both mentor feeds. Home search works with club, date and post-type filters.
- Search Lost & Found by item, description, category or location while keeping the selected Lost or Found filter.

## 1.0.45
- Browse clubs by category, search names and descriptions, or filter by Following. SC and Admin can set categories from the Clubs tab.
- Bookmark posts, documents and links privately. Open **Saved Items** from the student drawer to search and filter by source, type or date saved. Event RSVP now uses a calendar icon.

## 1.0.44
- First- and second-year students can read updates from their year’s mentors across departments under **Mentorship → Common Feed**, even before getting a personal mentor.

## 1.0.43
- Students must confirm a section when one is available. CRs can track missing sections and review section changes from their dashboard.
- Student Council and Admin dashboards now include shortcuts to every section, action counts and a compact department registration summary.
- DRs can appoint department mentors, distribute students evenly, change individual assignments and delegate mentorship to an ADR.
- First-year students keep their mentor through second year. Mentors can view their assigned group and publish updates.
- Student Council and Admin can view mentor names by department.

## 1.0.42
- Sign in with your VNIT Google account. The app no longer uses email links, OTPs or separate passwords.

## 1.0.41
- Club heads can search beyond the first 90 followers when adding members.
- Lost and Found now loads posts, comments and likes beyond the first 1,000 records.
- Android updates check the download address and file size before installation.

## 1.0.36
- Removed menu and account role sections that are no longer part of the app.

## 1.0.32
- Fixed an issue that prevented some Android phones from detecting new updates.
- The app checks for updates again when your connection returns.
- Signed-in users can read saved class, department and placement notices when the app cannot verify their roles offline.

## 1.0.31
- Campus announcements now load in smaller batches as you scroll.
- Read recent class, department and placement notices offline for up to 24 hours.
- Choose which categories send phone alerts while keeping all messages in your inbox.
- Added private attachment access and a 5 MB PDF upload limit.
- Android now asks for installation permission only when updating the app.
- Added a System Health tab for administrators.

## 1.0.30
- Added Student Mentor role appointed by Student Council.
- Mentors get a dedicated dashboard with Overview, Members (manual mentee selection), and Posts tabs.
- Mentees can view their assigned mentor and mentorship updates from My Mentor in the drawer.
- Role holders can toggle cleanly between their role dashboard and normal Student View.

## 1.0.29
- Release APKs are now split by device architecture so updates download a smaller device-specific file.
- The updater detects ARM64, ARMv7, and x86_64 devices, with a universal APK fallback.

## 1.0.24
- Tightened bottom navigation bar border spacing for a cleaner dock appearance.

## 1.0.23
- Choose your VNIT account when you tap Continue with Google.
- Google sign-in now skips password setup. New users complete their profile, and returning users go to their dashboard.
- Improved sign-in when returning from the browser on Android and iOS, including when the app was closed.
- Cancelling Google sign-in returns you to the login screen. Failed attempts now show clearer guidance.

## 1.0.22
- Students can now tap **Continue with College Google** on the sign-in tab to authenticate with their institutional Google account (OAuth 2.0 + PKCE via Supabase).
- College-email-only registration stays enforced server-side; personal Google accounts are refused with a clear message. Email-link and password sign-in remain available.
- iOS now registers the `collegebuddy` callback scheme so OAuth redirects reopen the app.
- On web the College Google flow navigates the current tab, and rejected OAuth callbacks (e.g. personal Google accounts hitting the college-email rule) return to the login screen with a clear message instead of hanging.

## 1.0.21
- Campus posts are now authored by the dashboard they come from: the composer has no "Post as" picker, Student Council publishes directly, and every other route requests Council approval.
- DR/ADR dashboards gained a "Post in main feed" action that submits a campus-wide request for Council approval.
- Club heads and posting core members can send a "Post campus announcement" from the club dashboard, attributed to their club.
- The Home feed and normal student views are read-only: the "+" post shortcut and per-card delete option are gone from there.
- Post deletion and editing live on moderation surfaces only (Council/Admin feed tab, Approvals, My Posts, post details).

## 1.0.20
- Targeted year posts now appear only in the matching student year feed.
- DR/ADR Council messages are scoped to their recipients and hidden from Student View.
- DR/ADR audience options now show their assigned department and post; enrollment numbers remain optional.

## 1.0.19
- Fixed the floating navigation outline being painted over by the navigation bar.

## 1.0.18
- Fixed the floating navigation bar border so the outline displays cleanly around all corners.

## 1.0.17
- Added ACM VNIT credits to the launch and sign-in screens.
- Open About College Buddy from Settings or the sign-in screen to see the development team, help and privacy information.
- Admins can manage development team and contributor profiles from the new Team tab.

## 1.0.16
- Added a local **Attendance Tracker** in the hamburger menu with Home and Mark Attendance tabs, read-only subject attendance calendars, 75% low-attendance highlights, reversible Present/Absent marking, and a floating oval Add Subject button (max 10 subjects, stored locally on device).
- Refined the floating bottom navigation bar height, corner radius, and icon size so tabs look balanced on phone screens.

## 1.0.15
- Added clearer error messages, connection status and retry controls.
- Improved dashboard access when club roles are loading.
- Club pages now show the Instagram button even when a link has yet to be added.

## 1.0.14
- Added a Main Feed tab to Student Council and Admin dashboards for creating campus posts and deleting published posts.
- Added Instagram links to club pages. Club heads can edit their club’s link.
- Introduced Obsidian Gold dark mode with charcoal cards, champagne gold accents and warmer dashboard banners.
- Updated the dark mode logo on the Android launch screen, opening animation, app header and loading screens.
- Preserved the Heritage Gold light theme and colour-coded role badges.

## 1.0.13
- Student Council members can send announcements to selected DRs and ADRs or to all department representatives.
- DRs and ADRs can read these posts in **Council Messages** on their dashboard. Bell notifications and enabled phone alerts open the relevant post.
- Fixed the database upgrade from single to multiple recipients.

## 1.0.12
- Added a **Student Council** option inside the student hamburger menu displaying all council members in hierarchy order (General Secretaries at top, followed by Secretaries & Office Bearers) with profile photos.

## 1.0.11
- Student Council appointments now require selecting a Post (e.g. General Secretary Male/Female, Secretaries, or custom Others).
- Added exclusive Student Council profile picture uploads (in the SC dashboard and SC profile view), appointment inbox notifications, and a login reminder banner/alert until uploaded.
- Pressing Back from non-Home tabs returns to the Home tab before exiting the app.

## 1.0.10
- Student Council posts can now be targeted to specific audiences (everyone, first-, second- or third-year students across departments, or all DRs and ADRs).
- Adoption tracker now shows honest registration counts — total registered, joined this week, joined this month, and latest registration — instead of a fictitious "enrolled vs pending" figure.
- Profile screen now opens as a full-screen standalone view when navigated to from Settings, role dashboards, and other screens outside the main tab shell.

## 1.0.9
- Added icon-only device download buttons for PDFs, images, and videos.
- Moved Sports to the 4th tab, Profile to the 5th tab, and Lost & Found into a new top-right hamburger drawer with Settings and Log Out.
- Restyled the bottom navigation bar as a floating oval pill and fixed View Profile navigation from Settings and role dashboards.

## 1.0.8
- Club heads and delegated core members now have a dashboard with club statistics, members and posts.
- Search the roster by name, roll number or email and filter by core membership.
- Open a single club directly or choose from an alphabetical list of clubs you manage in each role.

## 1.0.7
- Clubs are listed in alphabetical order.
- Department notices can now only be deleted from the DR Dashboard, not in Student View.

## 1.0.6
- New posts show the author's name and verified posting role.
- Authors with multiple eligible roles can choose which role to display before posting.
- CRs and ACRs can delete announcements from other representatives in their assigned class.

## 1.0.5
- Class / Section selection is now optional during first-time signup onboarding.
- Notifications support swipe-to-delete, multi-select delete, and clear all with Undo.

## 1.0.4
- The launch screen now displays the VNIT building in a short animation.
- The update screen shows the release date, download size and changes in each release.
- Download progress now includes the amount downloaded.
