import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/repos.dart';
import 'avatar_picker.dart';

/// Proper edit profile: photo, naam, username, bio, shehar, phone (sirf aapko dikhta hai).
/// v10: phone number SMS code se verify (jab admin settings me phone_verification ON ho).
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});
  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _name = TextEditingController();
  final _user = TextEditingController();
  final _bio = TextEditingController();
  final _phone = TextEditingController();
  String? _city;
  String? _avatar;
  Profile? _p;
  bool _loading = true;
  bool _saving = false;
  String? _err;
  String? _userErr;
  String _origUser = '';
  bool _phoneOn = false; // app_settings.phone_verification.enabled
  bool _phoneBusy = false;
  bool _changingPhone = false; // verified number badalne ke liye naya number likh rahe hain

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await ProfileRepo().get(myId);
      final phone = await ProfileRepo().getPhone();
      var phoneOn = false;
      try {
        final s = await db.from('app_settings').select('value').eq('key', 'phone_verification').maybeSingle();
        final v = s?['value'];
        phoneOn = v is Map && v['enabled'] == true;
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _p = p;
        _name.text = p?.fullName ?? '';
        _user.text = p?.username ?? '';
        _origUser = p?.username ?? '';
        _bio.text = p?.bio ?? '';
        _phone.text = phone ?? '';
        _city = p?.city;
        _avatar = p?.avatarUrl;
        _phoneOn = phoneOn;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() {
        _err = friendlyError(e);
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _user.dispose();
    _bio.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final u = _user.text.trim().toLowerCase();
    if (_name.text.trim().isEmpty) {
      setState(() => _err = 'Please enter your name.');
      return;
    }
    if (!RegExp(r'^[a-z0-9_]{3,20}$').hasMatch(u)) {
      setState(() => _userErr = '3-20 characters: a-z, 0-9 and _ only');
      return;
    }
    setState(() {
      _saving = true;
      _err = null;
      _userErr = null;
    });
    try {
      if (u != _origUser) {
        final ok = await AuthRepo().usernameAvailable(u);
        if (!ok) {
          setState(() {
            _userErr = 'This username is taken';
            _saving = false;
          });
          return;
        }
      }
      await ProfileRepo().update({
        'full_name': _name.text.trim(),
        'username': u,
        'bio': _bio.text.trim().isEmpty ? null : _bio.text.trim(),
        'city': _city,
        'setup_done': true,
      });
      // Verified number sirf SMS code se badalta hai (server bhi yahi check karta hai)
      if (!(_p?.phoneVerified ?? false)) {
        await ProfileRepo().setPhone(_phone.text.trim());
      }
      ref.invalidate(myProfileP);
      if (mounted) {
        toast(context, 'Profile saved.');
        context.pop();
      }
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// 0300 1234567 / 92300... / +92300... -> +923001234567 (sirf Pakistan mobile)
  String? _e164(String raw) {
    final d = raw.replaceAll(RegExp(r'\D'), '');
    if (RegExp(r'^03[0-9]{9}$').hasMatch(d)) return '+92${d.substring(1)}';
    if (RegExp(r'^923[0-9]{9}$').hasMatch(d)) return '+$d';
    if (RegExp(r'^3[0-9]{9}$').hasMatch(d)) return '+92$d';
    return null;
  }

  Future<void> _verifyPhone() async {
    final number = _e164(_phone.text);
    if (number == null) {
      setState(() => _err = 'Enter a Pakistani mobile number like 03001234567.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _phoneBusy = true;
      _err = null;
    });
    try {
      await AuthRepo().sendPhoneCode(number);
    } catch (e) {
      var m = friendlyError(e);
      if (m.toLowerCase().contains('already') || m.toLowerCase().contains('registered')) {
        m = 'This number is already used by another Veloure account.';
      }
      if (mounted) setState(() {
        _err = m;
        _phoneBusy = false;
      });
      return;
    }
    if (!mounted) return;
    setState(() => _phoneBusy = false);
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (c) => _PhoneCodeSheet(phone: number),
    );
    if (ok == true && mounted) {
      final p = await ProfileRepo().get(myId);
      final phone = await ProfileRepo().getPhone();
      ref.invalidate(myProfileP);
      if (!mounted) return;
      setState(() {
        _p = p ?? _p;
        _changingPhone = false;
        _phone.text = phone ?? number;
      });
      toast(context, 'Phone number verified.');
    }
  }

  Widget _phoneStatus() {
    final verified = (_p?.phoneVerified ?? false) && !_changingPhone;
    if (!verified && !_phoneOn) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(children: [
        if (verified) ...[
          Icon(VI.shield, size: 16, color: V.maroon),
          const SizedBox(width: 6),
          Text('VERIFIED NUMBER', style: ts(10.5, w: FontWeight.w600, ls: 2, color: V.maroon)),
        ] else
          Text('Not verified yet', style: ts(10.5, w: FontWeight.w300, color: V.muted)),
        const Spacer(),
        if (_phoneOn)
          _phoneBusy
              ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: V.maroon))
              : TextLink(verified ? 'CHANGE NUMBER' : 'VERIFY NUMBER', onTap: () {
                  if (verified) {
                    // naya number likhne do, phir dobara VERIFY
                    setState(() {
                      _changingPhone = true;
                      _phone.clear();
                    });
                  } else {
                    _verifyPhone();
                  }
                }),
      ]),
    );
  }

  Widget _label(String t, {String? hint}) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 20, 0, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.toUpperCase(), style: ts(10.5, w: FontWeight.w600, ls: 2, color: V.maroon)),
          if (hint != null) Padding(padding: const EdgeInsets.only(top: 3), child: Text(hint, style: ts(10.5, w: FontWeight.w300, color: V.muted))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const ScreenTitle('Edit profile'),
          Expanded(
            child: _loading
                ? Center(child: CircularProgressIndicator(color: V.maroon))
                : _p == null
                    ? ErrorState(_err ?? 'Could not load your profile.', onRetry: _load)
                    : SingleChildScrollView(
                        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Center(
                            child: AvatarPicker(
                              url: _avatar,
                              name: _name.text.isEmpty ? _p!.username : _name.text,
                              onChanged: (u) {
                                setState(() => _avatar = u);
                                ref.invalidate(myProfileP);
                              },
                            ),
                          ),
                          const SizedBox(height: 6),
                          Center(child: Text('Tap the photo to change it', style: ts(11, w: FontWeight.w300, color: V.muted))),
                          _label('Full name'),
                          VField(controller: _name, hint: 'Your name', caps: TextCapitalization.words, onChanged: (_) => setState(() {})),
                          _label('Username'),
                          VField(controller: _user, hint: 'username', prefixText: '@', error: _userErr),
                          _label('Bio', hint: 'A line about you and your style'),
                          VField(controller: _bio, hint: 'Write something short', maxLines: 4, minLines: 3, maxLength: 160, caps: TextCapitalization.sentences),
                          _label('City'),
                          Container(
                            height: 50,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(color: V.fill, borderRadius: BorderRadius.circular(14)),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: kCities.contains(_city) ? _city : null,
                                isExpanded: true,
                                hint: Text(_city ?? 'Select your city', style: ts(12.5, w: FontWeight.w300, color: V.muted)),
                                style: ts(13),
                                borderRadius: BorderRadius.circular(14),
                                dropdownColor: V.bg,
                                items: [for (final c in kCities) DropdownMenuItem(value: c, child: Text(c, style: ts(13)))],
                                onChanged: (v) => setState(() => _city = v),
                              ),
                            ),
                          ),
                          _label('Phone', hint: 'Only you can see this. It is never shown on your profile.'),
                          VField(
                            controller: _phone,
                            hint: '03XX XXXXXXX',
                            keyboard: TextInputType.phone,
                            readOnly: (_p!.phoneVerified) && !_changingPhone,
                            prefix: Icon(VI.phone, size: 19, color: V.muted),
                          ),
                          _phoneStatus(),
                          const SizedBox(height: 24),
                          if (_err != null)
                            Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_err!, textAlign: TextAlign.center, style: ts(11.5, color: V.maroon))),
                          PillButton('SAVE', loading: _saving, onPressed: _save),
                        ]),
                      ),
          ),
        ]),
      ),
    );
  }
}

