# Veloure v10: kya badla aur kaise lagana hai

## 1. Files replace karo (repo ke same path par)
- supabase/schema_v10.sql (NAYI file)
- pubspec.yaml (image: 4.1.7 add hua)
- lib/core/media.dart
- lib/core/format.dart
- lib/data/repos.dart
- lib/features/auth/login_screen.dart
- lib/features/auth/signup_screen.dart
- lib/features/auth/forgot_screen.dart
- lib/features/profile/edit_profile.dart
- lib/features/create/create_screen.dart

Phir: flutter pub get

## 2. SQL
Supabase > SQL Editor > schema_v10.sql poora paste > RUN (v9 ke baad, sirf yahi ek file).

## 3. Supabase Dashboard (haath se)
1. Authentication > Sign In / Providers > Email: "Confirm email" ON.
2. Authentication > Email Templates > "Confirm signup": body me code daalo, jaise
   `Your Veloure code is {{ .Token }}`
   (link wali line hata sakte ho; app ab code mangti hai).
3. Email OTP length 6 rakho (agar setting dikhe).
4. Password: minimum length 8 (aur "letters and digits" requirement agar option ho).
5. Phone (optional, SMS paid hai):
   - Authentication > Providers > Phone: ON, SMS provider (jaise Twilio) ki keys daalo.
   - Demo ke liye "Test phone numbers / OTPs" me apna number + fixed code daal do,
     taake asli SMS na jaye.
   - Phir SQL Editor:
     update public.app_settings set value = '{"enabled":true,"required":false}' where key = 'phone_verification';
   - Publish / rent ke liye phone lazmi karna ho to "required":true.

## 4. GitHub
- Purana exposed token revoke karo (repo par contents: write hai).
- Workflow me softprops/action-gh-release@v2 ko commit SHA se pin karo
  (action ke GitHub page > Releases > v2 ka full commit SHA copy, phir @<sha>).

## 5. Photos / license
- assets/images/auth_hero.jpg 736 px chaudi hai: ye Pinterest ka standard size hai,
  shayad wahin se li gayi. home_hero.jpg ka source bhi pata nahi.
  Apni khinchi photo lagao, ya Unsplash / Pexels se (in ki license free commercial use deti hai),
  aur source note kar lo.
