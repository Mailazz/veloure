import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/env.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';

/// Google + Facebook buttons.
/// Pehle Google click nahi hota tha: ab har button Material+InkWell hai (poora area tap hota hai),
/// loading state hai, error toast hai, aur mobile par login external browser me khulta hai
/// (Google webview me login block karta hai).
class SocialButtons extends StatefulWidget {
  const SocialButtons({super.key});
  @override
  State<SocialButtons> createState() => _SocialButtonsState();
}

class _SocialButtonsState extends State<SocialButtons> with WidgetsBindingObserver {
  OAuthProvider? _busy;
  Timer? _guard;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _guard?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // browser se wapas aaye (cancel ya success) -> button dobara active
    if (state == AppLifecycleState.resumed && _busy != null) {
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) setState(() => _busy = null);
      });
    }
  }

  Future<void> _go(OAuthProvider p) async {
    if (_busy != null) return;
    setState(() => _busy = p);
    _guard?.cancel();
    _guard = Timer(const Duration(seconds: 25), () {
      if (mounted) setState(() => _busy = null);
    });
    try {
      final ok = await db.auth.signInWithOAuth(
        p,
        redirectTo: kIsWeb ? Uri.base.origin : kAuthRedirect,
        // Google: har baar "Choose an account" screen dikhao (apne aap purana account select na ho)
        queryParams: p == OAuthProvider.google ? {'prompt': 'select_account'} : null,
        authScreenLaunchMode: kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
      );
      if (!ok && mounted) {
        toast(context, 'Could not open the login page. Please try again.', error: true);
        setState(() => _busy = null);
      }
    } on AuthException catch (e) {
      if (mounted) {
        toast(context, e.message, error: true);
        setState(() => _busy = null);
      }
    } catch (e) {
      if (mounted) {
        toast(context, friendlyError(e), error: true);
        setState(() => _busy = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _btn('Continue with Google', 'assets/google.png', OAuthProvider.google),
        const SizedBox(height: 12),
        _btn('Continue with Facebook', 'assets/facebook.png', OAuthProvider.facebook),
      ],
    );
  }

  Widget _btn(String label, String asset, OAuthProvider p) {
    final loading = _busy == p;
    return Material(
      color: V.bg,
      shape: StadiumBorder(side: BorderSide(color: V.chipBorder)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: _busy != null ? null : () => _go(p),
        child: SizedBox(
          height: 52,
          width: double.infinity,
          child: Center(
            child: loading
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: V.maroon))
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(asset, width: 20, height: 20,
                          errorBuilder: (_, __, ___) => const SizedBox(width: 20, height: 20)),
                      const SizedBox(width: 12),
                      Text(label, style: ts(12.5, w: FontWeight.w500)),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
