import 'package:flutter/material.dart';
import 'dart:async';
import 'package:go_router/go_router.dart';
import 'core/auth_state.dart';
import 'core/theme.dart';
import 'features/admin/admin_dispute_evidence.dart';
import 'features/admin/admin_home.dart';
import 'features/admin/admin_lists.dart';
import 'features/admin/admin_queue.dart';
import 'features/admin/admin_settings.dart';
import 'features/money/boost_screen.dart';
import 'features/money/pro_screen.dart';
import 'features/money/verify_screen.dart';
import 'features/trust/help_screens.dart';
import 'features/trust/report_problem_screen.dart';
import 'features/trust/submissions_screen.dart';
import 'features/auth/forgot_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/setup_screen.dart';
import 'features/auth/signup_screen.dart';
import 'features/auth/verify_phone_screen.dart';
import 'features/chats/chat_room.dart';
import 'features/chats/inbox_screen.dart';
import 'features/create/create_screen.dart';
import 'features/favourites/favourites_screen.dart';
import 'features/home/home_screen.dart';
import 'features/listing/listing_detail.dart';
import 'features/notifications/notifications_screen.dart';
import 'features/profile/edit_profile.dart';
import 'features/search/alerts_screen.dart';
import 'features/profile/my_listings.dart';
import 'features/profile/my_requests.dart';
import 'features/profile/profile_screen.dart';
import 'features/profile/public_profile.dart';
import 'features/profile/reviews_screen.dart';
import 'features/profile/settings_screen.dart';
import 'features/search/search_screen.dart';
import 'features/shell/shell.dart';

const _publicPaths = {'/login', '/signup', '/forgot', '/check-email'};

final _rootKey = GlobalKey<NavigatorState>();

