import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/media.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/safety.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/repos.dart';
import '../../core/widgets/status.dart';
import '../trust/rental_checks.dart';
import '../listing/listing_card.dart';
import '../listing/video_player_page.dart';
import 'review_sheet.dart';

class ChatRoomScreen extends ConsumerStatefulWidget {
  final String id;
  const ChatRoomScreen({super.key, required this.id});
  @override
  ConsumerState<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends ConsumerState<ChatRoomScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  final _repo = ChatRepo();
  Profile? _other;
  Listing? _listing;
  String? _otherId;
  String? _err;
  bool _loading = true;
  bool _sending = false;
  bool _reviewedSale = true;
  Stream<List<Message>>? _stream;
  int _lastUnreadMark = 0;
  final Map<String, Future<String>> _urls = {};

  bool get _demo => widget.id.startsWith('demo-');

  @override
  void initState() {
    super.initState();
    if (_demo) {
      _loading = false;
    } else {
      _boot();
    }
  }

  Future<void> _boot() async {
    try {
      final h = await _repo.header(widget.id);
      if (h == null) {
        setState(() {
          _err = 'This conversation is not available.';
          _loading = false;
        });
        return;
      }
      final a = h['user_a'].toString();
      final b = h['user_b'].toString();
      _otherId = a == myId ? b : a;
      final futures = await Future.wait([
        ProfileRepo().get(_otherId!),
        h['listing_id'] == null ? Future.value(null) : ListingRepo().get(h['listing_id'].toString()),
      ]);
      _other = futures[0] as Profile?;
      _listing = futures[1] as Listing?;
      _stream = _repo.stream(widget.id);
      await _checkSaleReview();
      await _repo.markRead(widget.id);
      ref.invalidate(convsP);
      if (mounted) setState(() => _loading = false);
    } catch (e) {
      if (mounted) setState(() {
        _err = friendlyError(e);
        _loading = false;
      });
    }
  }

