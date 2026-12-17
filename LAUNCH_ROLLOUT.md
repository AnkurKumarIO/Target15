# College Buddy launch rollout

The project owner reports migrations 03 and 04 applied and pdf-retention deployed with deletion disabled. Do not rerun those steps. The live project has not been independently verified. Existing APKs that only use public URLs will need updating.

## Follow-up deployment

Use the SQL Editor on the intended project after reviewing the following migrations. Do not run the test fixtures in Supabase.

1. Run 20261217000005_private_post_images.sql before distributing the new client. It extends the existing attachment policy to new inline images and campus posters. It requires the original private attachments migration. Newly uploaded images use the private attachments bucket. Keep unrelated club logos and directory photos in their existing buckets.
2. Run 20261217000006_phone_categories.sql. This adds an account-owned muted category list and updates the existing push queue trigger. Existing opt-ins default to all categories. Muting affects future jobs across the account. Already queued jobs may still arrive. No change to review-push or pdf-retention is needed.
3. Review 20261217000007_campus_submission_scope.sql against your live policy list. It depends on the posting_roles helper and stamp_author trigger. It requires an eligible posting designation, an active posting grant for DR/ADR, and Council attribution for direct publication. Ordinary students and CR/ACR alone cannot submit to the campus queue. Test Council, Admin, DR/ADR and club composer flows before general rollout. The policy concerns new inserts only. If a valid workflow breaks, investigate the helper and the affected role first.
4. Build the updated app. Confirm the APK signing certificate matches the installed app. On Android, supply google-services.json from the existing Firebase project and enable Crashlytics in Firebase Console. Verify a deliberate test crash only on an internal build, then relaunch and check the report. iOS Crashlytics is not configured. Confirm the published privacy policy reflects diagnostic data and notification preferences.
5. Keep PDF_RETENTION_ENABLED=false until deletion preview, backups and authorisation are complete. The 24-hour secure local reader is separate from server file retention. It contains recent class, department and placement text only.

### Read-only checks before rollout

```sql
select to_regprocedure('public.posting_roles(text,uuid)'), to_regprocedure('public.can_read_post_attachment(text)');
select tgname from pg_trigger where tgrelid='public.posts'::regclass and not tgisinternal;
select tablename,policyname,cmd,permissive from pg_policies
 where schemaname='public' and tablename in ('posts','group_posts','user_roles','phone_preferences');
select count(*) as legacy_posters from public.posts where poster_url like '%/object/public/posters/%';
select count(*) as legacy_group_images from public.group_posts g cross join lateral unnest(g.image_urls) u
 where u like '%/object/public/communities/%';
```

Existing public objects remain accessible through old links. For sensitive historical images, have the author replace each image with a private upload using the updated app. Verify the replacement as the author, a permitted viewer and an outsider. After checking backups and other references, separately authorise removal of the old public objects. Never disable the whole communities bucket just to migrate post images.

### Local test sequence

Run only in a new local PostgreSQL database with no existing roles or schemas from this project. Use psql with ON_ERROR_STOP and run test/sql/private_attachments.sql, launch_health.sql, private_images_and_phone.sql, campus_submission_scope.sql and launch_bench_setup.sql in that order. The test substitutes helper outputs and simulated viewers. It cannot certify live role assignments. Run pgbench against that same local database with -n -c 20 -j 4 -t 250 -f test/sql/launch_bench.pgbench. This measures simple indexed reads on synthetic data, excluding network, OAuth, RLS, Realtime and push costs.

### Role and device pilot

Use two departments and two classes, a club, a mentor/mentee pair, and a student holding both DR and SC roles. For every action, check both the authorised user and a different account.

| Role | Check |
|---|---|
| Student | Own class and department only. No campus posting. Check mute, bell and offline cache after account switch. |
| CR / ACR | Post and remove class notices only in the assigned class. |
| DR / ADR | Check department notices, pending campus requests, removal of posting grant and audience-targeted Council posts. |
| TnP / Sports | Verify the matching department channel and denied cross-department access. |
| Club | Check head and delegated can_post, another club and revoked delegation. |
| Mentor | Verify assigned roster, outsider, removal, and phone deep links. |
| Council | Approve, reject and publish. A DR submission from the same account must remain pending. |
| Admin | Check pending campus submission, moderation and restricted health metrics. |

Repeat on a small Android device with large text, interrupted Wi-Fi and notifications denied. Confirm updates, saved text, private image opening and expired links. Record app version, role, action, expected and actual result. Never include JWTs or private student details.

