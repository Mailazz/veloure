import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/safety.dart';
import '../../data/models.dart';
import '../../data/repos.dart';

const _cats = {
  'messages': 'Messages',
  'requests': 'Rental requests',
  'favourites': 'Saves on my listings',
  'reminders': 'Reminders (handover, return)',
  'reviews': 'Reviews',
  'updates': 'Tips and updates',
};

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  Map<String, dynamic> _prefs = {};
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await ProfileRepo().get(myId);
      if (mounted) setState(() {
        _prefs = {...(p?.notifPrefs ?? {})};
        _loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  bool _on(String k) => _prefs[k] != false;

  Future<void> _toggle(String k, bool v) async {
    final old = {..._prefs};
    setState(() => _prefs[k] = v);
    try {
      await ProfileRepo().setNotifPrefs(_prefs);
    } catch (e) {
      if (mounted) {
        setState(() => _prefs = old);
        toast(context, friendlyError(e), error: true);
      }
    }
  }

  Future<void> _logout() async {
    final ok = await confirmDialog(context, title: 'Log out?', message: 'You can log back in any time.', yes: 'LOG OUT');
    if (ok) await AuthRepo().signOut();
  }

  /// Password ya code mangne wala chhota dialog (app ke baqi dialogs jaisa)
  Future<String?> _ask({required String title, required String message, required String hint, bool secret = false}) {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title, style: ts(15, w: FontWeight.w600)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(message, style: ts(12.5, w: FontWeight.w300, h: 1.5)),
          const SizedBox(height: 14),
          VField(
            controller: c,
            hint: hint,
            obscure: secret,
            keyboard: secret ? TextInputType.visiblePassword : TextInputType.number,
            formatters: secret ? null : [FilteringTextInputFormatter.digitsOnly],
            prefix: Icon(VI.lock, size: 20, color: V.muted),
          ),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d),
              child: Text('CANCEL', style: ts(11, w: FontWeight.w600, color: V.muted, ls: 1.5))),
          TextButton(
              onPressed: () => Navigator.pop(d, c.text),
              child: Text('DELETE', style: ts(11, w: FontWeight.w600, color: V.maroon, ls: 1.5))),
        ],
      ),
    );
  }

  /// Delete se pehle pehchan: password wale account se password, Google/Facebook wale se email code.
  /// Password server par check hota hai (app ko bypass karke bhi delete nahi ho sakta).
  Future<void> _delete() async {
    final ok = await confirmDialog(context,
        title: 'Delete account?',
        message: 'Your profile, listings, chats and reviews will be deleted permanently. This cannot be undone.',
        yes: 'DELETE');
    if (!ok || !mounted) return;
    final repo = AuthRepo();
    try {
      String? password;
      if (repo.hasPassword) {
        password = await _ask(
            title: 'Enter your password',
            message: 'To keep your account safe, enter your password to confirm.',
            hint: 'Password',
            secret: true);
        if (password == null || password.isEmpty) return;
      } else {
        await repo.sendDeleteCode();
        if (!mounted) return;
        final code = await _ask(
            title: 'Enter the code',
            message: 'We sent a 6-digit code to ${repo.myEmail}. (Check Spam too.)',
            hint: '6-digit code');
        if (code == null || code.trim().isEmpty) return;
        await repo.verifyDeleteCode(code);
      }
      final r = await repo.deleteAccount(password: password);
      if (!mounted) return;
      switch (r) {
        case 'deleted':
          break; // logout ho gaya, router login par le jayega
        case 'wrong_password':
          toast(context, 'Wrong password. Your account was not deleted.', error: true);
        case 'too_many':
          toast(context, 'Too many wrong tries. Please try again in an hour.', error: true);
        case 'need_code':
          toast(context, 'Please confirm with the email code first.', error: true);
        default:
          toast(context, 'Could not delete your account. Please try again.', error: true);
      }
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  Widget _row(IconData i, String t, VoidCallback tap, {Color? color}) => InkWell(
        onTap: tap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
          child: Row(children: [
            Icon(i, size: 22, color: V.maroon),
            const SizedBox(width: 16),
            Expanded(child: Text(t, style: ts(13.5, color: color))),
            Icon(VI.forward, size: 16, color: V.muted),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          // Upar daayein chand/suraj: Dark <-> Light
          const ScreenTitle('Settings', actions: [ThemeToggleButton()]),
          Expanded(
            child: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
              const Heading('Notifications'),
              if (!_loaded)
                Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator(color: V.maroon)))
              else
                for (final e in _cats.entries)
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                    activeColor: Colors.white,
                    activeTrackColor: V.brand,
                    title: Text(e.value, style: ts(13.5)),
                    value: _on(e.key),
                    onChanged: (v) => _toggle(e.key, v),
                  ),
              const Heading('Alerts'),
              _row(VI.bell, 'Saved alerts', () => context.push('/alerts')),
              const Heading('Safety'),
              _row(VI.block, 'Blocked users', () => context.push('/blocked')),
              _row(VI.info, 'Contact support', () => emailSupport(context)),
              const Heading('About'),
              // App ke andar wale terms (inmein "Veloure sirf platform hai" wali nayi shartein hain)
              _row(VI.list, 'Terms of use', () => context.push('/legal/terms')),
              _row(VI.shield, 'Privacy policy', () => launchUrl(Uri.parse('https://mailazz.github.io/veloure/privacy.html'), mode: LaunchMode.externalApplication)),
              const Heading('Account'),
              _row(VI.trash, 'Delete account', _delete, color: V.maroon),
              const SizedBox(height: 28),
              Center(child: Text('Veloure 1.0', style: ts(11, w: FontWeight.w300, color: V.muted))),
              const SizedBox(height: 18),
              // Log out sabse neeche, chhota aur door: galti se na dab jaye
              Center(child: TextLink('LOG OUT', color: V.muted, onTap: _logout)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class BlockedScreen extends StatefulWidget {
  const BlockedScreen({super.key});
  @override
  State<BlockedScreen> createState() => _BlockedScreenState();
}

class _BlockedScreenState extends State<BlockedScreen> {
  List<Profile>? _items;
  String? _err;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final l = await ProfileRepo().blocked();
      if (mounted) setState(() {
        _items = l;
        _err = null;
      });
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const ScreenTitle('Blocked users'),
          Expanded(
            child: _err != null
                ? ErrorState(_err!, onRetry: _load)
                : items == null
                    ? Center(child: CircularProgressIndicator(color: V.maroon))
                    : items.isEmpty
                        ? const EmptyState('You have not blocked anyone.', icon: VI.block)
                        : ListView(children: [
                            for (final p in items)
                              ListTile(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                                leading: Avatar(url: p.avatarUrl, name: p.displayName, size: 44),
                                title: Text(p.displayName, style: ts(13.5, w: FontWeight.w500)),
                                subtitle: Text('@${p.username}', style: ts(11, w: FontWeight.w300, color: V.muted)),
                                trailing: TextLink('UNBLOCK', onTap: () async {
                                  try {
                                    await ProfileRepo().unblock(p.id);
                                    _load();
                                  } catch (e) {
                                    if (context.mounted) toast(context, friendlyError(e), error: true);
                                  }
                                }),
                              ),
                          ]),
          ),
        ]),
      ),
    );
  }
}

