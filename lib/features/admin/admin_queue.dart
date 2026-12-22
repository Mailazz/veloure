import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/status.dart';
import '../../data/v4.dart';
import 'admin_common.dart';

/// Ek queue: ek-ek item dikhta hai, decision ke baad "Next" khud aa jata hai.
class AdminQueueScreen extends StatefulWidget {
  final String kind; // verifications | payments | disputes | reports
  const AdminQueueScreen({super.key, required this.kind});
  @override
  State<AdminQueueScreen> createState() => _AdminQueueScreenState();
}

class _AdminQueueScreenState extends State<AdminQueueScreen> {
  List<Map<String, dynamic>>? _items;
  String? _err;
  bool _busy = false;
  int _done = 0;

  static const _titles = {
    'verifications': 'Verifications',
    'payments': 'Payments',
    'disputes': 'Disputes',
    'reports': 'Reports',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _err = null);
    try {
      final r = await AdminRepo().queue(widget.kind);
      if (mounted) setState(() => _items = r);
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    }
  }

  Future<void> _run(Future<void> Function() f, String okMsg) async {
    setState(() => _busy = true);
    try {
      await f();
      if (!mounted) return;
      toast(context, okMsg);
      _done++;
      _items = _items!.sublist(1);
      setState(() {});
    } catch (e) {
      if (mounted) {
        toast(context, friendlyError(e), error: true);
        // Already decided: list refresh
        _load();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _name(Map? m) => m == null ? 'Unknown' : ((m['full_name'] ?? '').toString().trim().isNotEmpty ? m['full_name'].toString() : (m['username'] ?? '').toString());

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 96, child: Text(k, style: ts(11.5, w: FontWeight.w300, color: V.muted))),
          Expanded(child: Text(v, style: ts(12.5, w: FontWeight.w500))),
        ]),
      );

  Widget _btns(String yes, String no, VoidCallback onYes, VoidCallback onNo) => Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Row(children: [
          Expanded(child: PillButton(no, outline: true, height: 48, onPressed: _busy ? null : onNo)),
          const SizedBox(width: 12),
          Expanded(child: PillButton(yes, height: 48, loading: _busy, onPressed: _busy ? null : onYes)),
        ]),
      );

  Widget _card(Map<String, dynamic> it) {
    final id = it['id'].toString();
    switch (widget.kind) {
      case 'verifications':
        final u = it['u'] as Map?;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _kv('Member', _name(u)),
          _kv('City', (u?['city'] ?? '-').toString()),
          _kv('Sent', relTime(DateTime.parse(it['created_at'].toString()))),
          if (it['payment_id'] != null) _kv('Fee', 'Paid (check Payments)'),
          const SizedBox(height: 10),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final k in ['cnic_front_path', 'cnic_back_path', 'selfie_path'])
              if (it[k] != null) SignedImage('verification', it[k].toString(), size: 150),
          ]),
          const SizedBox(height: 6),
          Text('Check: face matches selfie, name matches profile, CNIC is readable. Do not save or share these images.', style: ts(10.5, w: FontWeight.w300, color: V.muted, h: 1.5)),
          _btns('APPROVE', 'REJECT', () => _run(() => AdminRepo().reviewVerification(id, true), 'Approved'), () async {
            final r = await askText(context, 'Reason for rejecting', 'Eg. selfie not clear');
            if (r != null) _run(() => AdminRepo().reviewVerification(id, false, reason: r), 'Rejected');
          }),
        ]);
      case 'payments':
        final u = it['u'] as Map?;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _kv('Member', _name(u)),
          _kv('For', (it['purpose'] ?? '').toString() + (it['plan_days'] != null ? ' (${it['plan_days']} days)' : '')),
          _kv('Amount', money(it['amount'] as num?)),
          _kv('Method', (it['method'] ?? '').toString()),
          _kv('TID', (it['tid'] ?? '').toString()),
          _kv('Sent', relTime(DateTime.parse(it['created_at'].toString()))),
          const SizedBox(height: 8),
          if (it['screenshot_path'] != null) SignedImage('payment-proofs', it['screenshot_path'].toString(), size: 220),
          const SizedBox(height: 6),
          Text('Match the amount and TID with your Easypaisa or JazzCash app before approving.', style: ts(10.5, w: FontWeight.w300, color: V.muted, h: 1.5)),
          _btns('APPROVE', 'REJECT', () => _run(() => AdminRepo().reviewPayment(id, true), 'Approved'), () async {
            final r = await askText(context, 'Reason for rejecting', 'Eg. amount does not match');
            if (r != null) _run(() => AdminRepo().reviewPayment(id, false, reason: r), 'Rejected');
          }),
        ]);
      case 'disputes':
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _kv('Reason', (it['reason'] ?? '').toString()),
          _kv('Reported by', _name(it['rep'] as Map?)),
          _kv('Against', _name(it['ag'] as Map?)),
          _kv('Sent', relTime(DateTime.parse(it['created_at'].toString()))),
          if ((it['description'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(it['description'].toString(), style: ts(12.5, w: FontWeight.w300, h: 1.6)),
          ],
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final p in (it['media'] as List)) SignedImage('rental-checks', p.toString(), size: 90)]),
          const SizedBox(height: 14),
          Text(it['replied_at'] == null ? 'No reply yet.' : 'Reply:', style: ts(11, w: FontWeight.w600, ls: 1, color: V.maroon)),
          if (it['replied_at'] != null) ...[
            const SizedBox(height: 4),
            Text((it['reply_text'] ?? '').toString(), style: ts(12.5, w: FontWeight.w300, h: 1.6)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [for (final p in (it['reply_media'] as List)) SignedImage('rental-checks', p.toString(), size: 90)]),
          ],
          const SizedBox(height: 8),
          // v15: agreement, handover photos aur chat ek screen par
          TextLink('VIEW ALL EVIDENCE', onTap: () => context.push('/admin/dispute/$id')),
          _btns('UPHOLD', 'DISMISS', () async {
            final r = await askText(context, 'Decision note (both people see it)', 'Explain your decision');
            if (r != null) _run(() => AdminRepo().resolveDispute(id, true, r), 'Upheld');
          }, () async {
            final r = await askText(context, 'Decision note (both people see it)', 'Explain your decision');
            if (r != null) _run(() => AdminRepo().resolveDispute(id, false, r), 'Dismissed');
          }),
        ]);
      default: // reports
        final type = it['target_type'].toString();
        final tid = it['target_id'].toString();
        final auto = it['reporter_id'].toString() == '00000000-0000-4000-8000-000000000001';
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _kv('Target', type),
          _kv('Reason', (it['reason'] ?? '').toString()),
          _kv('Reported by', auto ? 'Veloure (automatic flag)' : _name(it['rep'] as Map?)),
          _kv('Sent', relTime(DateTime.parse(it['created_at'].toString()))),
          if ((it['details'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(it['details'].toString(), style: ts(12.5, w: FontWeight.w300, h: 1.6)),
          ],
          const SizedBox(height: 8),
          TextLink(type == 'listing' ? 'VIEW LISTING' : 'VIEW PROFILE', onTap: () {
            if (type == 'listing') context.push('/listing/$tid');
            if (type == 'user') context.push('/user/$tid');
          }),
          _btns('UPHOLD', 'DISMISS', () async {
            final r = await askText(context, 'Note (optional)', 'Short note', required: false);
            if (r != null) _run(() => AdminRepo().resolveReport(id, true, note: r), 'Report upheld');
          }, () async {
            final r = await askText(context, 'Note (optional)', 'Short note', required: false);
            if (r != null) _run(() => AdminRepo().resolveReport(id, false, note: r), 'Report dismissed');
          }),
        ]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          ScreenTitle(_titles[widget.kind] ?? 'Queue'),
          Expanded(
            child: _err != null
                ? ErrorState(_err!, onRetry: _load)
                : items == null
                    ? Center(child: CircularProgressIndicator(color: V.maroon))
                    : items.isEmpty
                        ? EmptyState(_done > 0 ? 'All done. You reviewed $_done.' : 'Nothing waiting. Great job.', icon: VI.check, action: 'BACK', onAction: () => context.pop())
                        : ListView(padding: const EdgeInsets.fromLTRB(24, 4, 24, 40), children: [
                            Row(children: [
                              const StatusChip('Pending', 'pending'),
                              const Spacer(),
                              Text('${items.length} waiting', style: ts(11, w: FontWeight.w300, color: V.muted)),
                            ]),
                            const SizedBox(height: 16),
                            _card(items.first),
                          ]),
          ),
        ]),
      ),
    );
  }
}
