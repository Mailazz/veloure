import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/repos.dart';
import '../listing/listing_card.dart';

class MyListingsScreen extends ConsumerStatefulWidget {
  final int tab;
  const MyListingsScreen({super.key, this.tab = 0});
  @override
  ConsumerState<MyListingsScreen> createState() => _MyListingsScreenState();
}

class _MyListingsScreenState extends ConsumerState<MyListingsScreen> with SingleTickerProviderStateMixin {
  late final TabController _tc = TabController(length: 4, vsync: this, initialIndex: widget.tab.clamp(0, 3));
  final _repo = ListingRepo();
  List<Listing>? _all;
  String? _err;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final l = await _repo.mine();
      if (mounted) setState(() {
        _all = l;
        _err = null;
      });
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    }
  }

  Future<void> _run(Future<void> Function() f, {String? ok}) async {
    try {
      await f();
      ref.invalidate(countsP);
      await _load();
      if (ok != null && mounted) toast(context, ok);
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  Future<void> _markSold(Listing l) async {
    List<Profile> people = [];
    try {
      people = await _repo.chattedWith(l.id);
    } catch (_) {}
    if (!mounted) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.7),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 4),
              child: Text('WHO BOUGHT IT?', style: ts(13, w: FontWeight.w600, ls: 3, color: V.maroon)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
              child: Text('The buyer can then leave you a review.', style: ts(11.5, w: FontWeight.w300, color: V.muted)),
            ),
            Flexible(
              child: ListView(shrinkWrap: true, children: [
                for (final p in people)
                  ListTile(
                    leading: Avatar(url: p.avatarUrl, name: p.displayName, size: 40),
                    title: Text(p.displayName, style: ts(13.5)),
                    onTap: () => Navigator.pop(c, p.id),
                  ),
                ListTile(
                  leading: Icon(VI.tag, color: V.maroon),
                  title: Text('Sold elsewhere / someone else', style: ts(13.5)),
                  onTap: () => Navigator.pop(c, ''),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
    if (choice == null) return;
    await _run(() => _repo.markSold(l.id, choice.isEmpty ? null : choice), ok: 'Marked as sold.');
  }

  void _menu(Listing l) {
    showModalBottomSheet(
      context: context,
      builder: (c) {
        Widget item(IconData i, String t, VoidCallback f) => ListTile(
              leading: Icon(i, color: V.maroon),
              title: Text(t, style: ts(13.5)),
              onTap: () {
                Navigator.pop(c);
                f();
              },
            );
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(height: 8),
            item(VI.eye, 'View', () => context.push('/listing/${l.id}')),
            if (l.status != 'sold') item(VI.edit, l.status == 'draft' ? 'Continue editing' : 'Edit', () => context.push('/create?edit=${l.id}').then((_) => _load())),
            if (l.status == 'active') item(VI.clock, 'Pause listing', () => _run(() => _repo.setStatus(l.id, 'paused'), ok: 'Listing paused.')),
            if (l.status == 'paused') item(VI.check, 'Resume listing', () => _run(() => _repo.setStatus(l.id, 'active'), ok: 'Listing is live again.')),
            if ((l.status == 'active') && l.isForSale) item(VI.tag, 'Mark as sold', () => _markSold(l)),
            if (l.status == 'sold') item(VI.share, 'Relist as new', () => _run(() async => await _repo.duplicate(l.id, publish: true), ok: 'Listed again.')),
            if (l.status != 'draft' && l.status != 'sold') item(VI.list, 'Duplicate as draft', () => _run(() async => await _repo.duplicate(l.id), ok: 'Draft created.')),
            if (l.status == 'draft')
              item(VI.trash, 'Delete draft', () async {
                final ok = await confirmDialog(context, title: 'Delete draft?', message: 'This cannot be undone.', yes: 'DELETE');
                if (ok) _run(() => _repo.deleteDraft(l.id), ok: 'Draft deleted.');
              })
            else if (l.status != 'removed')
              item(VI.trash, 'Remove listing', () async {
                final ok = await confirmDialog(context, title: 'Remove listing?', message: 'It will disappear from Veloure. Open requests will be cancelled.', yes: 'REMOVE');
                if (ok) _run(() => _repo.setStatus(l.id, 'removed'), ok: 'Listing removed.');
              }),
            const SizedBox(height: 8),
          ]),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const ScreenTitle('My listings'),
          TabBar(
            controller: _tc,
            labelColor: V.maroon,
            unselectedLabelColor: V.muted,
            indicatorColor: V.maroon,
            indicatorSize: TabBarIndicatorSize.label,
            labelStyle: ts(10.5, w: FontWeight.w600, ls: 1.5),
            unselectedLabelStyle: ts(10.5, w: FontWeight.w500, ls: 1.5),
            tabs: const [Tab(text: 'ACTIVE'), Tab(text: 'PAUSED'), Tab(text: 'DRAFTS'), Tab(text: 'SOLD')],
          ),
          Expanded(
            child: _err != null
                ? ErrorState(_err!, onRetry: _load)
                : _all == null
                    ? Center(child: CircularProgressIndicator(color: V.maroon))
                    : TabBarView(controller: _tc, children: [
                        _list(['active', 'on_rent'], 'You have no active listings.', true),
                        _list(['paused'], 'No paused listings.', false),
                        _list(['draft'], 'No drafts. Your unfinished listings are saved here.', false),
                        _list(['sold'], 'Nothing sold yet.', false),
                      ]),
          ),
        ]),
      ),
    );
  }

  Widget _list(List<String> statuses, String empty, bool showCreate) {
    final items = _all!.where((l) => statuses.contains(l.status)).toList();
    return RefreshIndicator(
      color: V.maroon,
      onRefresh: _load,
      child: items.isEmpty
          ? ListView(children: [
              SizedBox(
                  height: 340,
                  child: EmptyState(empty, icon: VI.hanger, action: showCreate ? 'LIST A DRESS' : null, onAction: () => context.push('/create')))
            ])
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (c, i) {
                final l = items[i];
                return GestureDetector(
                  onTap: () => l.status == 'draft' ? context.push('/create?edit=${l.id}').then((_) => _load()) : context.push('/listing/${l.id}'),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(border: Border.all(color: V.divider), borderRadius: BorderRadius.circular(18)),
                    child: Row(children: [
                      ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: 70, height: 88, child: NetImage(l.coverUrl))),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(l.title.isEmpty ? 'Untitled draft' : l.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13, w: FontWeight.w500)),
                          const SizedBox(height: 4),
                          if (l.isForRent || l.isForSale) PriceLine(l, size: 11.5),
                          const SizedBox(height: 8),
                          Row(children: [
                            _chip(l.status == 'on_rent' ? 'ON RENT' : l.status.toUpperCase()),
                            const SizedBox(width: 8),
                            if (l.status == 'active' || l.status == 'on_rent') ...[
                              Icon(VI.eye, size: 14, color: V.muted),
                              const SizedBox(width: 4),
                              Text('${l.viewsCount}', style: ts(10.5, w: FontWeight.w300, color: V.muted)),
                            ],
                          ]),
                        ]),
                      ),
                      IconButton(onPressed: () => _menu(l), icon: Icon(VI.more, color: V.maroon)),
                    ]),
                  ),
                );
              },
            ),
    );
  }

  Widget _chip(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: V.pinkCard, borderRadius: BorderRadius.circular(12)),
        child: Text(t, style: ts(8.5, w: FontWeight.w600, ls: 1, color: V.maroon)),
      );
}
