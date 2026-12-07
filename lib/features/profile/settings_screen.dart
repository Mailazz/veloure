import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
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

  Future<void> _delete() async {
    final ok = await confirmDialog(context,
        title: 'Delete account?',
        message: 'Your profile, listings, chats and reviews will be deleted permanently. This cannot be undone.',
        yes: 'DELETE');
    if (!ok) return;
    try {
      await AuthRepo().deleteAccount();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  Widget _row(IconData i, String t, VoidCallback tap, {Color color = V.ink}) => InkWell(
        onTap: tap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
          child: Row(children: [
            Icon(i, size: 22, color: V.maroon),
            const SizedBox(width: 16),
            Expanded(child: Text(t, style: ts(13.5, color: color))),
            const Icon(VI.forward, size: 16, color: V.muted),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const ScreenTitle('Settings'),
          Expanded(
            child: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
              const Heading('Notifications'),
              if (!_loaded)
                const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator(color: V.maroon)))
              else
                for (final e in _cats.entries)
                  SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                    activeColor: Colors.white,
                    activeTrackColor: V.maroon,
                    title: Text(e.value, style: ts(13.5)),
                    value: _on(e.key),
                    onChanged: (v) => _toggle(e.key, v),
                  ),
              const Heading('Alerts'),
              _row(VI.bell, 'Saved alerts', () => context.push('/alerts')),
              const Heading('Safety'),
              _row(VI.block, 'Blocked users', () => context.push('/blocked')),
              const Heading('About'),
              _row(VI.list, 'Terms of use', () => launchUrl(Uri.parse('https://mailazz.github.io/veloure/terms.html'), mode: LaunchMode.externalApplication)),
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
                    ? const Center(child: CircularProgressIndicator(color: V.maroon))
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
        ? 'These are placeholder terms for the Veloure student project.\n\n'
            '1. Veloure connects people who want to rent, buy or sell dresses and accessories.\n'
            '2. Veloure does not process payments, hold deposits or deliver items. Users agree on price, deposit and handover directly with each other.\n'
            '3. Be honest in your listings and respectful in chats. Fake listings, scams, harassment and spam can lead to removal of content or your account.\n'
            '4. You are responsible for the items you list and for any agreement you make with another user.\n\n'
            'Replace this text with your final terms before public launch.'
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