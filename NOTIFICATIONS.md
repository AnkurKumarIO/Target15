# College Buddy notifications

The Supabase inbox works independently of Firebase. The Android build loads Firebase only when its Android registration is present. The server sender starts paused. No external project configuration ships in Git.

| Event | Recipient | Bell destination | Android push |
|---|---|---|---|
| Admin announcement | Everyone who completed onboarding except the sender | Notifications | Per-device opt-in |
| Approval or rejection | Submission author | Post or My Submissions | Per-device opt-in |
| Venue, start or end changed on an approved event | Current RSVPs except editor | Event detail | Per-device opt-in |
| Possible Lost & Found match | Lost owner | Lost & Found feed | Per-device opt-in |
| Approved club post | Followers except author | Club | Per-device opt-in |
| Class post | Matching class except author | Academics | Per-device opt-in |
| Department, TNP or sports post | Matching department except author | Corresponding feed | Per-device opt-in |
| Intramural post | First years except author | Sports | Per-device opt-in |

Community alerts require onboarding and publication. An ordinary edit does not resend one. These are feed links, not deep links to individual group items. A directly published campus post is not a moderation decision. Admins can use **Dashboard → Announcements** to review and send a campus announcement. The confirmation count measures inboxes, not phone deliveries. Apple push is not configured.

## Deleting posts and recalling announcements

After the inbox migrations, apply [class representative deletion](supabase/migrations/20261214000005_allow_cr_delete_class_posts.sql) and [post deletion and recall](supabase/migrations/20261214000006_post_deletion.sql) in order. The latter uses the existing notification queue. No new Edge Function is required.

Authors can remove their own posts. In the CR dashboard, CRs and ACRs can remove class announcements for their assigned class. The **Posts** tab in the Student Council dashboard covers campus posts. In the admin dashboard, **Posts** also covers group announcements and Lost & Found.

To retract a broadcast, choose **Admin Dashboard → Posts → Admin announcements**, review the message and confirm **Recall**. This removes the inbox copies and outstanding queue rows. A notification already claimed by the sender or delivered to a phone may still appear. Deleting a post does not purge uploaded files from Storage.

Run `psql -v ON_ERROR_STOP=1 -d notification_test -f supabase/tests/post_deletion.sql` only on an empty disposable database. The test rolls back its fixture.

## 1. Prepare a staging database

Confirm that both existing migrations numbered 20261212000001 were applied as intended. They are different files. Compare with deployed history before using a bulk migration command. Pause the sender before upgrading. Apply only missing migrations in the order below.

1. Apply [inbox migration](supabase/migrations/20261214000001_notification_inbox.sql) in a single transaction. It adds notifications to the existing supabase_realtime publication, creates event and group triggers, and imports old Lost & Found records whose owners have profiles. It keeps the original RPC for compatibility. The import preserves the initial read flag. Subsequent read actions in legacy clients do not sync between tables.
2. Apply [Android queue migration](supabase/migrations/20261214000002_review_push.sql). Existing messages are never pushed on initial registration. Check that the notifications table is enabled for Realtime in the dashboard.
3. Apply [admin announcements](supabase/migrations/20261214000003_admin_announcements.sql) and [inbox push](supabase/migrations/20261214000004_inbox_push.sql). The latter replaces the claim RPC. Deploy the updated review-push worker before resuming Cron. Previous submission-only subscriptions stay limited to generic review alerts until users enable Phone alerts.
4. Check for legacy records skipped because the user lacks a profile. Reconcile those users before declaring history complete.

```sql
select count(*) as missing_profiles
from public.lost_found_notifications l
left join public.profiles p on p.id=l.user_id
where p.id is null;
```

For local development use an **empty, disposable PostgreSQL database** with role creation and publication support. The following test uses stub domain tables, the approval migration and all four notification migrations. It rolls back. Do not run this fixture on a linked Supabase project.

```sh
psql -v ON_ERROR_STOP=1 -d notification_test -f supabase/tests/notification_pilot.sql
flutter test
deno check supabase/functions/review-push/index.ts
```

## 2. Configure an Android build

