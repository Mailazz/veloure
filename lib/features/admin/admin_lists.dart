import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/status.dart';
import '../../data/v4.dart';
import 'admin_common.dart';

// ---------------------------------------------------------------- users
class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});
  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final _q = TextEditingController();
  List<Map<String, dynamic>>? _users;
  String? _err;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _err = null);
    try {
      final r = await AdminRepo().users(_q.text.trim().isEmpty ? null : _q.text.trim(), 0);
      if (mounted) setState(() => _users = r);
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    }
  }

  Future<void> _act(Future<void> Function() f, String ok) async {
    try {
      await f();
      if (mounted) toast(context, ok);
      _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  void _sheet(Map<String, dynamic> u) {
    final id = u['id'].toString();
    final banned = u['is_banned'] == true;
    final restricted = u['listing_restricted'] == true;
    final verified = u['is_verified'] == true;
    showModalBottomSheet(
      context: context,
      backgroundColor: V.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 12),
          Text((u['full_name'] ?? u['username']).toString(), style: ts(15, w: FontWeight.w600)),
          Text('Trust ${u['trust_score']}  ·  ${u['completed_rentals']} rentals  ·  ${u['upheld_reports']} upheld reports', style: ts(11, w: FontWeight.w300, color: V.muted)),
          const SizedBox(height: 8),
          AdminRow('View profile', onTap: () {
            Navigator.pop(c);
            context.push('/user/$id');
          }),
          if (u['role'] != 'admin') ...[
            AdminRow(banned ? 'Unban user' : 'Ban user', onTap: () async {
              Navigator.pop(c);
              if (banned) {
                _act(() => AdminRepo().setBan(id, false), 'Unbanned');
              } else {
                final r = await askText(context, 'Reason for ban', 'This is saved in the audit log');
                if (r != null) _act(() => AdminRepo().setBan(id, true, reason: r), 'Banned');
              }
            }),
            AdminRow(restricted ? 'Allow new listings' : 'Restrict new listings', onTap: () {
              Navigator.pop(c);
              _act(() => AdminRepo().setRestricted(id, !restricted), restricted ? 'Restriction removed' : 'Restricted');
            }),
            if (verified)
              AdminRow('Remove Verified badge', onTap: () async {
                Navigator.pop(c);
                final r = await askText(context, 'Reason', 'Why remove the badge?');
                if (r != null) _act(() => AdminRepo().revokeVerification(id, r), 'Badge removed');
              }),
          ],
          const SizedBox(height: 10),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final u = _users;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const ScreenTitle('Users'),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: VField(controller: _q, hint: 'Search name or username', prefix: Icon(VI.search, size: 20, color: V.muted), action: TextInputAction.search, onSubmitted: (_) => _load()),
          ),
          Expanded(
            child: _err != null
                ? ErrorState(_err!, onRetry: _load)
                : u == null
                    ? Center(child: CircularProgressIndicator(color: V.maroon))
                    : u.isEmpty
                        ? const EmptyState('No users found.', icon: VI.user)
                        : ListView.builder(
                            itemCount: u.length,
                            itemBuilder: (c, i) {
                              final x = u[i];
                              final flags = [
                                if (x['role'] == 'admin') 'Admin',
                                if (x['is_verified'] == true) 'Verified',
                                if (x['is_banned'] == true) 'Banned',
                                if (x['listing_restricted'] == true) 'Restricted',
                              ];
                              return AdminRow(
                                (x['full_name'] ?? x['username']).toString(),
                                sub: '@${x['username']}${flags.isEmpty ? '' : '  ·  ${flags.join(', ')}'}',
                                trailing: Icon(VI.forward, size: 16, color: V.muted),
                                onTap: () => _sheet(x),
                              );
                            },
                          ),
          ),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------- listings
class AdminListingsScreen extends StatefulWidget {
  final String? status;
  const AdminListingsScreen({super.key, this.status});
  @override
  State<AdminListingsScreen> createState() => _AdminListingsScreenState();
}

class _AdminListingsScreenState extends State<AdminListingsScreen> {
  final _q = TextEditingController();
  late String? _status = widget.status;
  List<Map<String, dynamic>>? _items;
  String? _err;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _err = null);
    try {
      final r = await AdminRepo().listings(_q.text, _status, 0);
      if (mounted) setState(() => _items = r);
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    }
  }

  Future<void> _set(String id, String st) async {
    String? note;
    if (st == 'removed') {
      note = await askText(context, 'Reason for removing', 'Saved in the audit log');
      if (note == null) return;
    }
    try {
      await AdminRepo().setListingStatus(id, st, note: note);
      if (mounted) toast(context, 'Done');
      _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  void _sheet(Map<String, dynamic> l) {
    final id = l['id'].toString();
    showModalBottomSheet(
      context: context,
      backgroundColor: V.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 12),
          Text(l['title'].toString(), style: ts(15, w: FontWeight.w600)),
          const SizedBox(height: 8),
          AdminRow('Open listing', onTap: () {
            Navigator.pop(c);
            context.push('/listing/$id');
          }),
          for (final s in const [('active', 'Make active'), ('paused', 'Pause'), ('hidden_review', 'Hide for review'), ('removed', 'Remove')])
            if (s.$1 != l['status'])
              AdminRow(s.$2, onTap: () {
                Navigator.pop(c);
                _set(id, s.$1);
              }),
          const SizedBox(height: 10),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const ScreenTitle('Listings'),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: VField(controller: _q, hint: 'Search title', prefix: Icon(VI.search, size: 20, color: V.muted), action: TextInputAction.search, onSubmitted: (_) => _load()),
          ),
          SizedBox(
            height: 40,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 20), children: [
              for (final s in const [(null, 'All'), ('active', 'Active'), ('hidden_review', 'Hidden'), ('paused', 'Paused'), ('removed', 'Removed')])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: VChip(s.$2, selected: _status == s.$1, onTap: () {
                    setState(() => _status = s.$1);
                    _load();
                  }),
                ),
            ]),
          ),
          Expanded(
            child: _err != null
                ? ErrorState(_err!, onRetry: _load)
                : items == null
                    ? Center(child: CircularProgressIndicator(color: V.maroon))
                    : items.isEmpty
                        ? const EmptyState('No listings found.', icon: VI.list)
                        : ListView.builder(
                            itemCount: items.length,
                            itemBuilder: (c, i) {
                              final x = items[i];
                              final o = x['o'] as Map?;
                              final st = x['status'].toString();
                              return AdminRow(
                                x['title'].toString(),
                                sub: 'by ${(o?['full_name'] ?? o?['username'] ?? '').toString()}  ·  $st',
                                trailing: StatusChip(st == 'hidden_review' ? 'Hidden' : cap(st), st == 'active' ? 'approved' : (st == 'removed' ? 'rejected' : 'pending')),
                                onTap: () => _sheet(x),
                              );
                            },
                          ),
          ),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------- audit log