  Future<void> _checkSaleReview() async {
    final l = _listing;
    if (l != null && l.status == 'sold' && l.ownerId == _otherId) {
      // main buyer hoon?
      try {
        final raw = await db.from('listings').select('sold_to').eq('id', l.id).maybeSingle();
        if (raw?['sold_to']?.toString() == myId) {
          _reviewedSale = await ReviewRepo().alreadyReviewed(listingId: l.id);
          return;
        }
      } catch (_) {}
    }
    _reviewedSale = true;
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // lafzon ki list ab core/widgets/safety.dart me hai (dono taraf ki warning ek hi list se)
  bool _looksRisky(String t) => looksRisky(t);

  Future<void> _send() async {
    final t = _text.text.trim();
    if (t.isEmpty || _sending) return;
    if (_looksRisky(t)) {
      final go = await confirmDialog(context,
          title: 'Be careful',
          message: 'This message mentions money, accounts or personal codes. Never send money in advance to someone you have not met, and never share passwords, OTP codes or card numbers. Veloure will never ask for them.',
          yes: 'SEND ANYWAY',
          no: 'EDIT');
      if (!go) return;
    }
    _text.clear();
    setState(() => _sending = true);
    try {
      await _repo.sendText(widget.id, t);
    } catch (e) {
      _text.text = t;
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _attach() async {
    final a = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 8),
          ListTile(leading: Icon(VI.camera, color: V.maroon), title: Text('Camera', style: ts(13.5)), onTap: () => Navigator.pop(c, 'camera')),
          ListTile(leading: Icon(VI.image, color: V.maroon), title: Text('Photo from gallery', style: ts(13.5)), onTap: () => Navigator.pop(c, 'gallery')),
          ListTile(
              leading: Icon(VI.video, color: V.maroon),
              title: Text('Video from gallery', style: ts(13.5)),
              // v15: video ki location nahi hatti
              subtitle: Text('Location in videos is not removed', style: ts(10.5, w: FontWeight.w300, color: V.muted)),
              onTap: () => Navigator.pop(c, 'video')),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (a == null) return;
    setState(() => _sending = true);
    try {
      if (a == 'video') {
        final p = await pickVideo(ImageSource.gallery);
        if (p != null) await _repo.sendMedia(widget.id, p.bytes, p.ext, video: true);
      } else {
        final p = await pickImage(a == 'camera' ? ImageSource.camera : ImageSource.gallery);
        if (p != null) await _repo.sendMedia(widget.id, p.bytes, p.ext, video: false);
      }
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _markSold() async {
    final l = _listing!;
    final name = _other?.displayName ?? 'this person';
    final ok = await confirmDialog(context,
        title: 'Mark as sold?',
        message: '"${l.title}" will be marked as sold to $name. They will be able to leave you a review.',
        yes: 'MARK SOLD');
    if (!ok) return;
    try {
      await ListingRepo().markSold(l.id, _otherId);
      final fresh = await ListingRepo().get(l.id);
      if (mounted) {
        setState(() => _listing = fresh);
        toast(context, 'Marked as sold.');
      }
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  void _menu() {
    final isOwner = _listing?.ownerId == myId;
    showModalBottomSheet(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 8),
          if (isOwner && _listing != null && _listing!.isForSale && _listing!.status == 'active')
            ListTile(
                leading: Icon(VI.tag, color: V.maroon),
                title: Text('Mark item as sold to ${_other?.displayName ?? 'them'}', style: ts(13.5)),
                onTap: () {
                  Navigator.pop(c);
                  _markSold();
                }),
          ListTile(
              leading: Icon(VI.user, color: V.maroon),
              title: Text('View profile', style: ts(13.5)),
              onTap: () {
                Navigator.pop(c);
                context.push('/user/$_otherId');
              }),
          ListTile(
              leading: Icon(VI.flag, color: V.maroon),
              title: Text('Report user', style: ts(13.5)),
              onTap: () {
                Navigator.pop(c);
                showReportSheet(context, 'user', _otherId!);
              }),
          ListTile(
              leading: Icon(VI.block, color: V.maroon),
              title: Text('Block', style: ts(13.5)),
              onTap: () async {
                Navigator.pop(c);
                final done = await confirmAndBlock(context, _otherId!, _other?.displayName ?? 'this user');
                if (done && mounted) {
                  ref.invalidate(convsP);
                  context.pop();
                }
              }),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  Future<String> _signed(String path) => _urls.putIfAbsent(path, () => _repo.signedUrl(path));

  @override
  Widget build(BuildContext context) {
    if (_demo) return _DemoChat(id: widget.id);
    if (_loading) return Scaffold(body: Center(child: CircularProgressIndicator(color: V.maroon)));
    if (_err != null) {
      return Scaffold(body: SafeArea(child: Column(children: [const ScreenTitle(''), Expanded(child: ErrorState(_err!, onRetry: _boot))])));
    }
    final isSystem = _otherId == '00000000-0000-4000-8000-000000000001';
    final name = _other?.displayName ?? 'Chat';
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          // header
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
            child: Row(children: [
              IconButton(onPressed: () => context.pop(), icon: Icon(VI.back, color: V.maroon)),
              GestureDetector(
                onTap: isSystem ? null : () => context.push('/user/$_otherId'),
                child: isSystem
                    ? ClipOval(child: Image.asset('assets/logo.png', width: 40, height: 40, fit: BoxFit.cover))
                    : Avatar(url: _other?.avatarUrl, name: name, size: 40),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(14, w: FontWeight.w600))),
                    if (isSystem || _other?.isVerified == true) const Padding(padding: EdgeInsets.only(left: 6), child: VerifiedMark(size: 15)),
                  ]),
                  if ((_other?.ratingCount ?? 0) > 0)
                    Text('${_other!.ratingAvg.toStringAsFixed(1)} rating', style: ts(10.5, w: FontWeight.w300, color: V.muted)),
                ]),
              ),
              if (!isSystem) IconButton(onPressed: _menu, icon: Icon(VI.more, color: V.maroon)),
            ]),
          ),
          Divider(height: 1, color: V.divider),
          if (!isSystem)
            GestureDetector(
              onTap: () => context.push('/safety'),
              child: Container(
                width: double.infinity,
                color: V.pinkCard,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                child: Row(children: [
                  Icon(VI.shield, size: 14, color: V.maroon),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Veloure does not handle payments. Do not pay in advance to someone you have not met.', style: ts(10, w: FontWeight.w300, h: 1.35))),
                ]),
              ),
            ),
          // v13: listing card ab upar pinned nahi, messages ke saath neeche (list ke andar) dikhta hai
          if (_listing != null && !_reviewedSale)
            Container(
              width: double.infinity,
              color: V.pinkCard,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(children: [
                Expanded(child: Text('You bought this item. How was it?', style: ts(11.5, color: V.maroon, w: FontWeight.w500))),
                TextLink('REVIEW', onTap: () async {
                  final ok = await showReviewSheet(context, reviewedUserId: _otherId!, name: name, listingId: _listing!.id);
                  if (ok) setState(() => _reviewedSale = true);
                }),
              ]),
            ),
          Expanded(
            child: StreamBuilder<List<Message>>(
              stream: _stream,
              builder: (c, snap) {
                if (snap.hasError) return ErrorState(friendlyError(snap.error!), onRetry: () => setState(() => _stream = _repo.stream(widget.id)));
                if (!snap.hasData) return Center(child: CircularProgressIndicator(color: V.maroon));
                final msgs = snap.data!; // newest first
                final unreadIn = msgs.where((m) => m.senderId != myId && m.readAt == null).length;
                if (unreadIn > 0 && unreadIn != _lastUnreadMark) {
                  _lastUnreadMark = unreadIn;
                  _repo.markRead(widget.id).then((_) => ref.invalidate(convsP));
                }
                if (msgs.isEmpty && _listing == null) {
                  return EmptyState('Say hello to $name.', icon: VI.chat);
                }
                // reverse list: aakhri index sab se upar hota hai, yani listing card pehle message ke theek upar
                final extra = _listing != null ? 1 : 0;
                return ListView.builder(
                  controller: _scroll,
                  reverse: true,
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  itemCount: msgs.length + extra,
                  itemBuilder: (c, i) => i == msgs.length
                      ? _listingBar(_listing!)
                      : _bubble(msgs[i], i + 1 < msgs.length ? msgs[i + 1] : null, msgs.length),
                );
              },
            ),
          ),
          if (isSystem)
            Container(
              padding: const EdgeInsets.all(14),
              child: Text('This is an automated chat from Veloure.', style: ts(11, w: FontWeight.w300, color: V.muted)),
            )
          else
            _composer(),
        ]),
      ),
    );
  }

  /// Jis item ke baare me baat ho rahi hai: chat ke andar ek card (messages ke saath)
  Widget _listingBar(Listing l) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: V.pinkCard,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push('/listing/${l.id}'),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(children: [
            ClipRRect(borderRadius: BorderRadius.circular(8), child: SizedBox(width: 38, height: 46, child: NetImage(l.coverUrl))),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(12.5, w: FontWeight.w500)),
                const SizedBox(height: 2),
                PriceLine(l, size: 11),
              ]),
            ),
            if (l.status == 'sold')
              Text('SOLD', style: ts(10, w: FontWeight.w600, ls: 2, color: V.maroon))
            else
              Icon(VI.forward, size: 16, color: V.muted),
          ]),
        ),
          ),
        ),
      );

  Widget _composer() => Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
        decoration: BoxDecoration(color: V.bg, border: Border(top: BorderSide(color: V.divider))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          IconButton(onPressed: _sending ? null : _attach, icon: Icon(VI.image, color: V.maroon, size: 26)),
          Expanded(
            child: Container(
              constraints: const BoxConstraints(minHeight: 46),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(color: V.fill, borderRadius: BorderRadius.circular(24)),
              child: TextField(
                controller: _text,
                minLines: 1,
                maxLines: 5,
                maxLength: 2000,
                textCapitalization: TextCapitalization.sentences,
                style: ts(13),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  counterText: '',
                  hintText: 'Message',
                  hintStyle: ts(12.5, w: FontWeight.w300, color: V.muted),
                  contentPadding: const EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _send,
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: V.brand, shape: BoxShape.circle),
              child: _sending
                  ? const Padding(padding: EdgeInsets.all(13), child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(VI.send, color: Colors.white, size: 21),
            ),
          ),
        ]),
      );

  Widget _bubble(Message m, Message? older, int version) {
    final mine = m.senderId == myId;
    if (m.kind == 'system') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(color: V.pinkCard, borderRadius: BorderRadius.circular(14)),
            child: Text(m.body ?? '', textAlign: TextAlign.center, style: ts(11, w: FontWeight.w400, color: V.maroon, h: 1.4)),
          ),
        ),
      );
    }
    if (m.kind == 'rent_request') {
      final rid = m.meta['request_id']?.toString();
      if (rid == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: RentRequestCard(requestId: rid, version: version, otherName: _other?.displayName ?? 'them', onSend: (t) => _repo.sendText(widget.id, t), onChanged: () async {
          final fresh = _listing == null ? null : await ListingRepo().get(_listing!.id);
          if (mounted) setState(() => _listing = fresh ?? _listing);
          ref.invalidate(convsP);
        }),
      );
    }
    final time = hm12(m.createdAt);
    Widget content;
    if (m.kind == 'image' && m.mediaPath != null) {
      content = FutureBuilder<String>(
        future: _signed(m.mediaPath!),
        builder: (c, s) => ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: GestureDetector(
            onTap: s.hasData ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => _ImageViewer(url: s.data!))) : null,
            child: SizedBox(width: 210, height: 250, child: s.hasData ? NetImage(s.data!) : Container(color: V.pinkCard)),
          ),
        ),
      );
    } else if (m.kind == 'video' && m.mediaPath != null) {
      content = FutureBuilder<String>(
        future: _signed(m.mediaPath!),
        builder: (c, s) => GestureDetector(
          onTap: s.hasData ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => VideoPlayerPage(url: s.data!))) : null,
          child: Container(
            width: 210,
            height: 150,
            decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(16)),
            child: const Center(child: Icon(VI.play, color: Colors.white, size: 38)),
          ),
        ),
      );
    } else {
      content = Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.74),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: mine ? V.brand : V.fill,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(mine ? 18 : 4),
            bottomRight: Radius.circular(mine ? 4 : 18),
          ),
        ),
        child: Text(m.body ?? '', style: ts(13, w: FontWeight.w400, color: mine ? Colors.white : V.ink, h: 1.4)),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Column(
        crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          content,
          // v12: unverified banda payment / advance ki baat kare to paane wale ko warning
          if (!mine && m.kind == 'text' && _otherId != '00000000-0000-4000-8000-000000000001' &&
              _other?.isVerified != true && looksRisky(m.body ?? ''))
            const RiskyMessageWarning(),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 3, 4, 0),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(time, style: ts(9.5, w: FontWeight.w300, color: V.muted)),
              if (mine) ...[
                const SizedBox(width: 4),
                Icon(m.readAt != null ? VI.checks : VI.check, size: 13, color: m.readAt != null ? V.maroon : V.muted),
              ],
            ]),
          ),
        ],
      ),
    );
  }
}

