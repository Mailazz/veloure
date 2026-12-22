import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../../data/repos.dart';

class MyRequestsScreen extends StatefulWidget {
  final int tab;
  const MyRequestsScreen({super.key, this.tab = 0});
  @override
  State<MyRequestsScreen> createState() => _MyRequestsScreenState();
}

class _MyRequestsScreenState extends State<MyRequestsScreen> with SingleTickerProviderStateMixin {
  late final TabController _tc = TabController(length: 2, vsync: this, initialIndex: widget.tab.clamp(0, 1));
  List<RentRequest>? _received;
  List<RentRequest>? _sent;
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
      final r = await Future.wait([RentRepo().mine(asRenter: false), RentRepo().mine(asRenter: true)]);
      if (mounted) setState(() {
        _received = r[0];
        _sent = r[1];
        _err = null;
      });
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    }
  }

  Future<void> _open(RentRequest r, bool received) async {
    try {
      final other = received ? r.renterId : r.ownerId;
      final cid = await ChatRepo().find(r.listingId, other);
      if (!mounted) return;
      if (cid != null) {
        context.push('/chat/$cid');
      } else {
        context.push('/listing/${r.listingId}');
      }
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const ScreenTitle('Rental requests'),
          TabBar(
            controller: _tc,
            labelColor: V.maroon,
            unselectedLabelColor: V.muted,
            indicatorColor: V.maroon,
            indicatorSize: TabBarIndicatorSize.label,
            labelStyle: ts(11, w: FontWeight.w600, ls: 2),
            unselectedLabelStyle: ts(11, w: FontWeight.w500, ls: 2),
            tabs: const [Tab(text: 'RECEIVED'), Tab(text: 'SENT')],
          ),
          Expanded(
            child: _err != null
                ? ErrorState(_err!, onRetry: _load)
                : _received == null
                    ? Center(child: CircularProgressIndicator(color: V.maroon))
                    : TabBarView(controller: _tc, children: [
                        _list(_received!, true),
                        _list(_sent!, false),
                      ]),
          ),
        ]),
      ),
    );
  }

  Widget _list(List<RentRequest> items, bool received) => RefreshIndicator(
        color: V.maroon,
        onRefresh: _load,
        child: items.isEmpty
            ? ListView(children: [
                SizedBox(
                    height: 340,
                    child: EmptyState(received ? 'No one has requested your items yet.' : 'You have not requested anything yet.', icon: VI.calendar))
              ])
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (c, i) {
                  final r = items[i];
                  final person = received ? r.renter : r.owner;
                  final active = r.status == 'pending' || r.status == 'accepted' || r.status == 'on_rent';
                  return GestureDetector(
                    onTap: () => _open(r, received),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: r.status == 'pending' && received ? V.pinkCard : V.bg,
                        border: Border.all(color: r.status == 'pending' && received ? V.chipBorder : V.divider),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(children: [
                        ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: 56, height: 70, child: NetImage(r.listing?.coverUrl))),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(r.listing?.title ?? 'Listing', maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(13, w: FontWeight.w500)),
                            const SizedBox(height: 3),
                            Text('${received ? 'From' : 'To'} ${person?.displayName ?? ''}', style: ts(11, w: FontWeight.w300, color: V.muted)),
                            const SizedBox(height: 3),
                            Text('${dMon(r.start)} - ${dMon(r.end)}  ·  ${r.days}d', style: ts(11.5, w: FontWeight.w400)),
                          ]),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(color: active ? V.brand : V.fill, borderRadius: BorderRadius.circular(12)),
                          child: Text(r.status.replaceAll('_', ' ').toUpperCase(), style: ts(8, w: FontWeight.w600, ls: 1, color: active ? Colors.white : V.muted)),
                        ),
                      ]),
                    ),
                  );
                },
              ),
      );
}
