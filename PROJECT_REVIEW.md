# College Buddy | Project review and notification delivery plan

14 December 2026 · Target15 · commit `0cc6080` · app `1.0.3+8`

## 1. Release decision

**Keep the bell, correct its coverage, then pilot Android push with approval decisions.** A student granting Android permission today still has no app push sender. Enabling Supabase Realtime can improve updates while connected. It cannot create missing events or deliver system alerts to a closed app.

An author can receive an approval record today. A student who RSVPs has a schedule change log but no corresponding inbox producer. A student who loses an item can have a match stored in a different table that the bell never queries. These are three different fixes. Start with an approval because it has a real producer, one known recipient and an existing destination.

**Review boundary.** I inventoried 335 tracked files, including 133 Dart files under `lib`, 25 migrations and 20 test files. I traced the main Flutter, Supabase, platform and release paths and compared them with the product and launch guides. This is a source and local test review of functionality, data consistency and operations. It does not certify every screen or endpoint, evaluate security vulnerabilities, or verify a deployed database, device delivery, store build or external project settings. Recommendations below are proposed changes. No runtime settings were changed.

| Local check | Result | Interpretation |
|---|---|---|
| `flutter test --no-pub -r expanded` | 94 passed | Existing unit and widget suite using installed dependencies. No proof of live push or SQL execution. |
| `flutter analyze --no-pub` | 98 diagnostics, no errors, 4 warnings, 94 informational | 90 deprecated uses, three const suggestions and one final suggestion. Analyzer is not clean. |
| Migration inventory | 25 files, 24 distinct numeric versions | Verify migration history before adding another migration. |
| Notification tests | `test/unit/notifications_test.dart` | Model parsing, copying and routing. A custom route test only compares a string. It does not visit the destination. |

Paths below are relative to the repository. Short SQL filenames refer to files under `supabase/migrations`. P0 blocks the relevant rollout, P1 belongs in the first release for that feature, P2 improves scale or maintenance.

## 2. What currently happens

| Path | Evidence | Result and correction |
|---|---|---|
| P0 · System alerts | `android/app/src/main/AndroidManifest.xml:7`, `lib/features/shell/presentation/screens/app_shell.dart:474`, `lib/features/update/presentation/update_checker.dart:33`, `pubspec.yaml`, `lib/main.dart:10–31` | The shell prompts for permission through the APK checker. No messaging SDK, installation registration, push worker or notification-open handler appears in this checkout. Remove the instant-alert promise until the pilot works. |
| P0 · Live bell | `lib/features/notifications/presentation/notifications_controller.dart:7–29`, `20261210000001_club_head_management.sql:101` | The initial query and live updates are distinct. Only club_members has an explicit publication addition in the checked-in migrations. Dashboard configuration may differ. Verify subscriptions as in §4. |
| P1 · Moderation | `20261018000001_campus_notifications.sql:28–64` | Only pending → approved and pending → rejected insert into notifications. The author gets /post/{id} or /my-posts. A directly approved insert and a submission waiting for review are separate events. |
| P1 · Event edits | `20261017000001_campus_posts_and_approvals.sql:116–149` | Venue, start and end changes write separate post_changes entries and increment one version. There is no corresponding RSVP alert producer. Use the final post version once per edit. |
| P1 · Lost & Found | `20261015000001_lost_found.sql:34–43,95–150`, `lib/services/post_service.dart:67–77,134–157,206–219` | The RPC writes lost_found_notifications for the lost owner using read_at. The bell streams notifications using is_read. A shared Dart decoder does not combine the two queries. Migrate as in §4. |
| P1 · Read state | `lib/features/notifications/data/notifications_repository.dart:15–50`, `presentation/screens/notifications_screen.dart:83–91,186–191` under the same feature | Both write methods discard errors. A failed write can look successful and live counts may lag. The separate, currently unused getNotifications helper returns samples on failure. Remove that fallback outside demo mode. |
| P1 · Unknown types and taps | `lib/models/notification_model.dart:8–25,64–83`, `lib/core/router/app_routes.dart` | An unknown type becomes a match, so a future class notice could open Lost & Found. Decode match and lost_found_match explicitly. Default to a neutral item, log the unknown type, and provide an inbox fallback. |
| P2 · Documentation | `README.md:34`, `LAUNCH_GUIDE_AND_USER_MANUAL.md:209,245`, `ROLES_AND_FEATURES.md:73` | The guides describe matches, event updates and resubmission as working. Publish a tested capability table for inbox, foreground refresh and background push separately. |