class _ImageViewer extends StatelessWidget {
  final String url;
  const _ImageViewer({required this.url});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Stack(children: [
            Center(child: InteractiveViewer(child: NetImage(url, fit: BoxFit.contain))),
            Positioned(top: 8, left: 8, child: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(VI.close, color: Colors.white, size: 26))),
          ]),
        ),
      );
}

/// Rent request card: dates, status aur state-machine ke buttons.
class RentRequestCard extends StatefulWidget {
  final String requestId;
  final int version;
  final String otherName;
  final VoidCallback onChanged;
  final Future<void> Function(String text)? onSend; // chat me message bhejne ke liye (Buy request)
  const RentRequestCard({super.key, required this.requestId, required this.version, required this.otherName, required this.onChanged, this.onSend});
  @override
  State<RentRequestCard> createState() => _RentRequestCardState();
}

class _RentRequestCardState extends State<RentRequestCard> {
  RentRequest? _r;
  bool _loaded = false;
  bool _busy = false;
  bool _reviewed = true;
  Map<String, dynamic>? _ag; // v12 rental agreement

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant RentRequestCard old) {
    super.didUpdateWidget(old);
    if (old.version != widget.version) _load();
  }

  Future<void> _load() async {
    try {
      final r = await RentRepo().get(widget.requestId);
      bool reviewed = true;
      if (r != null && r.status == 'returned') {
        reviewed = await ReviewRepo().alreadyReviewed(rentRequestId: r.id);
      }
      Map<String, dynamic>? ag;
      if (r != null && (r.status == 'accepted' || r.status == 'on_rent' || r.status == 'returned')) {
        try {
          ag = await RentRepo().agreement(r.id);
        } catch (_) {}
      }
      if (mounted) setState(() {
        _r = r;
        _ag = ag;
        _reviewed = reviewed;
        _loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  Future<void> _set(String status, {String? reason, String? confirmTitle, String? confirmMsg}) async {
    if (confirmTitle != null) {
      final ok = await confirmDialog(context, title: confirmTitle, message: confirmMsg ?? '', yes: 'YES');
      if (!ok) return;
    }
    setState(() => _busy = true);
    try {
      await RentRepo().setStatus(widget.requestId, status, reason: reason);
      await _load();
      widget.onChanged();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const Skeleton(height: 150, radius: 20);
    final r = _r;
    if (r == null) return const SizedBox.shrink();
    final l = r.listing;
    final iAmOwner = r.ownerId == myId;
    final total = r.days * (l?.rentPrice ?? 0);
    final label = {
      'pending': 'PENDING',
      'accepted': 'ACCEPTED',
      'declined': 'DECLINED',
      'cancelled': 'CANCELLED',
      'on_rent': 'ON RENT',
      'returned': 'RETURNED',
    }[r.status] ?? r.status.toUpperCase();
    final done = r.status == 'declined' || r.status == 'cancelled' || r.status == 'returned';
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: V.pinkCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: V.chipBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('RENT REQUEST', style: ts(10.5, w: FontWeight.w600, ls: 2, color: V.maroon)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: done ? V.fill : V.brand, borderRadius: BorderRadius.circular(12)),
            child: Text(label, style: ts(8.5, w: FontWeight.w600, ls: 1.2, color: done ? V.muted : Colors.white)),
          ),
        ]),
        const SizedBox(height: 12),
        if (l != null)
          Row(children: [
            ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 44, height: 56, child: NetImage(l.coverUrl))),
            const SizedBox(width: 12),
            Expanded(child: Text(l.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(13, w: FontWeight.w500))),
          ]),
        const SizedBox(height: 12),
        _line(VI.calendar, '${dMon(r.start)} - ${dMon(r.end)}  ·  ${r.days} day${r.days == 1 ? '' : 's'}'),
        if (l?.rentPrice != null) _line(VI.tag, 'About ${money(total)}  (${money(l!.rentPrice)} / day)'),
        if ((l?.rentDeposit ?? 0) > 0) _line(VI.info, 'Deposit ${money(l!.rentDeposit)}. Arrange directly.'),
        if (r.status == 'cancelled' && (r.cancelReason ?? '').isNotEmpty) _line(VI.info, r.cancelReason!),
        const SizedBox(height: 4),
        Text('Payment is arranged directly between you two. Veloure does not handle money.',
            style: ts(10, w: FontWeight.w300, color: V.muted, h: 1.4)),
        if (_ag != null) _agreementBox(r),
        ..._actions(r, iAmOwner),
        if (r.status == 'returned' && !_reviewed)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Your review shows once you both have reviewed, or after 7 days.', style: ts(10, w: FontWeight.w300, color: V.muted, h: 1.4)),
          ),
        if (r.status == 'accepted' || r.status == 'on_rent' || r.status == 'returned')
          RentalChecksSection(requestId: r.id, status: r.status, ownerId: r.ownerId),
      ]),
    );
  }

  // ---------- v12: rental agreement ----------
  bool _agreed(String k) => (_ag?[k] ?? '').toString().isNotEmpty;

  String _agreementText() {
    final t = Map<String, dynamic>.from((_ag?['terms'] as Map?) ?? {});
    String d(dynamic v) {
      try {
        return dMonYear(parseDate(v.toString()));
      } catch (_) {
        return v?.toString() ?? '';
      }
    }

    final photos = (t['before_photos'] is List) ? (t['before_photos'] as List).length : 0;
    final deposit = (t['cash_deposit'] as num?) ?? 0;
    return 'Item: ${t['title'] ?? ''}\n'
        'Owner: ${t['owner'] ?? ''}\n'
        'Renter: ${t['renter'] ?? ''}\n'
        'Dates: ${d(t['start_date'])} to ${d(t['end_date'])} (${t['days'] ?? ''} days)\n'
        'Rent: ${money(t['rent_per_day'] as num?)} per day, ${money(t['total_rent'] as num?)} in total\n'
        'Security deposit (cash, paid directly): ${deposit > 0 ? money(deposit) : 'None'}\n'
        'Handover: ${t['handover'] ?? 'As agreed in chat'}\n'
        'Condition when listed: ${conditionLabel(t['condition']?.toString())}\n'
        'Condition photos saved with this agreement: $photos\n\n'
        'By tapping I AGREE we both agree that:\n'
        '1. The renter returns the item on the end date in the same condition.\n'
        '2. Rent and deposit are paid directly between us. Veloure does not take or hold any money.\n'
        '3. The deposit is returned when the item comes back without damage.\n'
        '4. Damage or late return is settled between us. This agreement, the condition photos and our chat are the record.\n'
        '5. Veloure only keeps this record and is not a party to this deal.';
  }

  Future<void> _openAgreement(RentRequest r) async {
    final iAmOwner = r.ownerId == myId;
    final mineDone = _agreed(iAmOwner ? 'owner_accepted_at' : 'renter_accepted_at');
    final canAgree = r.status == 'accepted' && !mineDone;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Rental agreement', style: ts(15, w: FontWeight.w600)),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_agreementText(), style: ts(12, w: FontWeight.w300, h: 1.55)),
            if (canAgree) ...[
              const SizedBox(height: 10),
              Text('Tip: add condition photos below first. Photos added before you agree are saved in the agreement.',
                  style: ts(10.5, w: FontWeight.w400, color: V.maroon, h: 1.45)),
            ],
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text('CLOSE', style: ts(11, w: FontWeight.w600, color: V.muted, ls: 1.5))),
          if (canAgree)
            TextButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text('I AGREE', style: ts(11, w: FontWeight.w600, color: V.maroon, ls: 1.5))),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await RentRepo().acceptAgreement(r.id);
      await _load();
      widget.onChanged();
      if (mounted) toast(context, 'You accepted the rental agreement.');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _agreementBox(RentRequest r) {
    final owner = _agreed('owner_accepted_at');
    final renter = _agreed('renter_accepted_at');
    final iAmOwner = r.ownerId == myId;
    final mineDone = iAmOwner ? owner : renter;
    Widget who(String t, bool ok) => Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(children: [
            Icon(ok ? VI.check : VI.clock, size: 14, color: ok ? V.maroon : V.muted),
            const SizedBox(width: 6),
            Text('$t: ${ok ? 'Agreed' : 'Not yet'}', style: ts(11, w: FontWeight.w400, color: ok ? V.ink : V.muted)),
          ]),
        );
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: V.bg, borderRadius: BorderRadius.circular(14), border: Border.all(color: V.chipBorder)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('RENTAL AGREEMENT', style: ts(10, w: FontWeight.w600, ls: 2, color: V.maroon)),
        who(iAmOwner ? 'You (owner)' : 'Owner', owner),
        who(iAmOwner ? 'Renter' : 'You (renter)', renter),
        if (r.status == 'accepted' && !(owner && renter))
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Both of you must agree before the item is handed over.',
                style: ts(10, w: FontWeight.w300, color: V.muted, h: 1.4)),
          ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: PillButton(r.status == 'accepted' && !mineDone ? 'VIEW & AGREE' : 'VIEW AGREEMENT',
                height: 40, outline: mineDone || r.status != 'accepted', onPressed: _busy ? null : () => _openAgreement(r)),
          ),
        ]),
      ]),
    );
  }

  List<Widget> _actions(RentRequest r, bool owner) {
    final w = <Widget>[];
    Widget btn(String t, VoidCallback f, {bool outline = false}) => Expanded(child: PillButton(t, height: 44, outline: outline, loading: false, onPressed: _busy ? null : f));
    if (owner && r.status == 'pending') {
      w.add(Row(children: [
        btn('DECLINE', () => _set('declined', confirmTitle: 'Decline request?'), outline: true),
        const SizedBox(width: 10),
        btn('ACCEPT', () => _set('accepted')),
      ]));
    } else if (owner && r.status == 'accepted') {
      w.add(Row(children: [
        btn('CANCEL', () => _cancelWithReason(), outline: true),
        const SizedBox(width: 10),
        btn('HANDED OVER', () => _set('on_rent', confirmTitle: 'Mark as handed over?', confirmMsg: 'Do this when the renter has received the item.')),
      ]));
    } else if (owner && r.status == 'on_rent') {
      w.add(Row(children: [btn('MARK RETURNED', () => _set('returned', confirmTitle: 'Mark as returned?', confirmMsg: 'Do this once you have the item back.'))]));
    } else if (!owner && (r.status == 'pending' || r.status == 'accepted')) {
      w.add(Row(children: [btn('CANCEL REQUEST', () => _cancelWithReason(), outline: true)]));
    } else if (!owner && r.status == 'on_rent' && _canBuy(r)) {
      final l = r.listing!;
      w.add(Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: V.bg, borderRadius: BorderRadius.circular(14), border: Border.all(color: V.chipBorder)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Liked it? You have had this for ${DateTime.now().difference(r.start).inDays} days.',
              style: ts(12, w: FontWeight.w500)),
          const SizedBox(height: 3),
          Text('You can ask the owner to sell it to you for ${money(l.salePrice)}. You agree on payment directly.',
              style: ts(10.5, w: FontWeight.w300, color: V.muted, h: 1.45)),
          const SizedBox(height: 10),
          Row(children: [
            btn('ASK TO BUY', () async {
              final send = widget.onSend;
              if (send == null) return;
              setState(() => _busy = true);
              try {
                await send('Hi! I have really liked this and would like to buy it for ${money(l.salePrice)}. Is it available to buy?');
                if (mounted) toast(context, 'Sent. The owner can reply in this chat.');
              } catch (e) {
                if (mounted) toast(context, friendlyError(e), error: true);
              } finally {
                if (mounted) setState(() => _busy = false);
              }
            }),
          ]),
        ]),
      ));
    } else if (r.status == 'returned' && !_reviewed) {
      final otherId = owner ? r.renterId : r.ownerId;
      w.add(Row(children: [
        btn('RATE YOUR EXPERIENCE', () async {
          final ok = await showReviewSheet(context, reviewedUserId: otherId, name: widget.otherName, rentRequestId: r.id);
          if (ok) setState(() => _reviewed = true);
        })
      ]));
    }
    if (w.isEmpty) return w;
    return [const SizedBox(height: 14), ...w];
  }

  /// Item 10+ din se renter ke paas hai aur sale ke liye bhi listed hai
  bool _canBuy(RentRequest r) {
    final l = r.listing;
    if (l == null || !l.isForSale || (l.salePrice ?? 0) <= 0) return false;
    return DateTime.now().difference(r.start).inDays >= 10;
  }

  Future<void> _cancelWithReason() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('Cancel request?', style: ts(15, w: FontWeight.w600)),
        content: VField(controller: c, hint: 'Reason (optional)', maxLines: 2),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text('BACK', style: ts(11, w: FontWeight.w600, color: V.muted, ls: 1.5))),
          TextButton(onPressed: () => Navigator.pop(d, true), child: Text('CANCEL REQUEST', style: ts(11, w: FontWeight.w600, color: V.maroon, ls: 1.5))),
        ],
      ),
    );
    final reason = c.text.trim();
    c.dispose();
    if (ok == true) await _set('cancelled', reason: reason.isEmpty ? null : reason);
  }

  Widget _line(IconData i, String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(i, size: 16, color: V.maroon),
          const SizedBox(width: 8),
          Expanded(child: Text(t, style: ts(12, w: FontWeight.w400, h: 1.4))),
        ]),
      );
}

