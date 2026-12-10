# ZitFace Mobile

ZitFace is a Flutter campus social app backed by Supabase for authentication,
profiles, membership review, social features, messaging, cohorts, and listings.

## Supabase foundation

1. Create a Supabase project.
2. Open the project's SQL Editor and run these migrations in order:
   [`supabase/migrations/20261023100000_social_foundation.sql`](supabase/migrations/20261023100000_social_foundation.sql), then
   [`supabase/migrations/20261101000000_store_signup_sin_privately.sql`](supabase/migrations/20261101000000_store_signup_sin_privately.sql), then
   [`supabase/migrations/20261101010000_secure_member_identity_submission.sql`](supabase/migrations/20261101010000_secure_member_identity_submission.sql), then
   [`supabase/migrations/20261101020000_manual_membership_review.sql`](supabase/migrations/20261101020000_manual_membership_review.sql), then
   [`supabase/migrations/20261101030000_validate_cbu_student_sin.sql`](supabase/migrations/20261101030000_validate_cbu_student_sin.sql), then
   [`supabase/migrations/20261102000000_auto_approve_students.sql`](supabase/migrations/20261102000000_auto_approve_students.sql).
   Next, apply
   [`supabase/migrations/20261103000000_require_approved_membership.sql`](supabase/migrations/20261103000000_require_approved_membership.sql).
   Then apply
   [`supabase/migrations/20261104000000_private_post_media.sql`](supabase/migrations/20261104000000_private_post_media.sql).
   Then apply
   [`supabase/migrations/20261104010000_direct_messaging.sql`](supabase/migrations/20261104010000_direct_messaging.sql).
   Then apply
   [`supabase/migrations/20261104020000_require_manual_student_approval.sql`](supabase/migrations/20261104020000_require_manual_student_approval.sql).
   Then apply
   [`supabase/migrations/20261104030000_marketplace_listings.sql`](supabase/migrations/20261104030000_marketplace_listings.sql).
   Then apply
   [`supabase/migrations/20261105000000_auto_approve_valid_students.sql`](supabase/migrations/20261105000000_auto_approve_valid_students.sql).
   Then apply
   [`supabase/migrations/20261105010000_story_media.sql`](supabase/migrations/20261105010000_story_media.sql).
   Then apply
   [`supabase/migrations/20261108000000_marketplace_media.sql`](supabase/migrations/20261108000000_marketplace_media.sql)
   to enable marketplace photos.
   Then apply
   [`supabase/migrations/20261109000000_story_video_support.sql`](supabase/migrations/20261109000000_story_video_support.sql)
   to allow private MP4/MOV story videos up to 60 seconds.
   Finally, apply
   [`supabase/migrations/20261110000000_story_audio_uploads.sql`](supabase/migrations/20261110000000_story_audio_uploads.sql)
   to allow private, rights-confirmed story soundtracks.
   Then apply
   [`supabase/migrations/20261111000000_private_profile_avatars.sql`](supabase/migrations/20261111000000_private_profile_avatars.sql)
   to move profile photos to private storage with profile-visibility checks.
   Then apply
   [`supabase/migrations/20261112000000_profile_details.sql`](supabase/migrations/20261112000000_profile_details.sql)
   to add editable program, study year, interests, and website fields.
   For an open authenticated MVP, finally apply
   [`supabase/migrations/20261114000000_open_authenticated_mvp.sql`](supabase/migrations/20261114000000_open_authenticated_mvp.sql)
   to allow signed-in accounts to use social features without CBU approval.
   It creates profiles, friend requests, follows, posts and media metadata,
   comments, reactions, stories and views, conversations and messages,
   notifications, academic cohorts, and linked groups. It also sets up the
   avatar storage bucket, indexes, and Row Level Security policies. New
   Supabase Auth users automatically receive a profile row.
   Then apply
   [`supabase/migrations/20261206000000_launch_privacy_and_deletion.sql`](supabase/migrations/20261206000000_launch_privacy_and_deletion.sql)
   to hide deletion-pending accounts, permanently delete expired stories, and
   process 30-day account deletions. It requires the Supabase `pg_cron`
   extension.
   Then apply
   [`supabase/migrations/20261209100000_realtime_notifications_and_presence.sql`](supabase/migrations/20261209100000_realtime_notifications_and_presence.sql)
   to create friend-request and message notifications, enable realtime delivery
   for requests and notifications, and support online presence in chats.
   Then apply
   [`supabase/migrations/20261210110000_student_onboarding_and_academic_context.sql`](supabase/migrations/20261210110000_student_onboarding_and_academic_context.sql)
   to require post-login student setup, derive study year from the CBU SIN
   intake year, and provide academic context to groups and study materials.
   Finally apply
   [`supabase/migrations/20261210130000_chat_attachments.sql`](supabase/migrations/20261210130000_chat_attachments.sql)
   to enable private photos, camera uploads, files, and retention cleanup for
   chat attachments.
3. Keep local Supabase values in an ignored `.env.local` file:

   ```dotenv
   SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co
   SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLIC_PUBLISHABLE_KEY
   ```

   Run or build with:

   ```sh
   flutter run --dart-define-from-file=.env.local
   flutter build web --release --dart-define-from-file=.env.local
   ```

   For a phone browser preview, serve `build/web` on `0.0.0.0` and open
   `http://YOUR_MAC_WIFI_IP:PORT/` on the phone connected to the same Wi-Fi.

For VS Code, choose **ZitFace (Supabase)** in Run and Debug. It uses this
project URL and prompts for the publishable key each launch; the key is not
saved in the workspace.

