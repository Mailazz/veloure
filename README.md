# Veloure

Dresses aur accessories rent / buy / sell karne wali app (Pakistan). Flutter + Supabase.
Users ke beech payment app ke bahar hoti hai. Bag / cart / checkout nahi hai.
Veloure sirf in cheezon se kamata hai: Featured (Boost), Verified badge, optional Pro (abhi OFF), commission (abhi OFF).

## Setup
1. Supabase > SQL Editor:
   - Naya project: pehle `supabase/schema_v3.sql`, phir `supabase/schema_v4.sql`.
   - v3 pehle se chal chuki hai: sirf `supabase/schema_v4.sql` (v3 dobara mat chalao, wo test data delete karti hai).
2. Database > Extensions: `pg_cron` ON karo, phir v4 ka last block dobara chalao (auto boost expiry + purge ke liye). Optional.
3. `lib/core/env.dart` me Supabase ka **anon/public key** set karo. `service_role` key Flutter app me kabhi mat daalo.
   Uploaded project ZIP me anon key placeholder hai; local project ki existing key ko preserve karo.
4. `flutter pub get` aur `flutter run -d chrome`.

## Pehla admin (apna email likho)
```sql
update public.profiles set role = 'admin', is_super_admin = true
where id = (select id from auth.users where email = 'YOUR_EMAIL');
```
App me Profile > Admin > Admin panel.

## Admin ke pehle kaam
1. Admin > Settings & prices: Easypaisa/JazzCash number aur account title daalo (bina number ke Boost/Verify payment band rehta hai).
2. Boost plans ki prices dekho/badlo. Verified fee aur Pro switch abhi OFF hain.
3. Payments / Verifications queue: ek-ek item aata hai, Approve ya Reject (reject par reason zaroori).

## Paise ka flow (Veloure ki apni fee)
User number par bhejta hai > TID + screenshot upload > status Pending > admin apne Easypaisa/JazzCash me check karke Approve > boost/badge/pro chalu. Ek TID dobara use nahi ho sakti (rejected wali ho sakti hai).

## Privacy
- CNIC aur selfie private bucket `verification` me: sirf owner aur admin dekh sakte hain. CNIC number text me kabhi save nahi hota.
- Decision ke 30 din baad photos delete: pg_cron try karta hai, aur admin app khulte hi bacha hua saaf kar deta hai (Storage API se).
- Pickup address alag private table me: owner ko, aur request accept hone ke baad renter ko dikhta hai. Sab ko sirf Area dikhta hai.
- Har admin action `admin_audit_log` me likha jata hai.

## APK
GitHub par push karo (branch main). Actions > Build APK > artifact `veloure-apk`.

## Google / Facebook login
Redirect URL Supabase me allow-list: `veloure://login-callback/`

## Jo shamil nahi (jaan boojh kar)
Voice/video calls, push notifications (FCM: sirf in-app notifications), typing/online status, video compression, phone OTP, Urdu text, card/online payment gateway.

## QA table (M9)
SQL = embedded Postgres par chala kar test hua (64 checks, sab PASS). UI = Dart is sandbox me compile nahi ho sakta, isliye tum phone/Chrome par check karo.

| # | Check | SQL | UI |
|---|-------|-----|----|
| 1 | Verification submit (fee off / on), approve, reject + reason, purge due | PASS | TEST KARO |
| 2 | Payment: duplicate TID rejected, rejected TID dobara ho sakti, screenshot zaroori | PASS | TEST KARO |
| 3 | Boost approve > active_boosts > search me max 2 ke baad normal, Home par max 4 | PASS | TEST KARO (FEATURED tag) |
| 4 | Reviews: dono ke baad ya 7 din baad visible, pehle rating count nahi badhta | PASS | TEST KARO |
| 5 | 3 alag reporters par listing auto-hide, admin dismiss par wapas active | PASS | TEST KARO |
| 6 | New member 3 listings limit, normal 15, Pro unlimited | PASS (3 wali) | TEST KARO |
| 7 | Pickup address: stranger ko nahi, owner ko haan | PASS | TEST KARO |
| 8 | Dispute: report, reply, admin decision, dono ko notification | PASS | TEST KARO |
| 9 | Non-admin admin RPC call kare to Not allowed; admin self-ban nahi | PASS | - |
| 10 | Har admin action audit log me | PASS | TEST KARO |
| 11 | Banned user chat/listing/request nahi kar sakta, listings chhup jati hain | PASS | TEST KARO (banner + sign out) |
| 12 | trust_score/role/is_verified user khud nahi badal ya padh sakta | PASS | - |
| 13 | v3 ke purane RPC (chat, counts, search, mark_sold, delete account) naye lock ke baad bhi chalte hain | PASS | - |
| 14 | Safety strip, scam-word warning, before/after photos, Help/FAQ, 3-slide tour, offline banner | - | TEST KARO |
| 15 | Rate limits: 10 chats/din (naya user), 5 rent requests/din (unverified) | code me, SQL me sirf listings limit test hui | TEST KARO |