/// Sample chat (sirf kShowDemoChats = true par dikhta hai)
class _DemoChat extends StatelessWidget {
  final String id;
  const _DemoChat({required this.id});
  @override
  Widget build(BuildContext context) {
    final c = demoMessages(id);
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
            child: Row(children: [
              IconButton(onPressed: () => context.pop(), icon: Icon(VI.back, color: V.maroon)),
              Text(c.$1, style: ts(14, w: FontWeight.w600)),
            ]),
          ),
          Container(
            width: double.infinity,
            color: V.pinkCard,
            padding: const EdgeInsets.all(12),
            child: Text('Sample conversation. Real chats will appear here.', textAlign: TextAlign.center, style: ts(11, color: V.maroon, w: FontWeight.w500)),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.all(16), children: [
              for (final m in c.$2)
                Align(
                  alignment: m.$1 ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.74),
                    decoration: BoxDecoration(color: m.$1 ? V.brand : V.fill, borderRadius: BorderRadius.circular(18)),
                    child: Text(m.$2, style: ts(13, color: m.$1 ? Colors.white : V.ink, h: 1.4)),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

(String, List<(bool, String)>) demoMessages(String id) {
  switch (id) {
    case 'demo-1':
      return ('Ayesha Khan', [
        (false, 'Assalam o alaikum! Is the lehenga still available?'),
        (true, 'Walaikum assalam, yes it is.'),
        (false, 'Is the lehenga available for 14 to 16 March?'),
      ]);
    case 'demo-2':
      return ('Hira Siddiqui', [
        (true, 'Hope the dress worked well for the event.'),
        (false, 'It was perfect, thank you! I will return it tomorrow.'),
      ]);
    default:
      return ('Sana Malik', [
        (false, 'Hi, I love the sharara. Is the price negotiable?'),
        (true, 'A little, what did you have in mind?'),
        (false, 'Can you do Rs 12,000 for the sharara?'),
      ]);
  }
}