class AdminAuditScreen extends StatefulWidget {
  const AdminAuditScreen({super.key});
  @override
  State<AdminAuditScreen> createState() => _AdminAuditScreenState();
}

class _AdminAuditScreenState extends State<AdminAuditScreen> {
  List<Map<String, dynamic>>? _rows;
  String? _err;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _err = null);
    try {
      final r = await AdminRepo().audit(0);
      if (mounted) setState(() => _rows = r);
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _rows;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const ScreenTitle('Audit log'),
          Expanded(
            child: _err != null
                ? ErrorState(_err!, onRetry: _load)
                : r == null
                    ? Center(child: CircularProgressIndicator(color: V.maroon))
                    : r.isEmpty
                        ? const EmptyState('No admin actions yet.', icon: VI.clock)
                        : ListView.builder(
                            itemCount: r.length,
                            itemBuilder: (c, i) {
                              final x = r[i];
                              final a = x['a'] as Map?;
                              return AdminRow(
                                x['action'].toString().replaceAll('_', ' '),
                                sub: '${(a?['full_name'] ?? a?['username'] ?? 'admin')}  ·  ${x['target_type'] ?? ''}  ·  ${relTime(DateTime.parse(x['created_at'].toString()))}${(x['note'] ?? '').toString().isEmpty ? '' : '\n${x['note']}'}',
                              );
                            },
                          ),
          ),
        ]),
      ),
    );
  }
}
