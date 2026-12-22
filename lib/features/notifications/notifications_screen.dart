import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../../data/repos.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});
  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  final _repo = NotifRepo();
  List<AppNotification>? _items;
  String? _err;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final l = await _repo.list();
      if (mounted) setState(() {
        _items = l;
        _err = null;
      });
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    }
  }

  IconData _icon(String t) {
    if (t.contains('message')) return VI.chat;
    if (t.contains('rent') || t.contains('request') || t.contains('reminder') || t == 'overdue') return VI.calendar;
    if (t.contains('fav') || t.contains('save') || t.contains('price')) return VI.heart;
    if (t.contains('verification') || t.contains('dispute') || t.contains('report') || t.contains('listing_review')) return VI.shield;
    if (t.contains('payment') || t.contains('boost') || t.contains('pro')) return VI.tag;
    if (t.contains('review') || t == 'bought' || t == 'rate_experience') return VI.star;
    if (t.contains('sold')) return VI.tag;
    return VI.bell;
  }

  Future<bool> _isAdmin() async {
    try {
      final p = await ProfileRepo().get(myId);
      return p?.isAdmin == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _open(AppNotification n) async {
    if (n.unread) {
      await _repo.markRead(n.id);
      setState(() => _items = _items!.map((x) => x.id == n.id ? AppNotification(id: x.id, type: x.type, title: x.title, body: x.body, data: x.data, readAt: DateTime.now(), createdAt: x.createdAt) : x).toList());
    }
    if (!mounted) return;
    final d = n.data;
    const adminTypes = {'payment_pending', 'verification_pending', 'dispute_pending', 'dispute_reply_admin', 'report_threshold'};
    if (adminTypes.contains(n.type)) {
      context.push('/admin');
      return;
    }
    if (n.type == 'dispute_reply' && d['dispute_id'] != null && !(await _isAdmin())) {
      context.push('/dispute/${d['dispute_id']}');
      return;
    }
    if (n.type.startsWith('dispute') && d['dispute_id'] != null) {
      context.push('/dispute/${d['dispute_id']}');
      return;
    }
    if (const {'verification', 'payment', 'boost', 'pro', 'pro_reminder'}.contains(n.type)) {
      context.push('/submissions');
      return;
    }
    if (n.type == 'rate_experience' || n.type == 'rental_photos') {
      context.push('/requests');
      return;
    }
    if (d['conversation_id'] != null) {
      context.push('/chat/${d['conversation_id']}');
    } else if (d['listing_id'] != null) {
      context.push('/listing/${d['listing_id']}');
    } else if (d['user_id'] != null) {
      context.push('/user/${d['user_id']}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          ScreenTitle('Notifications', actions: [
            if (items != null && items.any((n) => n.unread))
              TextLink('READ ALL', onTap: () async {
                await _repo.markAllRead();
                _load();
              }),
          ]),
          Expanded(
            child: _err != null
                ? ErrorState(_err!, onRetry: _load)
                : items == null
                    ? Center(child: CircularProgressIndicator(color: V.maroon))
                    : items.isEmpty
                        ? const EmptyState('No notifications yet.', icon: VI.bell)
                        : RefreshIndicator(
                            color: V.maroon,
                            onRefresh: _load,
                            child: ListView.separated(
                              itemCount: items.length,
                              separatorBuilder: (_, __) => Divider(height: 1, color: V.divider, indent: 20, endIndent: 20),
                              itemBuilder: (c, i) {
                                final n = items[i];
                                return Dismissible(
                                  key: ValueKey(n.id),
                                  direction: DismissDirection.endToStart,
                                  background: Container(color: V.brand, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 24), child: const Icon(VI.trash, color: Colors.white)),
                                  onDismissed: (_) {
                                    _repo.delete(n.id);
                                    setState(() => _items = _items!.where((x) => x.id != n.id).toList());
                                  },
                                  child: InkWell(
                                    onTap: () => _open(n),
                                    child: Container(
                                      color: n.unread ? V.pinkCard : V.bg,
                                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        Container(
                                          width: 40,
                                          height: 40,
                                          decoration: BoxDecoration(color: n.unread ? V.bg : V.fill, shape: BoxShape.circle),
                                          child: Icon(_icon(n.type), size: 20, color: V.maroon),
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                            Text(n.title, style: ts(13, w: n.unread ? FontWeight.w600 : FontWeight.w500)),
                                            if ((n.body ?? '').isNotEmpty)
                                              Padding(
                                                padding: const EdgeInsets.only(top: 3),
                                                child: Text(n.body!, style: ts(12, w: FontWeight.w300, color: V.ink, h: 1.45)),
                                              ),
                                            const SizedBox(height: 4),
                                            Text(relTime(n.createdAt), style: ts(10.5, w: FontWeight.w300, color: V.muted)),
                                          ]),
                                        ),
                                        if (n.unread)
                                          Container(margin: const EdgeInsets.only(top: 6), width: 9, height: 9, decoration: BoxDecoration(color: V.maroon, shape: BoxShape.circle)),
                                      ]),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
          ),
        ]),
      ),
    );
  }
}
