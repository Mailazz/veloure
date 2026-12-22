import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../core/auth_state.dart';
import '../../data/repos.dart';
import 'auth_scaffold.dart';
import 'signup_screen.dart' show passwordProblem;

class ForgotScreen extends StatefulWidget {
  const ForgotScreen({super.key});
  @override
  State<ForgotScreen> createState() => _ForgotScreenState();
}

class _ForgotScreenState extends State<ForgotScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  bool _loading = false;
  bool _sent = false;
  String? _err;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final e = _email.text.trim();
    if (!e.contains('@')) {
      setState(() => _err = 'Enter the email you signed up with.');
      return;
    }
    setState(() {
      _loading = true;
      _err = null;
    });
    try {
      await AuthRepo().resetPassword(e);
      if (mounted) setState(() => _sent = true);
    } catch (x) {
      var m = friendlyError(x);
      if (m.toLowerCase().contains('rate limit') || m.toLowerCase().contains('seconds')) {
        m = 'Too many tries. Please wait a minute and try again.';
      }
      if (mounted) setState(() => _err = m);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verify() async {
    final c = _code.text.trim();
    if (c.length < 6) {
      setState(() => _err = 'Enter the 6-digit code from your email.');
      return;
    }
    setState(() {
      _loading = true;
      _err = null;
    });
    // verify ke baad router ko seedha "New password" screen par bhejna hai
    authNotifier.recovery = true;
    try {
      await AuthRepo().verifyRecoveryCode(_email.text, c);
    } catch (x) {
      authNotifier.recovery = false;
      if (mounted) setState(() => _err = 'That code is wrong or expired. Check the latest email or send a new code.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      back: true,
      title: 'Forgot password',
      subtitle: _sent
          ? 'We sent a 6-digit code to ${_email.text.trim()}. Enter it below. (Check Spam too.)'
          : 'Enter your email and we will send you a code to reset your password.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!_sent) ...[
            VField(
              controller: _email,
              hint: 'Email',
              prefix: Icon(VI.mail, size: 20, color: V.muted),
              keyboard: TextInputType.emailAddress,
              action: TextInputAction.done,
              onSubmitted: (_) => _send(),
            ),
            const SizedBox(height: 14),
            if (_err != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(_err!, textAlign: TextAlign.center, style: ts(11.5, color: V.maroon)),
              ),
            PillButton('SEND CODE', loading: _loading, onPressed: _send),
          ] else ...[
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
            PillButton('VERIFY CODE', loading: _loading, onPressed: _verify),
            const SizedBox(height: 6),
            Center(child: TextLink('SEND A NEW CODE', color: V.muted, onTap: _loading ? null : _send)),
            Center(child: TextLink('BACK TO LOG IN', color: V.muted, onTap: () => context.go('/login'))),
          ],
        ],
      ),
    );
  }
}

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});
  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _pw = TextEditingController();
  bool _show = false;
  bool _loading = false;
  String? _err;

  @override
  void dispose() {
    _pw.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final pwErr = passwordProblem(_pw.text);
    if (pwErr != null) {
      setState(() => _err = pwErr);
      return;
    }
    setState(() {
      _loading = true;
      _err = null;
    });
    try {
      await AuthRepo().updatePassword(_pw.text);
      authNotifier.endRecovery();
      if (mounted) {
        toast(context, 'Password updated.');
        context.go('/home');
      }
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'New password',
      subtitle: 'Choose a new password for your account.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VField(
            controller: _pw,
            hint: 'New password (min 8, letters + numbers)',
            obscure: !_show,
            prefix: Icon(VI.lock, size: 20, color: V.muted),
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
          PillButton('SAVE PASSWORD', loading: _loading, onPressed: _save),
        ],
      ),
    );
  }
}
