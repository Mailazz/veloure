import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/models.dart';
import '../data/repos.dart';

/// Router ko login / phone-verify / profile-setup status batata hai (refreshListenable).
/// v11: email code ke baad phone (SMS code) verify lazmi, jab app_settings.phone_verification.required = true.
class AuthNotifier extends ChangeNotifier {
  bool? setupDone;
  bool? phoneOk; // false = pehle /verify-phone
  bool recovery = false;
  String? _uid;
  late final StreamSubscription<AuthState> _sub;

  AuthNotifier() {
    _sub = db.auth.onAuthStateChange.listen((s) {
      if (s.event == AuthChangeEvent.passwordRecovery) recovery = true;
      if (s.event == AuthChangeEvent.signedOut) recovery = false;
      if (s.event == AuthChangeEvent.signedIn) _markSeen();
      _sync();
    });
    _sync();
  }

  // Is device par pehli baar login hone ke baad login page "Welcome back" dikhata hai.
  Future<void> _markSeen() async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool('veloure_seen_login', true);
    } catch (_) {}
  }

  bool get loggedIn => db.auth.currentSession != null;

  Future<void> _sync() async {
    final uid = db.auth.currentUser?.id;
    if (uid == null) {
      _uid = null;
      setupDone = null;
      phoneOk = null;
      notifyListeners();
      return;
    }
    if (_uid != uid) {
      _uid = uid;
      setupDone = null;
      phoneOk = null;
      notifyListeners();
    }
    if (setupDone == null || phoneOk == null) {
      try {
        final Profile? p = await ProfileRepo().get(uid);
        setupDone = p?.setupDone ?? false;
        var required = false;
        try {
          final s = await db.from('app_settings').select('value').eq('key', 'phone_verification').maybeSingle();
          final v = s?['value'];
          required = v is Map && v['enabled'] == true && v['required'] == true;
        } catch (_) {}
        phoneOk = !required || (p?.phoneVerified ?? false) || p?.role == 'admin';
      } catch (_) {
        setupDone = true; // network issue: user ko atakao mat (server phir bhi check karta hai)
        phoneOk = true;
      }
    }
    notifyListeners();
  }

  void markPhoneVerified() {
    phoneOk = true;
    notifyListeners();
  }

  void markSetupDone() {
    setupDone = true;
    notifyListeners();
  }

  void endRecovery() {
    recovery = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

/// main() me Supabase.initialize ke baad banta hai.
late final AuthNotifier authNotifier;
