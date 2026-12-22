import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/auth_state.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../data/repos.dart';
import 'auth_scaffold.dart';

/// v11: email code ke baad doosra qadam. Mobile number par SMS code aata hai.
/// Ek number sirf ek Veloure account par lag sakta hai (Supabase khud rokta hai),
/// isliye har fake Gmail ke saath naya account banana mushkil ho jata hai.
class VerifyPhoneScreen extends StatefulWidget {
  const VerifyPhoneScreen({super.key});
  @override
  State<VerifyPhoneScreen> createState() => _VerifyPhoneScreenState();
}

class _VerifyPhoneScreenState extends State<VerifyPhoneScreen> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  String? _number; // +923001234567, code bhejne ke baad
  bool _loading = false;
  String? _err;

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  /// 0300 1234567 / 92300... / +92300... -> +923001234567 (sirf Pakistan mobile)
  String? _e164(String raw) {
    final d = raw.replaceAll(RegExp(r'\D'), '');
    if (RegExp(r'^03[0-9]{9}$').hasMatch(d)) return '+92${d.substring(1)}';
    if (RegExp(r'^923[0-9]{9}$').hasMatch(d)) return '+$d';
    if (RegExp(r'^3[0-9]{9}$').hasMatch(d)) return '+92$d';
    return null;
  }

  Future<void> _send() async {
    final n = _e164(_number ?? _phone.text);
    if (n == null) {
      setState(() => _err = 'Enter a Pakistani mobile number like 03001234567.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _err = null;
    });
    try {
      await AuthRepo().sendPhoneCode(n);
      if (mounted) setState(() => _number = n);
    } catch (e) {
      var m = friendlyError(e);
      if (m.toLowerCase().contains('already') || m.toLowerCase().contains('registered')) {
        m = 'This number is already used by another Veloure account.';
      }
      if (mounted) setState(() => _err = m);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verify() async {
    final c = _code.text.trim();
    if (!RegExp(r'^[0-9]{6}$').hasMatch(c)) {
      setState(() => _err = 'Enter the 6-digit code from the SMS.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _err = null;
    });
    try {
      await AuthRepo().verifyPhoneCode(_number!, c);
      authNotifier.markPhoneVerified(); // router khud aage (setup / home) le jayega
    } catch (e) {
      if (mounted) setState(() => _err = 'That code is wrong or expired. Send a new code and try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _error() => _err == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(_err!, textAlign: TextAlign.center, style: ts(11.5, color: V.maroon)),
        );

  @override
  Widget build(BuildContext context) {
    final sent = _number != null;
    return AuthScaffold(
      title: 'Verify your phone',
      subtitle: sent
          ? 'We sent a 6-digit code by SMS to $_number. Enter it below.'
          : 'One last step. We will send a code to your mobile number. Your number is never shown to anyone.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!sent) ...[
            VField(
              controller: _phone,
              hint: '03XX XXXXXXX',
              prefix: Icon(VI.phone, size: 20, color: V.muted),
              keyboard: TextInputType.phone,
              action: TextInputAction.done,
              onSubmitted: (_) => _send(),
            ),
            const SizedBox(height: 14),
            _error(),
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
            _error(),
            PillButton('VERIFY', loading: _loading, onPressed: _verify),
            const SizedBox(height: 6),
            Center(child: TextLink('SEND A NEW CODE', color: V.muted, onTap: _loading ? null : _send)),
            Center(
              child: TextLink('CHANGE NUMBER', color: V.muted, onTap: _loading ? null : () => setState(() {
                    _number = null;
                    _code.clear();
                    _err = null;
                  })),
            ),
          ],
          const SizedBox(height: 10),
          Center(child: TextLink('LOG OUT', color: V.muted, onTap: () => AuthRepo().signOut())),
        ],
      ),
    );
  }
}
