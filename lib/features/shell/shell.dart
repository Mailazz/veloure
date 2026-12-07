import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../data/v4.dart';
import '../../data/repos.dart';
import '../../core/widgets/common.dart';
import '../trust/next_action_card.dart';

/// Floating pill bar: Home, Search, + (maroon), Chats, Profile. Labels nahi.
class AppShell extends ConsumerStatefulWidget {
  final StatefulNavigationShell shell;
  const AppShell({super.key, required this.shell});
  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  // Tour yahan se nahi khulta. Wo sirf naye account ke profile-setup ke baad ek baar aata hai
  // (setup_screen.dart), taake purane account se login karne par dobara na aaye.
  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    final online = ref.watch(onlineP).valueOrNull ?? true;
    final me = ref.watch(myProfileP).valueOrNull;
    final unread = ref.watch(chatsUnreadP);
    final cur = shell.currentIndex; // 0 home, 1 search, 2 chats, 3 profile
    Widget item(IconData icon, int branch, {bool dot = false}) {
      final sel = cur == branch;
      return Expanded(
        child: InkResponse(
          radius: 28,
          onTap: () => shell.goBranch(branch, initialLocation: sel),
          child: SizedBox(
            height: 56,
            child: Center(
              child: Stack(clipBehavior: Clip.none, children: [
                Icon(icon, size: 26, color: sel ? V.maroon : V.muted),
                if (dot)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                          color: V.maroon,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5)),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      extendBody: true,
      body: Column(children: [
        if (!online) const SafeArea(bottom: false, child: OfflineBanner()),
        if (me != null && me.isBanned)
          Container(
            width: double.infinity,
            color: const Color(0xFF8A1D2F),
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: SafeArea(
              bottom: false,
              child: Row(children: [
                Expanded(child: Text('Your account is restricted. You can read chats but not post or send.', style: ts(11, color: Colors.white, h: 1.4))),
                TextButton(
                  onPressed: () => AuthRepo().signOut(),
                  child: Text('SIGN OUT', style: ts(10.5, w: FontWeight.w600, ls: 1.2, color: Colors.white)),
                ),
              ]),
            ),
          ),
        Expanded(child: shell),
      ]),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 14),
          child: Container(
            height: 62,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(31),
              boxShadow: [
                BoxShadow(color: V.maroon.withOpacity(0.14), blurRadius: 24, offset: const Offset(0, 8)),
                BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 6, offset: const Offset(0, 1)),
              ],
            ),
            child: Row(
              children: [
                item(VI.home, 0),
                item(VI.search, 1),
                Expanded(
                  child: Center(
                    child: GestureDetector(
                      onTap: () => context.push('/create'),
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: V.maroon,
                          shape: BoxShape.circle,
                          boxShadow: [BoxShadow(color: V.maroon.withOpacity(0.35), blurRadius: 12, offset: const Offset(0, 5))],
                        ),
                        child: const Icon(VI.plus, color: Colors.white, size: 24),
                      ),
                    ),
                  ),
                ),
                item(VI.chat, 2, dot: unread > 0),
                item(VI.user, 3),
              ],
            ),
          ),
        ),
      ),
    );
  }
}