/// Terms / Privacy placeholder: launch se pehle apna asli text yahan daalna.
class LegalScreen extends StatelessWidget {
  final String kind;
  const LegalScreen({super.key, required this.kind});
  @override
  Widget build(BuildContext context) {
    final terms = kind == 'terms';
    final text = terms
        ? 'Terms of use (Veloure)\n\n'
            '1. Veloure is only a platform. It helps people find each other to rent, buy or sell dresses and accessories. Veloure does not own, check, store or deliver any item.\n\n'
            '2. Every deal is between the users only. Price, rent, security deposit, payment, handover and return are agreed and done directly between the two users. Veloure does not take, hold or send any money and is not a party to any deal.\n\n'
            '3. Veloure is not responsible for any loss, damage, late return, non-payment, fraud, injury or dispute that comes from a deal or a meeting between users. You use the app and make deals at your own risk.\n\n'
            '4. The rental agreement, condition photos and chat in the app are only a record that the two users create for themselves. Veloure may look at them when you report a problem, but Veloure does not guarantee any outcome.\n\n'
            '5. You must be honest. Fake listings, stolen photos, scams, asking for advance payment, harassment and spam can lead to removal of content and blocking of your account.\n\n'
            '6. You are responsible for the items you list, for having the right to rent or sell them, and for the photos you upload.\n\n'
            '7. The Verified badge only means an admin looked at an ID card and a selfie. It is not a guarantee about a person.\n\n'
            '8. Veloure may change these terms. If you keep using the app after a change, you accept the new terms.'
        : 'This is a placeholder privacy policy for the Veloure student project.\n\n'
            '1. We store your email, username, profile details, listings, messages and reviews to run the app.\n'
            '2. Your phone number (if you add it) is private and only visible to you.\n'
            '3. Other users can see your name, photo, city, bio, listings and reviews.\n'
            '4. You can delete your account in Settings, which removes your data.\n\n'
            'Replace this text with your final privacy policy before public launch.';
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          ScreenTitle(terms ? 'Terms of use' : 'Privacy policy'),
          Expanded(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: Text(text, style: ts(12.5, w: FontWeight.w300, h: 1.7)))),
        ]),
      ),
    );
  }
}