/// SMS me aaya 6-digit code (Supabase phone_change OTP). true = verify ho gaya.
class _PhoneCodeSheet extends StatefulWidget {
  final String phone;
  const _PhoneCodeSheet({required this.phone});
  @override
  State<_PhoneCodeSheet> createState() => _PhoneCodeSheetState();
}

class _PhoneCodeSheetState extends State<_PhoneCodeSheet> {
  final _code = TextEditingController();
  bool _busy = false;
  bool _resending = false;
  String? _err;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final c = _code.text.trim();
    if (!RegExp(r'^[0-9]{6}$').hasMatch(c)) {
      setState(() => _err = 'Enter the 6-digit code from the SMS.');
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await AuthRepo().verifyPhoneCode(widget.phone, c);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _err = 'That code is wrong or expired. Send a new code and try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    setState(() {
      _resending = true;
      _err = null;
    });
    try {
      await AuthRepo().sendPhoneCode(widget.phone);
      if (mounted) toast(context, 'New code sent.');
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('VERIFY YOUR NUMBER', textAlign: TextAlign.center, style: ts(13, w: FontWeight.w600, ls: 3, color: V.maroon)),
            const SizedBox(height: 8),
            Text('We sent a 6-digit code by SMS to ${widget.phone}.',
                textAlign: TextAlign.center, style: ts(12, w: FontWeight.w300, color: V.muted, h: 1.5)),
            const SizedBox(height: 18),
            VField(
              controller: _code,
              hint: '6-digit code',
              maxLength: 10,
              formatters: [FilteringTextInputFormatter.digitsOnly],
              keyboard: TextInputType.number,
              prefix: Icon(VI.lock, size: 20, color: V.muted),
              action: TextInputAction.done,
              onSubmitted: (_) => _verify(),
            ),
            const SizedBox(height: 14),
            if (_err != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(_err!, textAlign: TextAlign.center, style: ts(11.5, color: V.maroon)),
              ),
            PillButton('VERIFY', loading: _busy, onPressed: _verify),
            const SizedBox(height: 4),
            Center(child: TextLink('SEND A NEW CODE', color: V.muted, onTap: (_busy || _resending) ? null : _resend)),
          ]),
        ),
      ),
    );
  }
}