/// Lazy: pehli baar access par banta hai (main() me Supabase init + authNotifier ke baad).
final GoRouter appRouter = GoRouter(
  navigatorKey: _rootKey,
  initialLocation: '/start',
  refreshListenable: authNotifier,
  redirect: (context, state) {
    final loc = state.uri.path;
    final host = state.uri.host;
    final a = authNotifier;

    // App kholte hi chhota sa logo splash (apna kaam khatam karke khud aage bhej deta hai)
    if (loc == '/start') return null;

    // OAuth deep link: veloure://login-callback/?code=...
    // supabase_flutter code ko khud exchange kar leta hai; router sirf sahi screen par bhejta hai.
    if (host == 'login-callback' || loc.contains('login-callback')) {
      return a.loggedIn ? '/home' : '/login';
    }
    if (!a.loggedIn) return _publicPaths.contains(loc) ? null : '/login';
    if (a.recovery) return loc == '/reset-password' ? null : '/reset-password';
    if (a.setupDone == null || a.phoneOk == null) return loc == '/splash' ? null : '/splash';
    // v11: email ke baad phone (SMS code) verify, phir profile setup
    if (a.phoneOk == false) return loc == '/verify-phone' ? null : '/verify-phone';
    if (a.setupDone == false) return loc == '/setup' ? null : '/setup';
    if (_publicPaths.contains(loc) || loc == '/' || loc == '/splash' || loc == '/setup' || loc == '/reset-password' || loc == '/verify-phone') {
      return '/home';
    }
    return null;
  },
  errorBuilder: (c, s) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Page not found', style: ts(15, w: FontWeight.w500, color: V.maroon)),
          const SizedBox(height: 16),
          TextButton(onPressed: () => c.go('/home'), child: Text('GO HOME', style: ts(11, w: FontWeight.w600, ls: 2, color: V.maroon))),
        ]),
      ),
    ),
  ),
  routes: [
    GoRoute(path: '/', redirect: (c, s) => '/home'),
    GoRoute(path: '/start', builder: (c, s) => const _Start()),
    GoRoute(path: '/splash', builder: (c, s) => const _Splash()),
    GoRoute(path: '/login', builder: (c, s) => const LoginScreen()),
    GoRoute(path: '/signup', builder: (c, s) => const SignUpScreen()),
    GoRoute(path: '/forgot', builder: (c, s) => const ForgotScreen()),
    GoRoute(path: '/reset-password', builder: (c, s) => const ResetPasswordScreen()),
    GoRoute(path: '/check-email', builder: (c, s) => CheckEmailScreen(email: s.uri.queryParameters['email'] ?? '')),
    GoRoute(path: '/setup', builder: (c, s) => const SetupScreen()),
    GoRoute(path: '/verify-phone', builder: (c, s) => const VerifyPhoneScreen()),
    StatefulShellRoute.indexedStack(
      builder: (c, s, shell) => AppShell(shell: shell),
      branches: [
        StatefulShellBranch(routes: [GoRoute(path: '/home', builder: (c, s) => const HomeScreen())]),
        StatefulShellBranch(routes: [GoRoute(path: '/search', builder: (c, s) => const SearchScreen())]),
        StatefulShellBranch(routes: [GoRoute(path: '/chats', builder: (c, s) => const InboxScreen())]),
        StatefulShellBranch(routes: [GoRoute(path: '/profile', builder: (c, s) => const ProfileScreen())]),
      ],
    ),
    GoRoute(path: '/listing/:id', builder: (c, s) => ListingDetailScreen(id: s.pathParameters['id']!)),
    GoRoute(path: '/create', builder: (c, s) => CreateScreen(editId: s.uri.queryParameters['edit'])),
    GoRoute(path: '/chat/:id', builder: (c, s) => ChatRoomScreen(id: s.pathParameters['id']!)),
    GoRoute(path: '/favourites', builder: (c, s) => const FavouritesScreen()),
    GoRoute(path: '/notifications', builder: (c, s) => const NotificationsScreen()),
    GoRoute(path: '/edit-profile', builder: (c, s) => const EditProfileScreen()),
    GoRoute(path: '/user/:id', builder: (c, s) => PublicProfileScreen(id: s.pathParameters['id']!)),
    GoRoute(path: '/reviews/:id', builder: (c, s) => ReviewsScreen(userId: s.pathParameters['id']!)),
    GoRoute(path: '/my-listings', builder: (c, s) => MyListingsScreen(tab: int.tryParse(s.uri.queryParameters['tab'] ?? '') ?? 0)),
    GoRoute(path: '/requests', builder: (c, s) => MyRequestsScreen(tab: int.tryParse(s.uri.queryParameters['tab'] ?? '') ?? 0)),
    GoRoute(path: '/settings', builder: (c, s) => const SettingsScreen()),
    GoRoute(path: '/blocked', builder: (c, s) => const BlockedScreen()),
    GoRoute(path: '/alerts', builder: (c, s) => const AlertsScreen()),
    GoRoute(path: '/verify', builder: (c, s) => const VerifyScreen()),
    GoRoute(path: '/boost/:id', builder: (c, s) => BoostScreen(listingId: s.pathParameters['id']!)),
    GoRoute(path: '/pro', builder: (c, s) => const ProScreen()),
    GoRoute(path: '/submissions', builder: (c, s) => const SubmissionsScreen()),
    GoRoute(path: '/safety', builder: (c, s) => const SafetyCenterScreen()),
    GoRoute(path: '/help', builder: (c, s) => const HelpScreen()),
    GoRoute(path: '/tour', builder: (c, s) => const TourScreen()),
    GoRoute(path: '/problem/:id', builder: (c, s) => ReportProblemScreen(requestId: s.pathParameters['id']!)),
    GoRoute(path: '/dispute/:id', builder: (c, s) => DisputeScreen(id: s.pathParameters['id']!)),
    GoRoute(path: '/admin', builder: (c, s) => const AdminHomeScreen()),
    GoRoute(path: '/admin/queue/:kind', builder: (c, s) => AdminQueueScreen(kind: s.pathParameters['kind']!)),
    GoRoute(path: '/admin/users', builder: (c, s) => const AdminUsersScreen()),
    GoRoute(path: '/admin/listings', builder: (c, s) => AdminListingsScreen(status: s.uri.queryParameters['status'])),
    GoRoute(path: '/admin/settings', builder: (c, s) => const AdminSettingsScreen()),
    GoRoute(path: '/admin/dispute/:id', builder: (c, s) => AdminDisputeEvidenceScreen(disputeId: s.pathParameters['id']!)),
    GoRoute(path: '/admin/audit', builder: (c, s) => const AdminAuditScreen()),
    GoRoute(path: '/legal/:kind', builder: (c, s) => LegalScreen(kind: s.pathParameters['kind']!)),
  ],
);

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('VELOURE', style: ts(22, w: FontWeight.w600, ls: 8, color: V.maroon)),
            const SizedBox(height: 22),
            SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: V.maroon)),
          ]),
        ),
      );
}


/// App khulte hi ~1 second ka logo animation, phir login ya home (router khud decide karta hai).
class _Start extends StatefulWidget {
  const _Start();
  @override
  State<_Start> createState() => _StartState();
}

class _StartState extends State<_Start> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 650))..forward();
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) context.go('/home');
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fade = CurvedAnimation(parent: _c, curve: Curves.easeOut);
    return Scaffold(
      backgroundColor: V.dark ? V.bg : const Color(0xFFFDEAEE),
      body: Center(
        child: FadeTransition(
          opacity: fade,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.88, end: 1).animate(fade),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: Image.asset('assets/logo.png', width: 112, height: 112),
              ),
              const SizedBox(height: 22),
              Text('VELOURE', style: ts(20, w: FontWeight.w600, ls: 9, color: V.maroon)),
              const SizedBox(height: 8),
              Text('RENT. BUY. SELL.', style: ts(9, w: FontWeight.w500, ls: 3, color: V.muted)),
            ]),
          ),
        ),
      ),
    );
  }
}
