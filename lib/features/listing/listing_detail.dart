import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/safety.dart';
import '../../data/models.dart';
import '../../data/repos.dart';
import '../../data/providers.dart';
import '../../data/v4.dart';
import '../../core/widgets/status.dart';
import 'availability_calendar.dart';
import 'listing_card.dart';
import 'size_guide.dart';
import '../../core/location.dart';
import 'video_player_page.dart';

class ListingDetailScreen extends ConsumerStatefulWidget {
  final String id;
  const ListingDetailScreen({super.key, required this.id});
  @override
  ConsumerState<ListingDetailScreen> createState() => _ListingDetailScreenState();
}

class _ListingDetailScreenState extends ConsumerState<ListingDetailScreen> {
  Listing? _l;
  String? _err;
  bool _loading = true;
  List<({DateTime start, DateTime end})> _booked = [];
  DateTime? _start;
  DateTime? _end;
  int _page = 0;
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
      final l = await ListingRepo().get(widget.id);
      if (l == null) {
        setState(() {
          _err = 'This listing is no longer available.';
          _loading = false;
        });
        return;
      }
      List<({DateTime start, DateTime end})> booked = [];
      if (l.isForRent) {
        try {
          booked = await ListingRepo().booked(l.id);
        } catch (_) {}
      }
      if (l.ownerId != myId) ListingRepo().view(l.id);
      if (!mounted) return;
      setState(() {
        _l = l;
        _booked = booked;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() {
        _err = friendlyError(e);
        _loading = false;
      });
    }
  }

  bool get _mine => _l?.ownerId == myId;

  Future<void> _message() async {
    final l = _l!;
    setState(() => _busy = true);
    try {
      final cid = await ChatRepo().start(listingId: l.id);
      if (mounted) context.push('/chat/$cid');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _requestRent() async {
    final l = _l!;
    if (_start == null || _end == null) {
      toast(context, 'Pick your start and end dates on the calendar.', error: true);
      return;
    }
    final days = _end!.difference(_start!).inDays + 1;
    if (days < l.rentMinDays) {
      toast(context, 'Minimum rental is ${l.rentMinDays} day(s).', error: true);
      return;
    }
    final total = days * (l.rentPrice ?? 0);
    final ok = await confirmDialog(context,
        title: 'Send rent request?',
        message:
            '${dMon(_start!)} - ${dMon(_end!)} ($days day${days == 1 ? '' : 's'})\n'
            'About ${money(total)} in total. You and the owner agree on payment directly in chat, Veloure does not take any payment.',
        yes: 'SEND');
    if (!ok) return;
    setState(() => _busy = true);
    try {
      await RentRepo().create(l.id, _start!, _end!);
      final cid = await ChatRepo().start(listingId: l.id);
      if (mounted) {
        toast(context, 'Request sent.');
        context.push('/chat/$cid');
      }
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Listing ka chhota text, WhatsApp ya copy ke liye
  String _shareText() {
    final l = _l!;
    final price = [
      if (l.isForRent && l.rentPrice != null) '${money(l.rentPrice)} / day',
      if (l.isForSale && l.salePrice != null) money(l.salePrice),
    ].join(' or ');
    final where = (l.city ?? '').isNotEmpty ? ' in ${l.city}' : '';
    return '${l.title}${price.isEmpty ? '' : ' - $price'}$where. See it on Veloure: https://mailazz.github.io/veloure/';
  }

  void _share() {
    if (_l == null) return;
    final text = _shareText();
    showModalBottomSheet(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(VI.share, color: V.maroon),
            title: Text('Share on WhatsApp', style: ts(13.5)),
            onTap: () async {
              Navigator.pop(c);
              final ok = await launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'),
                  mode: LaunchMode.externalApplication);
              if (!ok && mounted) toast(context, 'Could not open WhatsApp.', error: true);
            },
          ),
          ListTile(
            leading: const Icon(VI.list, color: V.maroon),
            title: Text('Copy text', style: ts(13.5)),
            onTap: () async {
              Navigator.pop(c);
              await Clipboard.setData(ClipboardData(text: text));
              if (mounted) toast(context, 'Copied. Paste it anywhere.');
            },
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  void _more() {
    final l = _l!;
    showModalBottomSheet(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(VI.flag, color: V.maroon),
            title: Text('Report listing', style: ts(13.5)),
            onTap: () {
              Navigator.pop(c);
              showReportSheet(context, 'listing', l.id);
            },
          ),
          ListTile(
            leading: const Icon(VI.block, color: V.maroon),
            title: Text('Block ${l.owner?.displayName ?? 'seller'}', style: ts(13.5)),
            onTap: () async {
              Navigator.pop(c);
              final done = await confirmAndBlock(context, l.ownerId, l.owner?.displayName ?? 'this user');
              if (done && mounted) context.pop();
            },
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator(color: V.maroon)));
    }
    if (_err != null || _l == null) {
      return Scaffold(
          body: SafeArea(child: Column(children: [
        const ScreenTitle(''),
        Expanded(child: ErrorState(_err ?? 'Something went wrong.', onRetry: _load)),
      ])));
    }
    final l = _l!;
    final media = <MediaItem>[...l.photos, if (l.video != null) l.video!];
    final top = MediaQuery.of(context).padding.top;
    final unavailable = !l.isAvailable;

    return Scaffold(
      body: Stack(children: [
        ListView(padding: EdgeInsets.zero, children: [
          SizedBox(
            height: 440,
            child: Stack(children: [
              Positioned.fill(
                child: media.isEmpty
                    ? Container(color: V.pinkCard, child: const Icon(VI.image, size: 48, color: V.chipBorder))
                    : PageView.builder(
                        itemCount: media.length,
                        onPageChanged: (i) => setState(() => _page = i),
                        itemBuilder: (c, i) {
                          final m = media[i];
                          if (m.isVideo) {
                            return GestureDetector(
                              onTap: () => Navigator.push(
                                  context, MaterialPageRoute(builder: (_) => VideoPlayerPage(url: m.url))),
                              child: Container(
                                color: Colors.black,
                                child: Center(
                                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                                    Container(
                                        width: 64,
                                        height: 64,
                                        decoration: const BoxDecoration(color: Colors.white24, shape: BoxShape.circle),
                                        child: const Icon(VI.play, color: Colors.white, size: 30)),
                                    const SizedBox(height: 12),
                                    Text('WATCH VIDEO', style: ts(11, w: FontWeight.w500, ls: 3, color: Colors.white)),
                                  ]),
                                ),
                              ),
                            );
                          }
                          return NetImage(m.url);
                        },
                      ),
              ),
              Positioned(left: 20, top: top + 62, child: ModeLabel(l.modeLabel)),
              if (media.length > 1)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 24,
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (int i = 0; i < media.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == _page ? 18 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                            color: i == _page ? V.maroon : Colors.white.withOpacity(0.85),
                            borderRadius: BorderRadius.circular(3)),
                      ),
                  ]),
                ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  height: 18,
                  decoration: const BoxDecoration(
                      color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
                ),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (l.status == 'sold' || l.status == 'paused' || l.status == 'draft')
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(color: V.pinkCard, borderRadius: BorderRadius.circular(14)),
                  child: Text(
                    l.status == 'sold'
                        ? 'This item has been sold.'
                        : l.status == 'paused'
                            ? 'This listing is paused by the owner.'
                            : 'Draft: only you can see this.',
                    style: ts(11.5, w: FontWeight.w500, color: V.maroon),
                  ),
                ),
              Text(l.title, style: ts(19, w: FontWeight.w500, h: 1.25)),
              const SizedBox(height: 8),
              PriceLine(l, size: 15),
              if (l.isForSale && l.originalPrice != null && l.originalPrice! > (l.salePrice ?? 0))
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('Originally ${money(l.originalPrice)}',
                      style: ts(11, w: FontWeight.w300, color: V.muted, deco: TextDecoration.lineThrough)),
                ),
              const SizedBox(height: 16),
              Wrap(spacing: 8, runSpacing: 8, children: [
                if (l.brandType == 'named' && (l.brand ?? '').isNotEmpty) _fact(cap(l.brand!)),
                if (l.brandType == 'local_no_name') _fact('Local / no brand'),
                if (l.brandType == 'custom_made') _fact('Custom made'),
                if ((l.size ?? '').isNotEmpty) _fact('Size ${l.size}'),
                if (l.condition != null) _fact(conditionLabel(l.condition)),
                if ((l.colour ?? '').isNotEmpty) _fact(l.colour!, dot: swatchColor(l.colour)),
                if ((l.city ?? '').isNotEmpty) _fact(l.city!),
                if (l.style != null) _fact(kStyles[l.style] ?? cap(l.style!)),
                for (final o in l.occasions) _fact(kOccasions[o] ?? cap(o)),
              ]),
              if ((l.measurements ?? '').trim().isNotEmpty) ...[
                const Heading('Measurements', padding: EdgeInsets.fromLTRB(0, 24, 0, 8)),
                Text(l.measurements!.trim(), style: ts(12.5, w: FontWeight.w300, h: 1.65)),
              ],
              if (l.category != 'bags' && l.category != 'women_accessories')
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextLink('SIZE GUIDE', onTap: () => showSizeGuide(context, l.category)),
                  ),
                ),
              if ((l.description ?? '').trim().isNotEmpty) ...[
                const Heading('About', padding: EdgeInsets.fromLTRB(0, 24, 0, 8)),
                Text(l.description!.trim(), style: ts(12.5, w: FontWeight.w300, h: 1.65)),
              ],
              if (l.isForRent) ...[
                const Heading('Rental details', padding: EdgeInsets.fromLTRB(0, 24, 0, 8)),
                _row('Price', '${money(l.rentPrice)} / day'),
                _row('Minimum', '${l.rentMinDays} day${l.rentMinDays == 1 ? '' : 's'}'),
                if (l.rentDeposit != null && l.rentDeposit! > 0)
                  _row('Deposit', '${money(l.rentDeposit)} (agree with owner)'),
                if (l.delivery != null) _row('Handover', kDelivery[l.delivery] ?? ''),
                const Heading('Availability', padding: EdgeInsets.fromLTRB(0, 22, 0, 4)),
                AvailabilityCalendar(
                  booked: _booked,
                  start: _start,
                  end: _end,
                  selectable: !_mine && !unavailable,
                  onChanged: (s, e) => setState(() {
                    _start = s;
                    _end = e;
                  }),
                  onInvalid: (m) => toast(context, m, error: true),
                ),
                if (_start != null && _end != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '${dMon(_start!)} - ${dMon(_end!)}  ·  ${_end!.difference(_start!).inDays + 1} days  ·  about ${money((_end!.difference(_start!).inDays + 1) * (l.rentPrice ?? 0))}',
                      style: ts(12, w: FontWeight.w500, color: V.maroon),
                    ),
                  )
                else if (!_mine && !unavailable)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('Tap a start and an end date.', style: ts(11, w: FontWeight.w300, color: V.muted)),
                  ),
              ],
              if ((l.area ?? '').isNotEmpty || l.isForRent) ...[
                const Heading('Pickup', padding: EdgeInsets.fromLTRB(0, 24, 0, 8)),
                if ((l.area ?? '').isNotEmpty) _row('Area', l.area!),
                _PickupAddress(l.id, _mine),
              ],
              if (_mine && l.status == 'active') ...[
                const SizedBox(height: 18),
                _OwnerTools(l.id),
              ],
              const Heading('Seller', padding: EdgeInsets.fromLTRB(0, 26, 0, 10)),
              _SellerCard(l.owner, l.ownerId),
              const SizedBox(height: 22),
              const SafetyBox(),
              const SizedBox(height: 150),
            ]),
          ),
        ]),
        // top bar
        Positioned(
          top: top + 6,
          left: 12,
          right: 12,
          child: Row(children: [
            _circle(VI.back, () => context.pop()),
            const Spacer(),
            _circle(VI.share, _share),
            const SizedBox(width: 8),
            if (!_mine) HeartButton(l.id, size: 42),
            const SizedBox(width: 8),
            if (!_mine) _circle(VI.more, _more),
            if (_mine) _circle(VI.edit, () => context.push('/create?edit=${l.id}')),
          ]),
        ),
        // bottom action bar
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + MediaQuery.of(context).padding.bottom),
            decoration: BoxDecoration(color: Colors.white, boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 18, offset: const Offset(0, -4)),
            ]),
            child: _mine
                ? Row(children: [
                    if (l.status == 'active' || l.status == 'on_rent') ...[
                      Expanded(child: PillButton('FEATURE', outline: true, onPressed: () => context.push('/boost/${l.id}'))),
                      const SizedBox(width: 10),
                    ],
                    Expanded(flex: 2, child: PillButton('EDIT LISTING', onPressed: () => context.push('/create?edit=${l.id}'))),
                  ])
                : unavailable
                    ? PillButton('NOT AVAILABLE', onPressed: null)
                    : Row(children: [
                        Expanded(
                            flex: l.isForRent ? 2 : 1,
                            child: PillButton(l.isForSale && !l.isForRent ? 'ASK TO BUY' : 'MESSAGE',
                                outline: l.isForRent, loading: _busy && !l.isForRent, onPressed: _busy ? null : _message)),
                        if (l.isForRent) ...[
                          const SizedBox(width: 10),
                          Expanded(
                              flex: 3,
                              child: PillButton('REQUEST TO RENT', loading: _busy, onPressed: _busy ? null : _requestRent)),
                        ],
                      ]),
          ),
        ),
      ]),
    );
  }

  Widget _circle(IconData i, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(color: Colors.white.withOpacity(0.9), shape: BoxShape.circle),
          child: Icon(i, size: 22, color: V.maroon),
        ),
      );

  Widget _fact(String t, {Color? dot}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(border: Border.all(color: V.chipBorder), borderRadius: BorderRadius.circular(30)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (dot != null) ...[
            Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle, border: Border.all(color: V.chipBorder))),
            const SizedBox(width: 6),
          ],
          Text(t, style: ts(11, w: FontWeight.w400)),
        ]),
      );

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 92, child: Text(k, style: ts(11.5, w: FontWeight.w300, color: V.muted))),
          Expanded(child: Text(v, style: ts(12, w: FontWeight.w500))),
        ]),
      );
}

