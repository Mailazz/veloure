import 'package:flutter/material.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models.dart';
import '../../data/v4.dart';
import '../listing/video_player_page.dart';
import 'admin_common.dart';

/// v15: Admin ke liye ek dispute ka poora saboot ek jagah:
/// rental agreement, handover / return photos aur videos, dispute ka media aur chat.
/// Har dafa kholne par server audit log me likhta hai (admin_dispute_evidence).
class AdminDisputeEvidenceScreen extends StatefulWidget {
  final String disputeId;
  const AdminDisputeEvidenceScreen({super.key, required this.disputeId});
  @override
  State<AdminDisputeEvidenceScreen> createState() => _AdminDisputeEvidenceScreenState();
}

class _AdminDisputeEvidenceScreenState extends State<AdminDisputeEvidenceScreen> {
  Map<String, dynamic>? _e;
  String? _err;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _err = null);
    try {
      final r = await db.rpc('admin_dispute_evidence', params: {'p_id': widget.disputeId});
      if (mounted) setState(() => _e = Map<String, dynamic>.from(r as Map));
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    }
  }

  static bool _isVideo(String p) {
    final l = p.toLowerCase();
    return l.endsWith('.mp4') || l.endsWith('.mov') || l.endsWith('.webm') || l.endsWith('.3gp') || l.endsWith('.mkv') || l.endsWith('.m4v');
  }

  String _date(dynamic v) {
    if (v == null) return '-';
    final t = DateTime.tryParse(v.toString());
    if (t == null) return v.toString();
    return '${dMonYear(t.toLocal())}, ${hm12(t)}';
  }

  Widget _h(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 22, 0, 8),
        child: Text(t.toUpperCase(), style: ts(10.5, w: FontWeight.w600, ls: 2, color: V.maroon)),
      );

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 110, child: Text(k, style: ts(11.5, w: FontWeight.w300, color: V.muted))),
          Expanded(child: Text(v, style: ts(12, w: FontWeight.w400, h: 1.4))),
        ]),
      );

  /// photo = SignedImage, video = tile jo player kholta hai
  Widget _media(String bucket, String path, {double size = 90}) {
    if (!_isVideo(path)) return SignedImage(bucket, path, size: size);
    return GestureDetector(
      onTap: () async {
        try {
          final url = await MoneyRepo().signed(bucket, path);
          if (mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => VideoPlayerPage(url: url)));
        } catch (e) {
          if (mounted) toast(context, friendlyError(e), error: true);
        }
      },
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(12)),
        child: const Center(child: Icon(VI.play, color: Colors.white, size: 28)),
      ),
    );
  }

  Widget _wrap(String bucket, List paths) => paths.isEmpty
      ? Text('None', style: ts(11.5, w: FontWeight.w300, color: V.muted))
      : Wrap(spacing: 8, runSpacing: 8, children: [for (final p in paths) _media(bucket, p.toString())]);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const ScreenTitle('Dispute evidence'),
          Expanded(
            child: _err != null
                ? ErrorState(_err!, onRetry: _load)
                : _e == null
                    ? Center(child: CircularProgressIndicator(color: V.maroon))
                    : _body(),
          ),
        ]),
      ),
    );
  }

  Widget _body() {
    final d = Map<String, dynamic>.from((_e!['dispute'] as Map?) ?? {});
    final r = Map<String, dynamic>.from((_e!['request'] as Map?) ?? {});
    final a = _e!['agreement'] is Map ? Map<String, dynamic>.from(_e!['agreement'] as Map) : null;
    final terms = a == null ? <String, dynamic>{} : Map<String, dynamic>.from((a['terms'] as Map?) ?? {});
    final checks = (_e!['checks'] as List?) ?? [];
    final msgs = (_e!['messages'] as List?) ?? [];
    final owner = (r['owner'] ?? '').toString();
    final renter = (r['renter'] ?? '').toString();

    return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
      _h('Dispute'),
      _kv('Reason', (d['reason'] ?? '').toString()),
      _kv('Reported by', (d['reporter'] ?? '').toString()),
      _kv('Against', (d['against'] ?? '').toString()),
      _kv('Status', (d['status'] ?? '').toString()),
      _kv('Sent', _date(d['created_at'])),
      if ((d['description'] ?? '').toString().isNotEmpty) _kv('Details', d['description'].toString()),
      const SizedBox(height: 6),
      _wrap('rental-checks', (d['media'] as List?) ?? []),
      if ((d['reply_text'] ?? '').toString().isNotEmpty || ((d['reply_media'] as List?) ?? []).isNotEmpty) ...[
        const SizedBox(height: 10),
        _kv('Reply', (d['reply_text'] ?? '').toString()),
        _wrap('rental-checks', (d['reply_media'] as List?) ?? []),
      ],
      _h('Rental'),
      _kv('Item', (r['listing_title'] ?? '').toString()),
      _kv('Owner', owner),
      _kv('Renter', renter),
      _kv('Dates', '${r['start_date'] ?? ''} to ${r['end_date'] ?? ''}'),
      _kv('Status', (r['status'] ?? '').toString()),
      _h('Rental agreement'),
      if (a == null)
        Text('No agreement for this rental (made before v12, or never accepted by the owner).',
            style: ts(11.5, w: FontWeight.w300, color: V.muted, h: 1.5))
      else ...[
        _kv('Rent per day', money(terms['rent_per_day'] as num?)),
        _kv('Total rent', money(terms['total_rent'] as num?)),
        _kv('Cash deposit', money(terms['cash_deposit'] as num?)),
        _kv('Handover', (terms['handover'] ?? '-').toString()),
        _kv('Condition', conditionLabel(terms['condition']?.toString())),
        _kv('Owner agreed', _date(a['owner_accepted_at'])),
        _kv('Renter agreed', _date(a['renter_accepted_at'])),
        const SizedBox(height: 6),
        Text('Photos saved in the agreement', style: ts(11, w: FontWeight.w500)),
        const SizedBox(height: 6),
        _wrap('rental-checks', (terms['before_photos'] as List?) ?? []),
      ],
      _h('Handover proof'),
      if (checks.isEmpty) Text('No photos or videos were added.', style: ts(11.5, w: FontWeight.w300, color: V.muted)),
      for (final c in checks) ...[
        Builder(builder: (_) {
          final m = Map<String, dynamic>.from(c as Map);
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${(m['type'] ?? '').toString().toUpperCase()}  ·  ${m['by']} (${m['by_owner'] == true ? 'owner' : 'renter'})  ·  ${_date(m['at'])}',
                  style: ts(10.5, w: FontWeight.w500, color: V.muted)),
              const SizedBox(height: 6),
              _wrap('rental-checks', (m['photos'] as List?) ?? []),
            ]),
          );
        }),
      ],
      _h('Chat (last 200 messages)'),
      if (msgs.isEmpty) Text('No chat found.', style: ts(11.5, w: FontWeight.w300, color: V.muted)),
      for (final x in msgs)
        Builder(builder: (_) {
          final m = Map<String, dynamic>.from(x as Map);
          final kind = (m['kind'] ?? 'text').toString();
          final path = m['media_path']?.toString();
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: m['by_owner'] == true ? V.pinkCard : V.fill,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${m['by']} (${m['by_owner'] == true ? 'owner' : 'renter'})  ·  ${_date(m['at'])}',
                  style: ts(9.5, w: FontWeight.w500, color: V.muted)),
              const SizedBox(height: 4),
              if ((kind == 'image' || kind == 'video') && path != null)
                _media('chat-media', path, size: 120)
              else
                Text(kind == 'rent_request' ? '[Rent request]' : (m['body'] ?? '').toString(),
                    style: ts(12, w: FontWeight.w300, h: 1.45)),
            ]),
          );
        }),
    ]);
  }
}