## Original setup reference for a fresh project

1. Start on a separate staging project with synthetic students and role assignments. Confirm the production project is qpsvyugozurpvqmlancj before later production work. The historical migrations contain duplicate version prefixes. Do not blindly push the full directory or rely on the saved CLI link.
2. Verify the existing schema includes campus audiences, notification_private.jobs, group_posts, the attachments bucket, and the mentor migrations. Back up the database and the Storage objects separately. Check for custom policies on storage.objects. A permissive SELECT policy can bypass a narrower policy.
3. In SQL Editor run supabase/migrations/20261217000004_launch_health.sql once. It adds two feed indexes, aggregate error counters, admin metrics and a service-only PDF eligibility query. Test System Health as admin and check a student cannot invoke launch_health. Check SQL Editor as database owner with the queries below.
4. Review existing file keys, owner folders, sizes and post references. Release the updated APK/client with signed-link support before applying supabase/migrations/20261217000003_private_post_attachments.sql. Require the new client before cutover. Old clients opening permanent URLs will fail after cutover. Both SQL files are independent. For a fresh staging install they can run in numerical order.
5. Test a new and an existing attachment on campus, class, department, TnP, sports and mentor posts. As the intended user open and download each file. Check anonymous access, another class, a removed mentee, another department and a deleted post all fail to obtain new links. Signed URLs remain shareable for 120 seconds. Already downloaded copies and prior public caches cannot be revoked. Posters and inline community images are still public. Keep confidential content out of those fields.
6. Verify 5 MiB PDFs succeed and larger PDFs fail. The client enforces size before upload. The Storage policy also checks supplied object metadata. Test actual Storage uploads because metadata may be absent during authorization. A strict content guarantee needs trusted upload validation. Other attachments retain the 15 MiB bucket limit.
7. Deploy the new pdf-retention function with gateway JWT verification disabled only for this function. It authenticates a dedicated secret in x-retention-secret. Set PDF_RETENTION_SECRET to a new random value in Edge Function secrets. Keep PDF_RETENTION_ENABLED unset initially. Never put secrets in the app, repository, screenshots or plaintext cron SQL. No review-push redeploy is needed for these changes.
8. POST with x-retention-secret and no action to preview a batch. Review the SQL eligibility list first. When authorised to permanently remove PDFs older than 60 days, set PDF_RETENTION_ENABLED=true and schedule an hourly POST via Supabase Cron with x-retention-action set to delete and the secret from Vault. Process up to 250 per run. Check the HTTP result and compare removed with eligible. This removes files, not posts. Existing attachment labels remain and show an unavailable message. Disable the schedule and set the flag false to stop. Only separately backed-up files can be restored.

```sql
select id, public, file_size_limit from storage.buckets where id='attachments';
select policyname, cmd, qual, with_check from pg_policies
 where schemaname='storage' and tablename='objects';
select count(*) as unexpected_keys from storage.objects
 where bucket_id='attachments' and name !~ '^(campus_posts|group_[a-z_]+)/[0-9a-f-]+/[0-9]+_[a-zA-Z0-9_.-]+$';
select * from public.expired_campus_pdfs();
```

## Verification and pilot

- Run flutter test. SQL fixtures in test/sql require an empty disposable local PostgreSQL database, never Supabase. Run private_attachments.sql then launch_health.sql in that same database. They model RLS and do not verify the deployed project.
- Use a staging student account with synthetic data. Set STAGING_REF, CONFIRM_STAGING (same staging ref), STAGING_PUBLIC_KEY and STAGING_USER_JWT in a private environment. Run `deno run --allow-env --allow-net tool/launch/staging_smoke.ts`. This checks read paths in small waves of 1, 3 and 5 using one session. It does not simulate independent users or sign-ins.
- Use approved staging capacity and multiple synthetic sessions for 100, 500 and 1,000 concurrent-user trials. Measure p95 home and inbox latency, 429/5xx, query timings, connections, realtime joins, egress and push queue delay. Pause if failures climb or data leaks between users. Do not automate Google sign-in.
- Pilot with 100–200 invited students before wider release. Check both themes, large text, screen readers, older phones, poor Wi-Fi, shared campus IP, account switching, multi-role revocation, background push, interrupted uploads and APK updates. Validate notification links and delivery with the app closed.
- Keep Supabase usage alerts and backups under review. The app health tab reports sampled framework/runtime errors, not native crashes, billing data or delivery receipts. Verify native Android reports in Firebase. Detailed infrastructure monitoring and live role signoff remain separate tasks.
