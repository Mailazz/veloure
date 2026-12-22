# Veloure hardening patch – 20 December 2026

This patch intentionally preserves the existing UI and visual design.

## Files changed
- `lib/core/media.dart`: image uploads now fail closed. Empty, oversized, undecodable, or unprocessable images are rejected instead of falling back to uploading the original file. Successful images are re-encoded as JPEG after EXIF removal.
- `.github/workflows/apk.yml`: updates `softprops/action-gh-release` from v2 to v3.0.6.
- `test/core/media_test.dart`: adds tests for empty, malformed, and oversized images.
- `supabase/audit_security_readonly.sql`: read-only queries to inspect RLS, profile column grants, SECURITY DEFINER functions, storage buckets and pg_cron in your actual Supabase project.

## Important limitations (not silently marked as fixed)
1. **Video metadata:** the app still uploads video bytes as selected. GPS/device metadata may remain in videos. Do not treat video uploads as location-private until a server-side video metadata stripping/transcoding pipeline is deployed and verified. For the safest demo, avoid recording videos with location tagging enabled.
2. **Supabase configuration:** the uploaded `lib/core/env.dart` contains `PASTE_ANON_KEY_HERE`. The local project may already have a real anon key; this patch deliberately does not overwrite `env.dart`. Never put the Supabase `service_role` key in Flutter or share it in chat.
3. **Profile column exposure:** `schema_v4.sql` grants authenticated users SELECT on columns including `role`, `email_verified`, `id_verified`, `verified_at`, and `is_banned`. These are not authentication bypasses by themselves, because admin RPCs still call server-side admin guards, but they reveal internal account state. A safe change needs coordinated Flutter query changes and a new SQL migration; do not simply revoke these columns until the app is updated.
4. **CNIC document retention:** the existing purge path depends on scheduled/admin cleanup. Verify the actual `pg_cron` job and storage deletion in the Supabase project. The app's UI opening is not a substitute for a scheduled retention job.
5. **GitHub token:** the project notes an exposed GitHub token. Revoke it in GitHub immediately, rotate any dependent credentials, and inspect repository history and Actions secrets. No token was found in the uploaded ZIP itself.
6. **Setup documentation:** the supplied README refers to an `install.sh` helper, but no such script is present in the ZIP. This patch corrects that instruction. The project also ignored `pubspec.lock`; this patch stops ignoring it so the Flutter application can commit a reproducible dependency lockfile after `flutter pub get`.
7. **Test accounts:** no test user was created. Creating one requires access to the actual Supabase Auth project. Never provide the service-role key. Create two disposable accounts through the app using email addresses you control (seller and renter/buyer), verify both emails, and delete them after testing.
8. **No guarantee of zero vulnerabilities:** this is source-level hardening, not a penetration test or proof of security.

## Apply
Run the included `apply_veloure_patch.sh` from Terminal. It creates a full timestamped backup of the existing project before replacing only the listed files. The script defaults to `~/Downloads/veloure`, or accepts a project path as its first argument.

## After applying
From the project directory:
```bash
flutter clean
flutter pub get
flutter analyze
flutter test
flutter run -d chrome
```
The patch has not been compiled in this environment because Flutter/Dart are not installed here. Do not deploy until the commands above pass on your Mac.

## Supabase audit
Run `supabase/audit_security_readonly.sql` in the Supabase SQL Editor and save its output. It is read-only; it does not change your database. Review especially the `profiles` column grants and SECURITY DEFINER function execute privileges before changing them.

## Required live checks
- Sign up and verify two disposable accounts.
- Run one listing from seller account and search/contact from buyer account.
- Complete a rental request and both agreement acceptances.
- Attempt handover before both accept: it must be rejected.
- Test pickup address from stranger, owner, accepted renter, and after the 7-day window.
- Test storage access using two unrelated authenticated accounts, especially `verification`, `chat-media`, and `rental-checks`.
- Test admin RPCs as normal user and admin.
- Confirm scheduled CNIC file purge deletes Storage objects, not only database paths.
- Test Android physical device permissions, camera, GPS, uploads, and OAuth deep links.

## Existing app issue in supplied terminal log
The supplied terminal log ends with `the Dart compiler exited unexpectedly`. It shows `flutter pub get` succeeded and Supabase initialization logged, but this does not prove the app completed a successful compile or that its flows worked. If it happens again, capture the first Dart compiler error above that line, then run `flutter analyze` and `flutter test` before trying another hot restart.