## 3. Which events should notify whom?

These are proposed product defaults. **Push always requires user opt-in and device permission.** “Offer” means enable that category after the user accepts the stated defaults. Keep a separate switch for each category. Ordinary feed activity should not produce campus-wide interruptions.

| Event and condition | Recipient and suggested default | Tap and duplicate rule |
|---|---|---|
| Submission becomes pending, including resubmission | Current eligible council reviewers. Inbox, optional grouped push | /council/approvals. One per review round per reviewer. Close the task when decided. |
| Pending becomes approved or rejected | Author. Inbox + offer push | Approved opens /post/{id}. Rejected opens /my-posts focused on that submission. Show feedback inside the app. One decision per round. |
| Approved campus notice, recruitment or event, including direct insert | Students subscribed to that category or club. Default to feed or daily digest. Reserve immediate campus alerts for explicitly designated official notices | /post/{id}. Combine overlapping subscriptions. Suppress a second publication message to the author. |
| Published event changes venue, start or end | Current RSVPs. Inbox + offer push | /post/{id}. Show old and new values together. One event per post version even when three fields change. |
| Cancellation | Current RSVPs. Inbox + offer push | Add explicit cancelled status and retained detail page first. Cancel future reminders. Do not infer a cancellation from an ordinary edit. |
| Scheduled reminder | Current RSVPs who enabled reminders. Suggest one hour before | /post/{id}. Key by event, schedule version, user and offset. Skip past times, withdrawals and cancelled events. |
| New published club community post | Followers via club_follows, except actor. Per-club opt-in | Add group detail route. Stop future sends on unfollow. Combine with a linked campus post only when they share an explicit origin ID. |
| Class announcement | Onboarded profiles in the exact class_id. Inbox + offer class push | Open the class item. No department-wide fallback for missing class. |
| Department notice | Current department_id audience. Inbox + optional push | /dept-notices or item. Group routine edits. |
| Training and placement (TNP) | Matching department and any explicit eligibility filter. Separate opt-in | /tnp or item. Add a structured deadline before scheduling deadline alerts. |
| Sports and intramural | Department sports subscribers or eligible first-year intramural subscribers, respectively | /sports-feed or /sports, then item. Check eligibility separately for the two feeds. |
| Possible Lost & Found match | Lost owner first, preserving the existing RPC's intent. Inbox + offer push | Add item comparison view. One per lost/found pair. Say “Possible match” until confirmed. |
| Comment on open Lost & Found item | Owner except own comments. Optional, group bursts | Open the item thread. No push for each like. Stop on resolution. |
| Role assigned, changed or removed | Affected person. Inbox, optional push | Refresh role state. Open profile on removal. Do not route to a removed dashboard. |
| Adoption follow-up | Designated class representative. Weekly summary only if accurate | Adoption dashboard. Use aggregate counts. People without an installation cannot receive an app push. |
| New app release | Eligible older Android installations. In-app prompt by default | Update screen. Once per newer build. Avoid duplicating the update dialog with a push. |

**Audience source.** Use the same criteria as the destination feed, evaluated server-side. See `communities_repository.dart:64–90,348–400` for follows and feed scopes and `role_provider.dart:590–629` for the three role sources. Evaluate eligibility when creating recipients and again before dispatch. Do not send old class alerts to newly enrolled students during a replay. Exclude the actor unless they are the intended recipient, as with a decision or a lost report matched at creation. Keep inbox history meaningful when a target disappears by showing “No longer available”.

