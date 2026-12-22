import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/safety.dart';
import '../../data/models.dart';
import '../../data/repos.dart';
import '../../core/widgets/status.dart';
import '../listing/listing_card.dart';

class PublicProfileScreen extends StatefulWidget {
  final String id;
  const PublicProfileScreen({super.key, required this.id});
  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> {
  Profile? _p;
  List<Listing> _listings = [];
  List<Review> _reviews = [];
  bool _loading = true;
  String? _err;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _err = null;
    });
    try {
      final r = await Future.wait([
        ProfileRepo().get(widget.id),
        ListingRepo().ofUser(widget.id),
        ReviewRepo().forUser(widget.id),
      ]);
      if (!mounted) return;
      setState(() {
        _p = r[0] as Profile?;
        _listings = r[1] as List<Listing>;
        _reviews = r[2] as List<Review>;
        _loading = false;
        if (_p == null) _err = 'This profile is not available.';
      });
    } catch (e) {
      if (mounted) setState(() {
        _err = friendlyError(e);
        _loading = false;
      });
    }
  }

  Future<void> _message() async {
    setState(() => _busy = true);
    try {
      final cid = await ChatRepo().start(otherId: widget.id);
      if (mounted) context.push('/chat/$cid');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _menu() {
    showModalBottomSheet(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 8),
          ListTile(
              leading: Icon(VI.flag, color: V.maroon),
              title: Text('Report user', style: ts(13.5)),
              onTap: () {
                Navigator.pop(c);
                showReportSheet(context, 'user', widget.id);
              }),
          ListTile(
              leading: Icon(VI.block, color: V.maroon),
              title: Text('Block', style: ts(13.5)),
              onTap: () async {
                Navigator.pop(c);
                final done = await confirmAndBlock(context, widget.id, _p?.displayName ?? 'this user');
                if (done && mounted) context.pop();
              }),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mine = widget.id == myId;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          ScreenTitle('', actions: [if (!mine && _p != null) IconButton(onPressed: _menu, icon: Icon(VI.more, color: V.maroon))]),
          Expanded(
            child: _loading
                ? Center(child: CircularProgressIndicator(color: V.maroon))
                : _err != null
                    ? ErrorState(_err!, onRetry: _load)
                    : RefreshIndicator(
                        color: V.maroon,
                        onRefresh: _load,
                        child: CustomScrollView(slivers: [
                          SliverToBoxAdapter(
                            child: Column(children: [
                              Avatar(url: _p!.avatarUrl, name: _p!.displayName, size: 92),
                              const SizedBox(height: 12),
                              Text(_p!.displayName, style: ts(18, w: FontWeight.w500)),
                              Text('@${_p!.username}', style: ts(12, w: FontWeight.w300, color: V.muted)),
              Padding(padding: const EdgeInsets.only(top: 8), child: TrustBadges(_p!)),
                              if ((_p!.city ?? '').isNotEmpty) Text(_p!.city!, style: ts(12, w: FontWeight.w300, color: V.muted)),
                              const SizedBox(height: 8),
                              if (_p!.ratingCount > 0)
                                GestureDetector(
                                  onTap: () => context.push('/reviews/${_p!.id}'),
                                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                                    StarRow(_p!.ratingAvg),
                                    const SizedBox(width: 6),
                                    Text('${_p!.ratingAvg.toStringAsFixed(1)} (${_p!.ratingCount})', style: ts(11.5, color: V.muted)),
                                  ]),
                                )
                              else
                                Text('No reviews yet', style: ts(11.5, w: FontWeight.w300, color: V.muted)),
                              if (_p!.createdAt != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text('Member since ${monthYear(_p!.createdAt!.toLocal())}', style: ts(11, w: FontWeight.w300, color: V.muted)),
                                ),
                              if ((_p!.bio ?? '').isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(36, 12, 36, 0),
                                  child: Text(_p!.bio!, textAlign: TextAlign.center, style: ts(12, w: FontWeight.w300, h: 1.55)),
                                ),
                              const SizedBox(height: 16),
                              if (!mine) SizedBox(width: 200, child: PillButton('MESSAGE', height: 46, loading: _busy, onPressed: _message)),
                            ]),
                          ),
                          // CustomScrollView ke andar sirf sliver aa sakta hai, is liye Heading ko SliverToBoxAdapter me lapeta
                          SliverToBoxAdapter(child: Heading('Listings', trailing: '${_listings.length}')),
                          if (_listings.isEmpty)
                            const SliverToBoxAdapter(child: SizedBox(height: 160, child: EmptyState('No active listings.')))
                          else
                            SliverListingGrid(_listings),
                          if (_reviews.isNotEmpty) ...[
                            const SliverToBoxAdapter(child: Heading('Reviews')),
                            SliverList(
                              delegate: SliverChildBuilderDelegate((c, i) => ReviewTile(_reviews[i]), childCount: _reviews.length.clamp(0, 3)),
                            ),
                            if (_reviews.length > 3)
                              SliverToBoxAdapter(child: Center(child: TextLink('SEE ALL REVIEWS', onTap: () => context.push('/reviews/${_p!.id}')))),
                          ],
                          const SliverToBoxAdapter(child: SizedBox(height: 50)),
                        ]),
                      ),
          ),
        ]),
      ),
    );
  }
}

class ReviewTile extends StatelessWidget {
  final Review r;
  const ReviewTile(this.r, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: V.pinkCard, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Avatar(url: r.reviewer?.avatarUrl, name: r.reviewer?.displayName ?? '?', size: 32),
            const SizedBox(width: 10),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.reviewer?.displayName ?? 'User', style: ts(12.5, w: FontWeight.w500)),
              if (r.role != null)
                Text(r.role == 'owner' ? 'Reviewed as the owner' : 'Reviewed as the renter', style: ts(9.5, w: FontWeight.w300, color: V.muted)),
            ])),
            Text(dMonYear(r.createdAt.toLocal()), style: ts(10, w: FontWeight.w300, color: V.muted)),
          ]),
          const SizedBox(height: 8),
          StarRow(r.rating.toDouble(), size: 13),
          if ((r.comment ?? '').isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text(r.comment!, style: ts(12, w: FontWeight.w300, h: 1.5))),
        ]),
      );
}