class _SellerCard extends StatelessWidget {
  final Profile? p;
  final String id;
  const _SellerCard(this.p, this.id);
  @override
  Widget build(BuildContext context) {
    final name = p?.displayName ?? 'Seller';
    return GestureDetector(
      onTap: () => context.push('/user/$id'),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(border: Border.all(color: V.divider), borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          Avatar(url: p?.avatarUrl, name: name, size: 52),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: ts(13.5, w: FontWeight.w500)),
              const SizedBox(height: 3),
              if ((p?.ratingCount ?? 0) > 0)
                Row(children: [
                  StarRow(p!.ratingAvg, size: 12),
                  const SizedBox(width: 6),
                  Text('${p!.ratingAvg.toStringAsFixed(1)} (${p!.ratingCount})', style: ts(10.5, w: FontWeight.w300, color: V.muted)),
                ])
              else
                Text('No reviews yet', style: ts(10.5, w: FontWeight.w300, color: V.muted)),
              if (p != null) Padding(padding: const EdgeInsets.only(top: 6, bottom: 2), child: TrustBadges(p!)),
              if (p?.createdAt != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text('Member since ${monthYear(p!.createdAt!.toLocal())}',
                      style: ts(10.5, w: FontWeight.w300, color: V.muted)),
                ),
            ]),
          ),
          const Icon(VI.forward, size: 18, color: V.muted),
        ]),
      ),
    );
  }
}


