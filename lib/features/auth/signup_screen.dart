import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../data/repos.dart';
import 'auth_scaffold.dart';
import 'social_buttons.dart';

/// "By signing up you agree to our Terms and Privacy Policy" (dono link asli website par khulte hain)
class _LegalLine extends StatelessWidget {
  const _LegalLine();

  Future<void> _open(String page) async {
    try {
      await launchUrl(Uri.parse('https://mailazz.github.io/veloure/$page'), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final base = ts(10.5, w: FontWeight.w300, color: V.muted, h: 1.5);
    final link = ts(10.5, w: FontWeight.w500, color: V.maroon, h: 1.5);
    Widget l(String t, String page) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _open(page),
          child: Text(t, style: link),
        );
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('By signing up you agree to our ', style: base),
        l('Terms', 'terms.html'),
        Text(' and ', style: base),
        l('Privacy Policy', 'privacy.html'),
        Text('.', style: base),
      ],
    );
  }
}

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});
  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _email = TextEditingController();
  final _user = TextEditingController();
  final _pw = TextEditingController();
  bool _show = false;
  bool _loading = false;
  String? _err;
  String? _userErr;
  bool? _userOk;
  Timer? _deb;

  @override
  void dispose() {
    _deb?.cancel();
    _email.dispose();
    _user.dispose();
    _pw.dispose();
    super.dispose();
  }

  void _onUser(String v) {
    _deb?.cancel();
    final u = v.trim().toLowerCase();
    setState(() {
      _userOk = null;
      _userErr = null;
    });
    if (u.isEmpty) return;
    if (!RegExp(r'^[a-z0-9_]{3,20}$').hasMatch(u)) {
      setState(() => _userErr = '3-20 characters: a-z, 0-9 and _ only');
      return;
    }
    _deb = Timer(const Duration(milliseconds: 450), () async {
      try {
        final ok = await AuthRepo().usernameAvailable(u);
        if (!mounted || _user.text.trim().toLowerCase() != u) return;
        setState(() {
          _userOk = ok;
          _userErr = ok ? null : 'This username is taken';
        });
      } catch (_) {}
    });
  }

  Future<void> _signup() async {
    final email = _email.text.trim();
    final u = _user.text.trim().toLowerCase();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() => _err = 'Enter a valid email address.');
      return;
    }
    if (!RegExp(r'^[a-z0-9_]{3,20}$').hasMatch(u) || _userOk == false) {
      setState(() => _err = 'Choose a valid, available username.');
      return;
    }
    final pwErr = passwordProblem(_pw.text);
    if (pwErr != null) {
      setState(() => _err = pwErr);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _err = null;
    });
    try {
      final hasSession = await AuthRepo().signUp(email, _pw.text, u);
      if (!hasSession && mounted) context.go('/check-email?email=${Uri.encodeComponent(email)}');
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Create account',
      subtitle: 'Join Veloure in a minute.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VField(
            controller: _email,
            hint: 'Email',
            prefix: Icon(VI.mail, size: 20, color: V.muted),
            keyboard: TextInputType.emailAddress,
            action: TextInputAction.next,
          ),
          const SizedBox(height: 12),
          VField(
            controller: _user,
            hint: 'Username',
            prefix: Icon(VI.user, size: 20, color: V.muted),
            action: TextInputAction.next,
            onChanged: _onUser,
            error: _userErr,
            suffix: _userOk == true ? Icon(VI.check, size: 20, color: V.maroon) : null,
          ),
          const SizedBox(height: 12),
          VField(
            controller: _pw,
            hint: 'Password (min 8, letters + numbers)',
            obscure: !_show,
            prefix: Icon(VI.lock, size: 20, color: V.muted),
            action: TextInputAction.done,
            onSubmitted: (_) => _signup(),
            suffix: GestureDetector(
              onTap: () => setState(() => _show = !_show),
              child: Icon(_show ? VI.eyeOff : VI.eye, size: 20, color: V.muted),
            ),
          ),
          const SizedBox(height: 14),
          if (_err != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(_err!, textAlign: TextAlign.center, style: ts(11.5, color: V.maroon)),
            ),
          PillButton('SIGN UP', loading: _loading, onPressed: _signup),
          const SizedBox(height: 10),
          const _LegalLine(),
          const OrDivider(),
          const SocialButtons(),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('Already have an account?', style: ts(12, w: FontWeight.w300, color: V.muted)),
              TextLink('LOG IN', onTap: () => context.go('/login')),
            ],
          ),
        ],
      ),
    );
  }
}

/// Password rule (Supabase Auth settings me bhi minimum 8 rakhein)
String? passwordProblem(String pw) {
  if (pw.length < 8) return 'Password must be at least 8 characters.';
  if (!RegExp(r'[A-Za-z]').hasMatch(pw) || !RegExp(r'[0-9]').hasMatch(pw)) {
    return 'Use both letters and numbers in your password.';
  }
  return null;
}

/// Sign up ke baad: email me aaya 6-digit code yahan daalo (link kholne ki zaroorat nahi).
/// Code sahi hote hi user login ho jata hai aur router khud profile setup par le jata hai.
class CheckEmailScreen extends StatefulWidget {
  final String email;
  const CheckEmailScreen({super.key, required this.email});
  @override
  State<CheckEmailScreen> createState() => _CheckEmailScreenState();
}

class _CheckEmailScreenState extends State<CheckEmailScreen> {
  final _code = TextEditingController();
  bool _sending = false;
  bool _verifying = false;
  String? _err;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _resend() async {
    setState(() {
      _sending = true;
      _err = null;
    });
    try {
      await AuthRepo().resendConfirmation(widget.email);
      if (mounted) toast(context, 'New code sent.');
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _verify() async {
    final c = _code.text.trim();
    if (!RegExp(r'^[0-9]{6,8}$').hasMatch(c)) {
      setState(() => _err = 'Enter the 6-digit code from your email.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _verifying = true;
      _err = null;
    });
    try {
      await AuthRepo().verifySignupCode(widget.email, c);
      // session mil gaya: router khud /setup par bhej dega
    } catch (e) {
      if (mounted) setState(() => _err = 'That code is wrong or expired. Check the latest email or send a new code.');
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Check your email',
      subtitle: 'We sent a 6-digit code to\n${widget.email}\nEnter it below. (Check Spam too.)',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VField(
            controller: _code,
            hint: '6-digit code',
              maxLength: 10,
              formatters: [FilteringTextInputFormatter.digitsOnly],
            prefix: Icon(VI.lock, size: 20, color: V.muted),
            keyboard: TextInputType.number,
            action: TextInputAction.done,
            onSubmitted: (_) => _verify(),
          ),
          const SizedBox(height: 14),
          if (_err != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(_err!, textAlign: TextAlign.center, style: ts(11.5, color: V.maroon)),
            ),
          PillButton('VERIFY EMAIL', loading: _verifying, onPressed: _verify),
          const SizedBox(height: 10),
          PillButton('SEND A NEW CODE', loading: _sending, outline: true, onPressed: _resend),
          const SizedBox(height: 14),
          Center(child: TextLink('BACK TO LOG IN', onTap: () => context.go('/login'))),
        ],
      ),
    );
  }
}
