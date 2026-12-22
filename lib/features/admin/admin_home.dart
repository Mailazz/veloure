import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../data/providers.dart';
import '../../data/v4.dart';

class AdminHomeScreen extends ConsumerStatefulWidget {
  const AdminHomeScreen({super.key});
  @override
  ConsumerState<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends ConsumerState<AdminHomeScreen> {
  bool _purging = false;

  @override
  void initState() {
    super.initState();
    // 30 din purane CNIC/selfie chupke se saaf (admin app khulte hi)
    Future.microtask(() => AdminRepo().purgeDue().then((n) {
          if (n > 0 && mounted) ref.invalidate(adminDashP);
        }).catchError((_) {}));
  }

  Future<void> _purge() async {
    setState(() => _purging = true);
    try {
      final n = await AdminRepo().purgeDue();
      ref.invalidate(adminDashP);
      if (mounted) toast(context, n == 0 ? 'Nothing to delete.' : 'Deleted documents of $n request(s).');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _purging = false);
    }
  }

  Widget _tile(String n, String label, String route, {bool hot = false}) => GestureDetector(
        onTap: () => context.push(route),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: hot ? V.brand : V.pinkCard, borderRadius: BorderRadius.circular(18)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(n, style: ts(26, w: FontWeight.w300, color: hot ? Colors.white : V.maroon)),
            const SizedBox(height: 2),
            Text(label, style: ts(11, color: hot ? Colors.white : V.ink)),
          ]),
        ),
      );

  Widget _link(IconData i, String t, String route) => InkWell(
        onTap: () => context.push(route),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
          child: Row(children: [
            Icon(i, size: 22, color: V.maroon),
            const SizedBox(width: 16),
            Expanded(child: Text(t, style: ts(13.5))),
            Icon(VI.forward, size: 16, color: V.muted),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(myProfileP);
    final d = ref.watch(adminDashP);
    if (me.valueOrNull != null && !me.valueOrNull!.isAdmin) {
      return const Scaffold(body: SafeArea(child: EmptyState('This area is for Veloure admins.', icon: VI.lock)));
    }
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const ScreenTitle('Admin'),
          Expanded(
            child: RefreshIndicator(
              color: V.maroon,
              onRefresh: () async => ref.refresh(adminDashP.future),
              child: d.when(
                loading: () => Center(child: CircularProgressIndicator(color: V.maroon)),
                error: (e, _) => ListView(children: [SizedBox(height: 300, child: ErrorState(friendlyError(e), onRetry: () => ref.invalidate(adminDashP)))]),
                data: (m) {
                  int n(String k) => (m[k] as num?)?.toInt() ?? 0;
                  return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 40), children: [
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 1.7,
                      children: [
                        _tile('${n('verifications')}', 'Verifications', '/admin/queue/verifications', hot: n('verifications') > 0),
                        _tile('${n('payments')}', 'Payments', '/admin/queue/payments', hot: n('payments') > 0),
                        _tile('${n('disputes')}', 'Disputes', '/admin/queue/disputes', hot: n('disputes') > 0),
                        _tile('${n('reports')}', 'Reports', '/admin/queue/reports', hot: n('reports') > 0),
                        _tile('${n('auto_flags')}', 'Auto flags', '/admin/queue/reports'),
                        _tile('${n('hidden_listings')}', 'Hidden listings', '/admin/listings?status=hidden_review'),
                        _tile('${n('active_boosts')}', 'Active boosts', '/admin/listings'),
                        _tile('${n('users')}', 'Users', '/admin/users'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
                      child: Text('${n('approved_today')} payment(s) approved today', style: ts(11, w: FontWeight.w300, color: V.muted)),
                    ),
                    _link(VI.user, 'Users', '/admin/users'),
                    _link(VI.list, 'Listings', '/admin/listings'),
                    _link(VI.gear, 'Settings & prices', '/admin/settings'),
                    _link(VI.clock, 'Audit log', '/admin/audit'),
                    if (n('purge_due') > 0) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(color: V.pinkCard, borderRadius: BorderRadius.circular(18)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${n('purge_due')} verification(s) are past 30 days. Delete their CNIC and selfie photos now.',
                              style: ts(12, w: FontWeight.w300, h: 1.5)),
                          const SizedBox(height: 12),
                          PillButton('DELETE OLD DOCUMENTS', height: 46, loading: _purging, onPressed: _purge),
                        ]),
                      ),
                    ],
                  ]);
                },
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