/// Pickup address: sirf owner ya accepted renter ko dikhta hai (server decide karta hai).
class _PickupAddress extends StatefulWidget {
  final String listingId;
  final bool mine;
  const _PickupAddress(this.listingId, this.mine);
  @override
  State<_PickupAddress> createState() => _PickupAddressState();
}

class _PickupAddressState extends State<_PickupAddress> {
  String? _addr;
  bool _done = false;
  @override
  void initState() {
    super.initState();
    MoneyRepo().pickupAddress(widget.listingId).then((a) {
      if (mounted) setState(() {
        _addr = a;
        _done = true;
      });
    }).catchError((_) {
      if (mounted) setState(() => _done = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_done) return const SizedBox.shrink();
    if (_addr != null && _addr!.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InfoCard(_addr!.replaceAll(mapsLinkRe, '').replaceAll('Map:', '').trim(), icon: VI.lock, title: widget.mine ? 'Your pickup address (private)' : 'Pickup address'),
          if (mapsLinkRe.hasMatch(_addr!))
            TextLink('OPEN IN MAPS', onTap: () => launchUrl(Uri.parse(mapsLinkRe.firstMatch(_addr!)!.group(0)!), mode: LaunchMode.externalApplication)),
        ]),
      );
    }
    if (widget.mine) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text('The exact address is shared after the owner accepts your request.', style: ts(11, w: FontWeight.w300, color: V.muted, h: 1.5)),
    );
  }
}

