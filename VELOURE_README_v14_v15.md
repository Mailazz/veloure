## 12. v14 and v15 (20 Dec 2026)

### v14 (SQL only, already run)
- Function permissions locked down: anonymous (not logged in) users can run only 15 functions that the login screen and public pages need. Every other function needs a login.
- Rollback if something breaks: `grant execute on all functions in schema public to anon;`

### v15
| Area | What changed |
| --- | --- |
| Profile privacy | Other users can read only public profile fields (name, username, photo, bio, city, rating, Verified badge, member since, completed rentals). `role`, `is_banned`, `email_verified`, `phone_verified`, `notif_prefs`, `pro_until`, `verified_at` and `setup_done` are hidden. Your own full profile comes from `my_profile()`. |
| Admin dispute evidence | Admin > Disputes > VIEW ALL EVIDENCE: dispute, rental agreement (with saved condition photos), all handover / return photos and videos, and the last 200 chat messages, on one screen. Every view is written to the audit log. Admin can open chat photos for this. |
| Overlapping dates | Already safe since schema_v3: the `rent_no_overlap` exclusion constraint blocks two accepted / on-rent requests on the same dates, even if two people press ACCEPT at the same moment. v15 only makes sure it exists. |
| Video location | Photos have GPS removed. Videos do NOT: the app now tells users to turn camera location off when adding a video. |
| CNIC photo delete | The daily cron cannot delete Storage files from SQL on new Supabase projects. Files are deleted when an admin opens the Admin panel (Storage API). v15 adds a daily reminder to admins when photos are due. |
| GitHub workflow | All actions pinned to full commit SHAs. |
| Tests | `test/core/safety_rules_test.dart`: chat scam words and password rule. |

### Run order
schema_v3 ... schema_v13, the v14 SQL, then `schema_v15.sql`. Run v15 only together with the v15 app files: older app builds read hidden profile columns and will fail to load profiles.

### Quick checks after v15
- Open another user's profile and a listing: they load normally.
- Admin > Disputes: VIEW ALL EVIDENCE shows agreement, photos and chat.
- `select count(*) from verification_requests where purge_at < now() and purged_at is null;` should go to 0 after the admin opens the Admin panel.