If both values are omitted, the app starts in local demo mode. Providing only
one value is an error. The publishable key (or legacy anon key) is intended for
client use and is protected by Row Level Security; never put a Supabase
service-role or secret key in the app.

For Android release builds, provide a private `android/key.properties` file
with `storeFile`, `storePassword`, `keyAlias`, and `keyPassword`. Keep the
keystore and properties file out of source control. Release builds no longer
use the debug signing key.

With Supabase configured, authentication, profiles, membership review, feed
posts and reactions/comments, friend discovery and requests, direct messaging,
academic cohorts, group membership, and marketplace listings use the backend.
Stories support private photos and videos, captions, Friends/Public audiences,
24-hour expiry, playback controls, view counts, owner deletion, and private
user-uploaded soundtracks with a rights confirmation.
Account settings support display-name and password changes, private profiles,
signing out other sessions, and account deletion. Profile photos are served with
short-lived signed URLs after storage RLS checks the profile audience. Deploy
the account deletion function before enabling account creation:

```sh
supabase functions deploy delete-account --project-ref YOUR_PROJECT_REF
```

The function uses Supabase's server-side `SUPABASE_SERVICE_ROLE_KEY`; never add
that key to the Flutter app or client build settings. The in-app Privacy and
Terms page identifies Jackframes Innovation as the operator, Zambia as the
initial market, the minimum age as 16, and the 30-day account-deletion recovery
period. Qualified local counsel must approve the final policies before public
launch.

Account deletion is hidden and disabled immediately, and the database
retention job permanently removes the account and its owned files 30 days
later. A recovery request during that period must be sent from the account
email to `jacksonnsongadevlog@gmail.com`.

Only a project administrator should recover a verified pending deletion:

```sql
begin;
delete from private.account_deletion_requests
where user_id = 'USER_UUID_HERE';
update auth.users
set banned_until = null
where id = 'USER_UUID_HERE';
commit;
```

The recovered profile remains private until its owner changes the privacy
setting.

Project administrators can review in-app safety reports in the private
schema:

```sql
select id, reporter_id, category, details, target_handle, status, created_at
from private.safety_reports
where status in ('open', 'investigating')
order by created_at;
```

Update the report status only after the operator's documented investigation is
complete.
Marketplace photos use private cloud storage. Each published post earns one
contribution star, calculated from the member's current posts.
Profile names and photos appear in the feed, friends, direct chats, and
marketplace; cloud pages refresh member details when revisited. Sample group
discussions are not connected to member profiles.
Members can message discoverable profiles without waiting for a friend request
to be accepted. Materials, group discussions, and marketplace payments are not
implemented as cloud features yet. Without credentials, debug builds continue
in local demo mode (demo posts, stars, listings, photos, and messages last only
for the current app session);
release builds show an unavailable screen instead. Existing local profiles
and cohorts are not automatically imported into Supabase.

## Public launch checklist

The operator must complete these outside-repository actions before making the
service public:

1. Choose and configure a public HTTPS domain, and add it to Supabase Auth's
   Site URL and redirect allow-list.
2. Configure production email delivery and verify signup confirmation,
   password reset, resend, and account recovery messages.
3. Apply every migration, deploy `delete-account`, and verify the
   `zitface-account-retention` cron job runs successfully.
4. Confirm the production Supabase region and provider backup settings match
   the published privacy policy. Configure a monitored alert for failed
   retention jobs and Edge Function errors.
5. Have qualified Zambia counsel approve the Privacy Policy, Terms of Use,
   minimum age, abuse process, and the operator's contact details. Publish a
   verified physical address if required by the final legal review or each
   store.
6. Create a real upload keystore, update `android/key.properties`, and preserve
   the keystore and signing credentials in secure backups. Build an AAB with
   `flutter build appbundle --release --dart-define-from-file=.env.local`.
7. Configure Apple certificates, provisioning, App Store Connect identifiers,
   privacy declarations, age rating, and a production iOS build.
8. Configure Android and Apple store support links, content-moderation
   contacts, screenshots, descriptions, category, age rating, and privacy/data
   safety disclosures.
9. Add automated hosting deployment for `build/web` only after the production
   domain is selected and Supabase secrets are stored by the hosting provider
   or GitHub Actions. The repository includes a GitHub Pages workflow at
   `.github/workflows/deploy-web.yml`; enable GitHub Pages with **GitHub
   Actions** as its source, then add `SUPABASE_URL` and
   `SUPABASE_PUBLISHABLE_KEY` as repository secrets.
10. Run a signed-in production smoke test for signup, email confirmation,
    privacy audiences, uploads, media expiry, messaging, moderation reports,
    account deletion, recovery, and final purge.

### CBU membership checks

Student IDs matching the configured format were previously auto-approved. The
eight-digit check, including a year prefix from `19` through `27`, validates
format only; it does not verify enrollment with CBU. Staff applications remain
pending until an administrator reviews them. The MVP migration
`20261114000000_open_authenticated_mvp.sql` now lets any signed-in account use
social features without completing this membership workflow. Identity records
remain private and are not exposed to clients. To list pending staff applications:

```sql
select user_id, member_type, member_number, submitted_at
from private.member_identity
where status = 'pending'
   and member_type = 'staff'
order by submitted_at;
```

After verifying an applicant with CBU, approve their UUID:

```sql
update private.member_identity
set status = 'approved', reviewed_at = now()
where user_id = 'USER_UUID_HERE'
   and status = 'pending';
```

Use `status = 'rejected'` instead of `approved` to reject a staff application.
The user can then correct their number and submit again. Only project
administrators should run review queries; the app does not expose identity
records to clients.