/// Owner ke liye: Featured status + (Pro) stats.
class _OwnerTools extends ConsumerStatefulWidget {
  final String id;
  const _OwnerTools(this.id);
  @override
  ConsumerState<_OwnerTools> createState() => _OwnerToolsState();
}

class _OwnerToolsState extends ConsumerState<_OwnerTools> {
  Map<String, dynamic>? _stats;
  @override
  void initState() {
    super.initState();
    MoneyRepo().listingStats(widget.id).then((m) {
      if (mounted) setState(() => _stats = m);
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final boosted = ref.watch(boostIdsP).valueOrNull?.contains(widget.id) ?? false;
    final st = _stats;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (boosted)
        const Padding(padding: EdgeInsets.only(bottom: 10), child: Align(alignment: Alignment.centerLeft, child: FeaturedTag())),
      if (st != null)
        Row(children: [
          for (final e in [('Views', st['views']), ('Saves', st['favourites']), ('Chats', st['chats'])])
            Expanded(
              child: Container(
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: V.pinkCard, borderRadius: BorderRadius.circular(14)),
                child: Column(children: [
                  Text('${e.$2 ?? 0}', style: ts(20, w: FontWeight.w300, color: V.maroon)),
                  Text(e.$1, style: ts(10.5, w: FontWeight.w400)),
                ]),
              ),
            ),
        ]),
    ]);
  }
}
