import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../data/repos.dart';
import 'auth_scaffold.dart';
import 'social_buttons.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _id = TextEditingController();
  final _pw = TextEditingController();
  bool _show = false;
  bool _loading = false;
  String? _err;
  bool _seen = false; // pehle is device par login ho chuka hai?

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((sp) {
      if (mounted) setState(() => _seen = sp.getBool('veloure_seen_login') ?? false);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _id.dispose();
    _pw.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final id = _id.text.trim();
    final pw = _pw.text;
    if (id.isEmpty || pw.isEmpty) {
      setState(() => _err = 'Enter your email and password.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _err = null;
    });
    try {
      await AuthRepo().signInEmailOrUsername(id, pw);
      // router khud home par bhej dega
    } on EmailNotConfirmed catch (e) {
      // Email abhi verify nahi hua: naya code bhejo aur code wali screen kholo
      try {
        await AuthRepo().resendConfirmation(e.email);
      } catch (_) {}
      if (mounted) context.go('/check-email?email=${Uri.encodeComponent(e.email)}');
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: _seen ? 'Welcome back' : 'Welcome',
      subtitle: 'Rent or buy dresses from real people.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VField(
            controller: _id,
            hint: 'Email',
            prefix: Icon(VI.mail, size: 20, color: V.muted),
            keyboard: TextInputType.emailAddress,
            action: TextInputAction.next,
          ),
          const SizedBox(height: 12),
          VField(
            controller: _pw,
            hint: 'Password',
            obscure: !_show,
            prefix: Icon(VI.lock, size: 20, color: V.muted),
            action: TextInputAction.done,
            onSubmitted: (_) => _login(),
            suffix: GestureDetector(
              onTap: () => setState(() => _show = !_show),
              child: Icon(_show ? VI.eyeOff : VI.eye, size: 20, color: V.muted),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextLink('FORGOT PASSWORD?', color: V.muted, onTap: () => context.push('/forgot')),
          ),
          if (_err != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(_err!, textAlign: TextAlign.center, style: ts(11.5, color: V.maroon)),
            ),
          PillButton('LOG IN', loading: _loading, onPressed: _login),
          const OrDivider(),
          const SocialButtons(),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('New here?', style: ts(12, w: FontWeight.w300, color: V.muted)),
              TextLink('CREATE ACCOUNT', onTap: () => context.go('/signup')),
            ],
          ),
        ],
      ),
    );
  }
}