## 4. Repair the inbox first

### A. Verify Realtime with two clients

In staging, compare the following read-only result to the tables actually streamed. A missing row is a configuration finding for that environment. A checked-in migration alone cannot establish the live state.

```sql
select schemaname, tablename
from pg_publication_tables
where pubname = 'supabase_realtime'
  and schemaname = 'public'
  and tablename in ('notifications','posts','group_posts','club_members',
                    'department_council_members','user_roles')
order by tablename;
```

In Supabase Publications, enable the required missing tables for Postgres Changes. Record the change in a migration that checks membership before adding a table. For example, only if missing, use `alter publication supabase_realtime add table public.notifications;`. Verify that the publication exists first. See [Supabase Postgres Changes](https://supabase.com/docs/guides/realtime/postgres-changes).

On device A submit a pending post, then keep the bell open. On B approve it. Check for one row, one live list addition and one badge increment without reload. Mark read on A and check a second session of the same author. Repeat while disconnected and reconnect. If no row exists, examine the transition and producer. If refresh alone works, investigate publication and subscription status. If the row appears but the count is wrong, inspect read state and pagination.

### B. Consolidate Lost & Found without replaying history

1. Add nullable source kind, source ID, related ID, event key and occurrence time to notifications. Add a unique index on (user_id, event_key) for populated keys. Retain target_route for older builds. Use a source-specific ID because a campus post and a lost item have different destination tables.
2. Establish a cutover marker. Temporarily mirror new legacy inserts into the common inbox in the same transaction. Use a deterministic legacy key derived from the original row ID so a backfill can safely overlap the mirror.
3. Backfill the original owner, title, body, post_id as source ID, created_at and `is_read = (read_at is not null)`. Check for owners without a matching profile because the two tables reference different parents. Reconcile exceptions and counts by owner and read state. Never enqueue historical sends.
4. Move the match RPC to one canonical write keyed by the lost and found IDs, with a compatibility projection for older clients if needed. Switch off the insert mirror in the same cutover. Reconcile read changes during overlap, with read winning. Keep legacy records until adoption and rollback checks pass.
5. Remove the separate notification fetch from FeedController.refresh. A notification fetch failure should not discard a successful post refresh. Test an old and a new client through the transition.

### C. Make reads and links reliable

Page by descending (created_at, id), initially 30 rows. Use a separate unread aggregate and a partial index on unread rows by user. Refresh on resume, reconnect and manual pull. Merge live changes by ID. Show a stale indicator on stream error instead of presenting zero as authoritative. Preserve the last good list.

Return a result from markAsRead and markAllAsRead. Update locally, reconcile with the server, retry transient failures and signal an unsaved change. Limit bulk read to the snapshot the person saw, using a server-issued cutoff. A new arrival during the operation must remain unread.

Use one tap resolver for bell and push. Wait for session restoration, onboarding and applicable role selection. Fetch the current person's inbox row by notification ID. Map type and source ID to a known route, refresh the relevant Riverpod provider, and open once. Add ID-based group and lost-item routes to app_router.dart. Until then, fall back to the correct feed. Never require a previously constructed widget object for a cold start.

## 5. Add background delivery

I recommend Android first because the repository ships an Android APK through GitHub Actions. Keep Supabase as the source of events and use Firebase Cloud Messaging (FCM) for transport. iOS and web can reuse the event pipeline after their client setup is tested.

### Data and processing design

| Proposed record | Minimum fields and invariant |
|---|---|
| notification_events | Unique event_key, kind, source_id, revision, actor, occurred_at, audience scope, due_at, expires_at. One durable event per business action. |
| notifications | Existing inbox plus event reference and typed source. One row per recipient and event even with multiple devices. |
| notification_preferences | User, category, optional club or scope, push enabled, digest option, quiet hours, IANA time zone. Define one global default and explicit overrides. |
| push_installations | Installation ID, current user, platform, unique current token, app build, permission, last_seen_at, disabled_at. Multiple installations per user. |
| push_deliveries | Unique (notification_id, installation_id), state, attempt count, next attempt, lease expiry, provider message ID, failure class, accepted_at. Index due jobs. |

**Write path.** Record the domain change and event in one database transaction. Never wait for Firebase in a post update. For the first pilot keep the current approval trigger as the single inbox writer and enqueue from new decision rows only. For larger audiences expand recipients asynchronously in bounded batches. When migrating moderation to the event pipeline, retire its old writer atomically. Do not leave both producers enabled.

**Example event rules** — pseudocode, not a migration.

```text
when a post first enters pending:
    increment review_round and enqueue review_requested(post, review_round)
when pending becomes approved or rejected:
    record decision(post, review_round, result) for author
when inserted approved or first transitions to approved:
    enqueue published(post, publication_round)
when old and new are approved events and schedule changed:
    enqueue event_updated(post, new.version) for eligible RSVPs
    invalidate unsent reminders for older schedule versions
    schedule future reminders for opted-in RSVPs
```

Use null-safe comparisons for venue, starts_at and ends_at. The existing version only tracks schedule edits, so it cannot distinguish repeated review rounds. Add a separate review counter. Handle new RSVPs and withdrawals independently of post edits. For a changed schedule at 17:00 IST moving to 18:00 IST, cancel the old 16:00 reminder and schedule 17:00 only if still in the future. Recheck the revision at send time.

**Dispatch.** Run a Supabase Edge Function or equivalent worker. Use a prompt invocation for new work plus a scheduled sweep for due reminders, retries and abandoned leases. [Supabase Cron](https://supabase.com/docs/guides/cron) supports scheduled jobs. A one-minute sweep alone can add nearly a minute of queue delay.

1. Claim a bounded batch of due jobs atomically using row locks with SKIP LOCKED and a lease. Commit before network calls. Reclaim expired leases after worker failure.
2. Recheck event validity, user association, current membership, RSVP, category settings and expiry. Suppress obsolete jobs. Defer quiet-hour jobs until the user's next allowed time if still relevant. Suggested initial quiet hours are 22:00–07:00 local, user editable.
3. Send via the [FCM HTTP v1 API](https://firebase.google.com/docs/cloud-messaging/send/v1-api) from the worker. Use server-side OAuth credentials. Keep provider credentials out of Flutter assets. Use a short generic preview and an opaque reference. Example after replacing the placeholders:

```json
{
  "message": {
    "token": "<current installation token>",
    "notification": {
      "title": "College Buddy",
      "body": "Your submission has an update."
    },
    "data": {
      "notification_id": "<inbox UUID>",
      "schema_version": "1"
    },
    "android": {
      "notification": { "channel_id": "reviews" }
    }
  }
}
```

4. Store the provider response per installation. Acceptance does not prove display or reading. Disable an unregistered token, respect Retry-After and back off with jitter for rate limits and temporary failures. Stop and surface configuration or payload errors. Cap retries by expiry and inspect exhausted jobs. See [FCM error handling](https://firebase.google.com/docs/cloud-messaging/error-codes).
5. Expect a worker crash after provider acceptance but before local acknowledgement. Unique database rows prevent duplicate jobs, while repeated external delivery remains possible. Deduplicate application handling by notification ID and use a stable display identifier where supported. Keep one unread item regardless of device count.

### Flutter and device setup

1. **Configure each environment.** Create separate staging and production Firebase registrations. Match Android application ID `in.ac.vnit.collegebuddy.college_buddy` from `android/app/build.gradle.kts:19`. Add firebase_core and firebase_messaging, run FlutterFire configuration for supported targets, and verify release CI includes the selected configuration. Follow [Firebase Flutter setup](https://firebase.google.com/docs/flutter/setup) and [FCM client setup](https://firebase.google.com/docs/cloud-messaging/flutter/get-started).
2. **Initialize once.** In main.dart initialize Firebase before using messaging, register any background handler as a top-level entry point, and attach a single session-aware coordinator above the shell. If messaging initialization fails, allow core feeds and the inbox to load. Do not add listeners in each dashboard.
3. **Replace the combined prompt.** Add Settings → Notifications with this-device status, topic switches, quiet hours, reminder lead time and a link to system settings. Explain a real benefit after an RSVP or follow. Request permission once through the messaging flow. Respect “Later” and denial. Keep the inbox available. Move install permission to the Android update action. In `permission_prompt.dart:17–57` the two requests currently share one sheet.
4. **Register the installation.** After sign-in and opt-in, obtain the current token and upsert the installation. Listen to onTokenRefresh, reconcile on resume, and record last seen. Detach on logout before ending the session, clear pending opens, and rebind on account switch. Handle offline logout by retrying detachment and using generic previews. Expire stale registrations per [Firebase token guidance](https://firebase.google.com/docs/cloud-messaging/manage-tokens).
5. **Android.** Keep the manifest permission. Create channels before the first send, for example reviews, academics, events, communities and lost_found. Use stable IDs that match the sender. Provide a suitable status icon. Test permission allowed, denied, channel muted and app notifications disabled.
6. **Foreground.** Handle onMessage by refreshing the inbox and showing one optional banner. Suppress it on the already-open item. Realtime and FCM must merge into the same item. **Background and closed app.** Use notification-plus-data for visible alerts. Avoid displaying a second local notification for a system-displayed message. Route onMessageOpenedApp and getInitialMessage through the same resolver. A background handler must not navigate. See [Flutter message handling](https://firebase.google.com/docs/cloud-messaging/flutter/receive).
7. **iOS and web.** For iOS configure the actual bundle ID, Push Notifications capability, relevant background modes and APNs key in Firebase. Wait for APNs registration before FCM token calls. Test a signed build on a physical device. Web requires a messaging service worker and web push key. Guard Android-only code before accessing Platform.isAndroid on web. Keep desktop inbox-only until each target is supported and tested.

## 6. Other project findings and remedies

| Priority and evidence | Failure mode | Method and acceptance test |
|---|---|---|
| P0 · Database rollout. Two migrations share `20261212000001` — allow_acr_class_posts and department_scoped_tnp_sports. README:213–221 and launch guide:151–158 stop early | Version tracking can collide and a manual setup can omit later changes | Compare applied history across environments. Give unapplied files unique ordered versions. For deployed differences use a forward reconciliation migration. Test both empty install and upgrade from a staging snapshot. Add a duplicate-prefix CI check. |
| P0 · Android updates. `android/app/build.gradle.kts:34–36`, `.github/workflows/build_apk.yml` | Release uses debug signing. Separate build machines can produce incompatible updates. CI deletes and recreates a same-version tag, while the app ignores equal builds | Establish a stable release signing identity, assess migration for installed builds, require increasing build numbers and immutable artifacts. Test an in-place upgrade from the distributed APK before announcing it. |
| P1 · Release source. `admin_repository.dart:304–326`, `app_update_service.dart:35–64`, `app_release_model.dart:75` | Admin writes app_releases. Client reads GitHub latest and parses mandatory status from prose. Admin publish/delete alone does not control that prompt | Choose one manifest. Recommended approach is for CI to publish the artifact, then register its immutable URL and build in app_releases. Have admin activate it and the client read the active row. Check older, equal, newer and withdrawn versions. |
| P1 · Platform and download recovery. `update_checker.dart:27–46`, `app_update_service.dart:65–121` | The prompt helper returns on non-Android native targets, but the subsequent GitHub APK check still runs. Download lacks an explicit stream timeout and guaranteed sink cleanup. Check failures look like no update | Gate the entire APK flow on supported Android devices. Add connection and idle timeouts, close in finally, remove partial files, validate completion and offer retry. Test an interrupted download and an iOS launch. |
| P1 · Review decisions. `campus_feed_repository.dart:158–174` | Approval and rejection update by ID alone. Concurrent reviewers can see misleading success, and the trigger only announces the first transition out of pending | Require pending and matching review round in an atomic decision operation. Check the returned row. Refresh on conflict. Race two reviewers and require one final decision, one notification and an “already reviewed” result. |
| P1 · Resubmission. `create_post_sheet.dart:195–219`, `campus_post_model.dart:144–151,224–239` | Editing copies the old status. No explicit rejected → pending action was found. Nullable fields using ?? retain prior values when cleared | Add “Resubmit for review” with a new round, clear prior decision fields while preserving audit history, and distinguish omitted from explicitly cleared fields. Verify reject → edit → resubmit → approve, including clearing venue and feedback. |
| P1 · RSVP accuracy. `campus_feed_repository.dart:87–116`, `campus_feed_providers.dart:271–290`, `campus_post_card.dart:28–60` | Raw post streams lack the joined RSVP rows used by detail. The card starts from model defaults. An attendee may see an empty count or try joining again | Fetch a paged summary with counts and the current user's RSVP flag. Use post and RSVP changes to refresh affected IDs. Make join/leave idempotent. Verify card and detail agree after restart and a second-device change. |
| P1 · Event clock. `create_post_sheet.dart:90`, `campus_post_model.dart:188–189,213–214,231–232`, `campus_feed_repository.dart:39–43` | Local picker values can serialize without offset. Date filtering uses raw components or a last second boundary | Define campus time as Asia/Kolkata for entry and display, store UTC instants and query half-open day ranges. Check 00:10 IST maps to 18:40 UTC on the previous date, including a device abroad. Validate end after start. |
| P1 · User-specific caches. `campus_feed_providers.dart:293–328`, `feed_provider.dart:162–167` | My Posts and details read the current client user without watching identity. A cached response can outlive a session or a remote decision | Watch currentUserProvider, key caches by user and target, dispose on logout and refresh on notification open. Test account A → logout → B without restarting. |
| P1 · Match correctness. `matching_service.dart:8–38`, `feed_provider.dart:75–94`, `20261015000001_lost_found.sql:120–145` | Client selects the first score ≥0.45 from loaded posts. Same category and location alone score 0.65. The same owner's item can be selected then rejected by the RPC after creation. A retry can duplicate a post | Exclude same owner, compare against current open candidates server-side, retain scored suggestions separately and let users confirm. Give creation a request ID. Retry matching independently. Test identical locations, stale items, two simultaneous submissions and RPC failure. |
| P1 · Adoption. `20261019000001_class_dr_and_adoption.sql:38`, `adoption_repository.dart:125–193` | Fixed enrollment of 68, sample rosters on error and sequential calls per class can mislead follow-up decisions | Use verified enrollment by class and one grouped summary query. Show unknown for missing denominators. Keep samples in demo fixtures only. Test an empty class, a class of 42 and a backend outage. |
| P2 · Feed scale. `post_service.dart:28–60`, `feed_provider.dart:60–62,99–133`, `communities_repository.dart:325–400` | Lost & Found fetches entire visible post, comment and like sets independently and refreshes after actions. Separate result limits can produce incomplete counts. Community streams omit joined names | Page posts, fetch aggregates for those IDs, load comments on demand, batch author names and update affected cards. Measure query count and scroll behavior with more rows than one server page. |
| P2 · Media. `media_upload_service.dart:38–78,97–128`, `post_service.dart:104–119` | Images are loaded into memory and uploads precede post insertion. A failed save can strand files | Check size before reading, cap aggregate selection, use bounded uploads and clean up unreferenced staged objects after a grace period. Test failing the final insert after two uploads. |
| P2 · Startup and CI. `lib/main.dart:10–24`, `.github/workflows/build_apk.yml` | Startup awaits configuration, backend initialization and preferences before rendering. CI uses floating stable Flutter and only runs tests on the release workflow | Provide recoverable startup feedback, use a fallback theme, pin the tested SDK and run analyzer, tests and migration checks on pull requests. Fix the four warnings first. Baseline deprecations and reduce them in a separate change. |

The analyzer warnings are at `lib/core/router/app_router.dart:93` (redundant null comparison), `clubs_screen.dart:2` and `manage_club_screen.dart:2` (duplicate imports), and `tnp_feed_screen.dart:42` (unused variable). The three screens are under `lib/features/communities/presentation/screens`.

## 7. Rollout and verification

| Order | Owner | Exit condition |
|---|---|---|
| 1. Baseline | Database + release | Clean migration replay and staging upgrade, publication check, reproducible Android upgrade, documentation corrected. |
| 2. Inbox | Flutter + database | Author decisions, rejection recovery, unified match and one multi-field event edit reach the correct bell. No backfill pushes. Read state survives restart. |
| 3. Pilot | Flutter + backend | A small opt-in Android cohort receives only decision pushes. Validate both foreground and closed-app taps. Compare event, inbox and provider counts. |
| 4. Expand | Feature owners | Enable event changes, reminders, matches, then class and club notices separately. Confirm defaults with campus leads before broad announcements. |
| 5. Additional platforms | Platform owners | Repeat lifecycle and preference tests on iOS and web before advertising them. |

**Minimum staging fixtures.** Use an author, two reviewers, an attendee who follows the club, a non-attendee, a second class in the same department and a student in another department. Give one account two installations. Use synthetic data.

| Test | Required result |
|---|---|
| Same business event replayed three times | One inbox row per eligible user and one job per opted-in installation. |
| Direct approved insert vs moderated approval | Both publish once. Only the moderated author gets a decision. |
| One edit changes time and venue | One combined alert per current attendee. Old reminder cannot fire. |
| Leave class, unfollow, withdraw RSVP or mute before dispatch | Obsolete queued jobs suppressed. Other categories unaffected. |
| Permission denied or channel off | Inbox remains usable. Settings distinguishes app preference from device permission. |
| Foreground, background, terminated, offline, expired session, removed target | One visible action where supported. Reconnect restores inbox. Tap waits for login or gives a clear fallback. |
| Token rotation, reinstall, account change, two phones | Only active bindings receive new sends. Read on one updates the other. |
| Provider timeout, unregistered token, rate limit and worker crash | Bounded retries, stale token retired, lease recovered, no duplicate inbox items. |
| Quiet hours, reminder already due and expired event | Defer only relevant alerts and discard obsolete reminders. |
| High-volume campus publication | Measure queue age, fan-out duration and database load. Other actions stay responsive. |

**Suggested initial operating targets.** In staging, require zero wrong recipients, zero duplicate inbox rows and zero historical pushes. Aim for 95% of live inbox updates within five seconds and 95% of eligible immediate jobs accepted by the provider within 60 seconds under expected load. These are proposed targets, not measured results or device guarantees. Track committed events, expected recipients, inbox inserts, eligible installations, suppressions by reason, queue age, retries, terminal failures, provider acceptance and opens separately. Correlate with event IDs and avoid logging message bodies or device tokens.

**Rollback.** Keep switches for each producer and each push category plus a global sender pause. On a wrong audience or duplicate burst, pause dispatch, quarantine affected pending jobs, preserve inbox and audit records, and reconcile event keys. Fix the cause, expire stale jobs and replay only missing, still-relevant jobs through the same deduplication rules. Re-enable one test cohort before wider delivery. A pause cannot recall a notification already displayed.