1. Register Android package `in.ac.vnit.collegebuddy.college_buddy` in the staging Firebase project. Enable Cloud Messaging HTTP v1. Download the **Android client** google-services.json into `android/app/google-services.json`. For the existing GitHub release workflow the optional repository secret `FIREBASE_ANDROID_JSON` contains the raw Android client JSON. Never use the service account JSON here.
2. Rebuild with `flutter pub get` and `flutter build apk --debug` on a machine with an Android SDK. Install on a real device with Google Play services. Use the existing Supabase staging configuration.
3. Sign in as an onboarded test author. Open **Notifications → Phone alerts** or **Settings → Phone alerts**. Enable the switch, then allow Android notifications. Check the Campus notifications channel in system settings. If the switch is missing, confirm that the build included the correct Firebase registration and the device initialized Firebase.
4. The app registers this device on opt-in and reconciles on resume and token rotation. Switching off or signing out attempts to remove the binding. After a failed offline logout, reconnect and verify removal before reusing the device. Registrations inactive for 30 days stop accumulating new jobs.

## 3. Configure the Supabase Edge Function

Use the same Firebase project for the sender and Android client. In the staging project's Edge Function secrets set the following values. Do not put these in the Flutter .env asset.

| Name | Value |
|---|---|
| FIREBASE_SERVICE_ACCOUNT | Raw JSON for the Firebase server sender with permission to send FCM messages |
| REVIEW_PUSH_SECRET | Dedicated random value used by the scheduled caller |
| REVIEW_PUSH_ENABLED | Initially false. Only literal true starts sending |

Deploy from the repository root using `supabase functions deploy review-push --project-ref <staging-ref>`. Keep the gateway's JWT verification enabled. The function uses the standard Supabase runtime URL and service role environment variables.

In Supabase Cron create a job running every minute. Select an HTTP POST to the project's `/functions/v1/review-push` endpoint with an empty JSON object. Configure the standard authenticated Edge Function invocation header using a valid project JWT and set `x-review-secret` to the matching scheduling secret. Store scheduler values in Vault. Use a test invocation before scheduling. While disabled the response should contain `{"paused":true}`. A 401 indicates the gateway did not accept the invocation. A 403 indicates the worker did not accept the method or scheduler header.

On an isolated staging project, enable REVIEW_PUSH_ENABLED only after checking registered devices and outstanding jobs. A paused worker still allows new jobs to accumulate. One invocation processes up to ten batches of 50 unread jobs with five-minute leases. Messages read before dispatch are skipped. The worker sends the inbox title and body, which may be visible on the lock screen. Retries back off with jitter, with six attempts and a 24-hour queue lifetime. A successful provider response means accepted, not displayed. The delivery model is at least once. A stable Android notification tag reduces repeated visible entries.

## 4. Verify and pause

- Keep the author's bell open. Approve one pending submission from a reviewer account. Confirm one unread row. Confirm the foreground Android alert shows the same title and message.
- Repeat with a rejection while the device is locked. Tap the notification. Confirm My Submissions shows the feedback. Open the post, edit and resubmit. Repeat from a terminated app.
- Change time and venue in a single edit. Verify one inbox entry per other attendee. Publish class and department notices and confirm the unrelated class or department receives none. Check a match and a non-match. Check that each new unread message queues a phone alert only for opted-in recipients.
- On staging only, send a test announcement from the admin tab. Check its title and body on a second phone, then tap to open the inbox.
- Deny Android permission and check the bell still works. Test two devices, disabling one, and an account change. Confirm that a previously read decision is skipped during dispatch.
- Check queue state with the aggregate query below. If counts look wrong set REVIEW_PUSH_ENABLED to false and stop the Cron job. Inspect outstanding jobs before resuming. Do not replay old decisions blindly.

```sql
select coalesce(result, case when expires <= now() then 'expired'
                           when attempts >= 6 then 'attempt limit'
                           else 'waiting or leased' end) as state, count(*)
from notification_private.jobs group by 1;
```

Before increasing volume, schedule retention for old jobs, monitor queue delay and failure counts, and load-test the synchronous group fan-out. The current app uses FCM token APIs supported by the pinned FlutterFire packages. Revisit the installation-ID API when updating both sender and client together.
