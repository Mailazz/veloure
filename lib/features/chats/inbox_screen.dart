import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/safety.dart';
import '../../core/widgets/status.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/repos.dart';

/// Inbox: Search (chats + naye log), tabs: ALL / UNREAD / ARCHIVED, archive, mute, delete, block.
class InboxScreen extends ConsumerStatefulWidget {
  const InboxScreen({super.key});
  @override
  ConsumerState<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends ConsumerState<InboxScreen> with SingleTickerProviderStateMixin {
  late final TabController _tc = TabController(length: 3, vsync: this);
  final _q = TextEditingController();
  Timer? _deb;
  List<Map<String, dynamic>> _people = [];
  bool _searching = false;

  @override
  void dispose() {
    _deb?.cancel();
    _q.dispose();
    _tc.dispose();
    super.dispose();
  }

  // ---------- search ----------
  void _onQ(String v) {
    setState(() {});
    _deb?.cancel();
    final q = v.trim();
    if (q.replaceAll('@', '').length < 2) {
      setState(() {
        _people = [];
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    _deb = Timer(const Duration(milliseconds: 350), () async {
      try {
        final r = await ChatRepo().searchUsers(q);
        if (!mounted || _q.text.trim() != q) return;
        setState(() {
          _people = r;
          _searching = false;
        });
      } catch (_) {
        if (mounted) setState(() => _searching = false);
      }
    });
  }

  void _clearSearch() {
    _deb?.cancel();
    _q.clear();
    FocusScope.of(context).unfocus();
    setState(() {
      _people = [];
      _searching = false;
    });
  }

  Future<void> _openPerson(Map<String, dynamic> p) async {
    try {
      final cid = await ChatRepo().start(otherId: p['id'].toString());
      if (!mounted) return;
      _clearSearch();
      ref.invalidate(convsP);
      context.push('/chat/$cid');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  // ---------- actions ----------
  Future<void> _act(Conversation c, String action, {String? done}) async {
    try {
      await ChatRepo().pref(c.id, action);
      ref.invalidate(convsP);
      if (done != null && mounted) toast(context, done);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  Future<void> _delete(Conversation c) async {
    final ok = await confirmDialog(context,
        title: 'Delete conversation?',
        message: 'It will be removed from your inbox. It comes back if the other person writes again.',
        yes: 'DELETE');
    if (ok) _act(c, 'hide');
  }

  Future<void> _block(Conversation c) async {
    final done = await confirmAndBlock(context, c.otherId, c.otherName);
    if (done) ref.invalidate(convsP);
  }

  void _menu(Conversation c) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        Widget item(IconData icon, String label, VoidCallback onTap) => ListTile(
              leading: Icon(icon, color: V.maroon),
              title: Text(label, style: ts(13.5)),
              onTap: () {
                Navigator.pop(ctx);
                onTap();
              },
            );
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(height: 8),
            item(c.archived ? Icons.unarchive_outlined : Icons.archive_outlined,
                c.archived ? 'Unarchive' : 'Archive',
                () => _act(c, c.archived ? 'unarchive' : 'archive',
                    done: c.archived ? 'Moved back to your chats.' : 'Chat archived. Find it in the Archived tab.')),
            item(VI.chat, 'Mark as unread', () => _act(c, 'mark_unread')),
            item(c.muted ? VI.bell : VI.bellOff, c.muted ? 'Unmute' : 'Mute notifications',
                () => _act(c, c.muted ? 'unmute' : 'mute')),
            if (!c.isSystem) item(VI.block, 'Block ${c.otherName}', () => _block(c)),
            item(VI.trash, 'Delete conversation', () => _delete(c)),
            const SizedBox(height: 8),
          ]),
        );
      },
    );
  }

  // ---------- build ----------
  @override
  Widget build(BuildContext context) {
    final async = ref.watch(convsP);
    return SafeArea(
      bottom: false,
      child: Column(children: [
        ScreenTitle('Chats', back: false, actions: [
          PopupMenuButton<String>(
            icon: const Icon(VI.more, color: V.maroon),
            onSelected: (v) {
              if (v == 'blocked') context.push('/blocked');
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'blocked', child: Text('Blocked users', style: ts(13))),
            ],
          ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
          child: TextField(
            controller: _q,
            onChanged: _onQ,
            textInputAction: TextInputAction.search,
            style: ts(13),
            decoration: InputDecoration(
              hintText: 'Search chats or find people by @username',
              hintStyle: ts(12.5, w: FontWeight.w300, color: V.muted),
              filled: true,
              fillColor: V.fill,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 13),
              prefixIcon: const Icon(VI.search, size: 20, color: V.muted),
              suffixIcon: _q.text.isEmpty
                  ? null
                  : IconButton(icon: const Icon(VI.close, size: 18, color: V.muted), onPressed: _clearSearch),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
            ),
          ),
        ),
        TabBar(
          controller: _tc,
          labelColor: V.maroon,
          unselectedLabelColor: V.muted,
          indicatorColor: V.maroon,
          indicatorSize: TabBarIndicatorSize.label,
          labelStyle: ts(11, w: FontWeight.w600, ls: 2),
          unselectedLabelStyle: ts(11, w: FontWeight.w500, ls: 2),
          tabs: const [Tab(text: 'ALL'), Tab(text: 'UNREAD'), Tab(text: 'ARCHIVED')],
        ),
        Expanded(
          child: async.when(
            loading: () => ListView(children: List.generate(6, (_) => const _RowSkeleton())),
            error: (e, _) => ErrorState(friendlyError(e), onRetry: () => ref.invalidate(convsP)),
            data: (real) => TabBarView(controller: _tc, children: [
              _list(real, 'all'),
              _list(real, 'unread'),
              _list(real, 'archived'),
            ]),
          ),
        ),
      ]),
    );
  }

  bool _match(Conversation c, String q) {
    if (q.isEmpty) return true;
    final n = q.replaceAll('@', '');
    return c.otherName.toLowerCase().contains(n) ||
        c.otherUsername.toLowerCase().contains(n) ||
        (c.listingTitle ?? '').toLowerCase().contains(n) ||
        (c.lastPreview ?? '').toLowerCase().contains(n);
  }

  Widget _list(List<Conversation> all, String tab) {
    final q = _q.text.trim().toLowerCase();
    final items = all.where((c) {
      if (!_match(c, q)) return false;
      if (tab == 'archived') return c.archived;
      if (c.archived) return false;
      if (tab == 'unread') return c.unread > 0 || c.markedUnread;
      return true;
    }).toList();

    final showPeople = tab == 'all' && q.replaceAll('@', '').length >= 2;
    final people = showPeople ? _people : const <Map<String, dynamic>>[];

    String emptyText() {
      if (q.isNotEmpty) return 'No chats match "${_q.text.trim()}".';
      if (tab == 'unread') return 'You are all caught up.';
      if (tab == 'archived') return 'No archived chats.\nSwipe a chat to the right to archive it.';
      return 'No conversations yet.\nMessage a seller from any listing, or search for a person above.';
    }

    final children = <Widget>[
      if (showPeople) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
          child: Row(children: [
            Text('PEOPLE', style: ts(10, w: FontWeight.w600, ls: 2, color: V.maroon)),
            if (_searching)
              const Padding(
                padding: EdgeInsets.only(left: 10),
                child: SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.5, color: V.maroon)),
              ),
          ]),
        ),
        if (!_searching && people.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
            child: Text('No one found with that username or name.', style: ts(11.5, w: FontWeight.w300, color: V.muted)),
          ),
        for (final p in people) _personRow(p),
        if (items.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Text('YOUR CHATS', style: ts(10, w: FontWeight.w600, ls: 2, color: V.maroon)),
          ),
      ],
      for (final c in items) _row(c),
    ];

    return RefreshIndicator(
      color: V.maroon,
      onRefresh: () async => ref.invalidate(convsP),
      child: (items.isEmpty && people.isEmpty && !_searching && !showPeople)
          ? ListView(children: [SizedBox(height: 360, child: EmptyState(emptyText(), icon: VI.chat))])
          : ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.only(bottom: 120),
              children: children,
            ),
    );
  }

  Widget _personRow(Map<String, dynamic> p) {
    final name = ((p['full_name'] ?? '').toString().trim().isNotEmpty ? p['full_name'] : p['username']).toString();
    final verified = p['is_verified'] == true;
    return InkWell(
      onTap: () => _openPerson(p),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Row(children: [
          Avatar(url: p['avatar_url']?.toString(), name: name, size: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                    child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13.5, w: FontWeight.w500))),
                if (verified)
                  const Padding(padding: EdgeInsets.only(left: 5), child: Icon(Icons.verified, size: 14, color: V.maroon)),
              ]),
              Text('@${p['username']}', style: ts(11, w: FontWeight.w300, color: V.muted)),
            ]),
          ),
          Text('MESSAGE', style: ts(10, w: FontWeight.w600, ls: 1.5, color: V.maroon)),
        ]),
      ),
    );
  }

  Widget _row(Conversation c) {
    final unread = c.unread > 0 || c.markedUnread;
    final tile = InkWell(
      onTap: () => context.push('/chat/${c.id}'),
      onLongPress: () => _menu(c),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(children: [
          c.isSystem
              ? ClipOval(child: Image.asset('assets/logo.png', width: 54, height: 54, fit: BoxFit.cover))
              : Avatar(url: c.otherAvatar, name: c.otherName, size: 54),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                    child: Text(c.otherName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ts(13.5, w: unread ? FontWeight.w600 : FontWeight.w500))),
                if (c.isSystem) const Padding(padding: EdgeInsets.only(left: 5), child: VerifiedMark(size: 14)),
                if (!c.isSystem && c.otherUsername.isNotEmpty)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: Text('@${c.otherUsername}',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(10.5, w: FontWeight.w300, color: V.muted)),
                    ),
                  )
                else
                  const Spacer(),
                if (c.muted) const Icon(VI.bellOff, size: 14, color: V.muted),
              ]),
              if ((c.listingTitle ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Text(c.listingTitle!,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(10.5, w: FontWeight.w400, color: V.maroon)),
                ),
              const SizedBox(height: 2),
              Row(children: [
                Expanded(
                  child: Text(_preview(c),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ts(12, w: unread ? FontWeight.w500 : FontWeight.w300, color: unread ? V.ink : V.muted)),
                ),
                if (c.hasPendingRequest)
                  Container(
                    margin: const EdgeInsets.only(left: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: V.pinkCard, borderRadius: BorderRadius.circular(12)),
                    child: Text('REQUEST', style: ts(8, w: FontWeight.w600, ls: 1, color: V.maroon)),
                  ),
              ]),
            ]),
          ),
          const SizedBox(width: 10),
          Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(chatTime(c.lastMessageAt),
                style: ts(9.5, w: unread ? FontWeight.w600 : FontWeight.w300, color: unread ? V.maroon : V.muted)),
            if (c.unread > 0)
              Padding(padding: const EdgeInsets.only(top: 6), child: CountBadge(c.unread))
            else if (c.markedUnread)
              Container(
                  margin: const EdgeInsets.only(top: 8),
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(color: V.maroon, shape: BoxShape.circle)),
          ]),
        ]),
      ),
    );
    return Dismissible(
      key: ValueKey('${c.id}_${c.archived}'),
      background: Container(
          color: V.pinkCard,
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.only(left: 24),
          child: Icon(c.archived ? Icons.unarchive_outlined : Icons.archive_outlined, color: V.maroon)),
      secondaryBackground: Container(
          color: V.maroon,
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 24),
          child: const Icon(VI.trash, color: Colors.white)),
      confirmDismiss: (dir) async {
        if (dir == DismissDirection.startToEnd) {
          _act(c, c.archived ? 'unarchive' : 'archive',
              done: c.archived ? 'Moved back to your chats.' : 'Chat archived. Find it in the Archived tab.');
        } else {
          await _delete(c);
        }
        return false;
      },
      child: tile,
    );
  }

  String _preview(Conversation c) {
    switch (c.lastKind) {
      case 'image':
        return 'Photo';
      case 'video':
        return 'Video';
      case 'rent_request':
        return 'Rent request';
    }
    final p = c.lastPreview ?? '';
    // Veloure ki pehli chat: list mein "Welcome to Veloure!" dikhao (andar dono messages hain, pehle welcome, phir tips)
    if (c.isSystem && p.startsWith('3 safety tips')) return 'Welcome to Veloure!';
    return p;
  }
}

class _RowSkeleton extends StatelessWidget {
  const _RowSkeleton();
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(children: const [
          Skeleton(width: 54, height: 54, radius: 27),
          SizedBox(width: 14),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Skeleton(width: 120, height: 11, radius: 5),
            SizedBox(height: 8),
            Skeleton(width: 200, height: 10, radius: 5),
          ])),
        ]),
      );
}