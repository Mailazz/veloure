import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/media.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/status.dart';
import '../../data/repos.dart';
import '../../data/v4.dart';

const kProblemReasons = [
  'Item not as described',
  'Item not returned',
  'Damaged item',
  'No-show / no handover',
  'Payment problem',
  'Other',
];

/// Report a problem: reason + details + photos. 3 chhote steps ek screen par.
class ReportProblemScreen extends StatefulWidget {
  final String requestId;
  const ReportProblemScreen({super.key, required this.requestId});
  @override
  State<ReportProblemScreen> createState() => _ReportProblemScreenState();
}

class _ReportProblemScreenState extends State<ReportProblemScreen> {
  String? _reason;
  final _desc = TextEditingController();
  final List<Picked> _media = [];
  bool _busy = false;

  @override
  void dispose() {
    _desc.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    try {
      final l = await pickImages(limit: 6 - _media.length);
      if (l.isNotEmpty && mounted) setState(() => _media.addAll(l.take(6 - _media.length)));
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    }
  }

  Future<void> _send() async {
    if (_reason == null) {
      toast(context, 'Please choose a reason.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await MoneyRepo().reportProblem(widget.requestId, _reason!, _desc.text, [for (final m in _media) (m.bytes, m.ext)]);
      if (!mounted) return;
      toast(context, 'Report sent. We will review it.');
      context.pushReplacement('/submissions');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const ScreenTitle('Report a problem'),
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 40), children: [
              const InfoCard('The other person gets 48 hours to reply. Veloure reviews both sides and keeps a record. We do not handle money between you.', title: 'How it works'),
              const Heading('What went wrong?', padding: EdgeInsets.fromLTRB(0, 22, 0, 10)),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final r in kProblemReasons) VChip(r, selected: _reason == r, onTap: () => setState(() => _reason = r)),
              ]),
              const Heading('Tell us more', padding: EdgeInsets.fromLTRB(0, 22, 0, 10)),
              VField(controller: _desc, hint: 'What happened? (optional)', maxLines: 5, minLines: 4, maxLength: 800, radius: 18),
              const Heading('Add photos', padding: EdgeInsets.fromLTRB(0, 18, 0, 10)),
              SizedBox(
                height: 84,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (var i = 0; i < _media.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Stack(children: [
                        ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.memory(Uint8List.fromList(_media[i].bytes), width: 84, height: 84, fit: BoxFit.cover)),
                        Positioned(
                          right: 2,
                          top: 2,
                          child: GestureDetector(
                            onTap: () => setState(() => _media.removeAt(i)),
                            child: const CircleAvatar(radius: 11, backgroundColor: Colors.black54, child: Icon(VI.close, size: 13, color: Colors.white)),
                          ),
                        ),
                      ]),
                    ),
                  if (_media.length < 6)
                    GestureDetector(
                      onTap: _add,
                      child: Container(
                        width: 84,
                        height: 84,
                        decoration: BoxDecoration(color: V.fill, borderRadius: BorderRadius.circular(14)),
                        child: Icon(VI.plus, color: V.maroon),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 28),
              PillButton('SEND REPORT', loading: _busy, onPressed: _send),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Ek dispute dekho / jawab do.
class DisputeScreen extends StatefulWidget {
  final String id;
  const DisputeScreen({super.key, required this.id});
  @override
  State<DisputeScreen> createState() => _DisputeScreenState();
}

class _DisputeScreenState extends State<DisputeScreen> {
  Map<String, dynamic>? _d;
  String? _err;
  final _reply = TextEditingController();
  final List<Picked> _media = [];
  bool _busy = false;
  final Map<String, String> _urls = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = await MoneyRepo().dispute(widget.id);
      if (d == null) throw Exception('Report not found.');
      final all = <String>[...((d['media'] as List?) ?? []).map((e) => e.toString()), ...((d['reply_media'] as List?) ?? []).map((e) => e.toString())];
      for (final p in all) {
        try {
          _urls[p] = await MoneyRepo().signed('rental-checks', p);
        } catch (_) {}
      }
      if (mounted) setState(() => _d = d);
    } catch (e) {
      if (mounted) setState(() => _err = friendlyError(e));
    }
  }

  Future<void> _send() async {
    if (_reply.text.trim().isEmpty && _media.isEmpty) {
      toast(context, 'Write a reply or add a photo.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await MoneyRepo().replyDispute(widget.id, _reply.text, _d!['rent_request_id'].toString(), [for (final m in _media) (m.bytes, m.ext)]);
      _reply.clear();
      _media.clear();
      toast(context, 'Reply sent.');
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _thumbs(List<dynamic> paths) => paths.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in paths)
              if (_urls[p.toString()] != null) ClipRRect(borderRadius: BorderRadius.circular(12), child: NetImage(_urls[p.toString()]!, width: 80, height: 80)),
          ]),
        );

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const ScreenTitle('Problem report'),
          Expanded(
            child: _err != null
                ? ErrorState(_err!, onRetry: _load)
                : d == null
                    ? Center(child: CircularProgressIndicator(color: V.maroon))
                    : Builder(builder: (context) {
                        final me = myId;
                        final against = d['against_id'].toString() == me;
                        final open = d['status'] == 'open';
                        final created = DateTime.tryParse(d['created_at'].toString()) ?? DateTime.now();
                        final canReply = against && open && d['replied_at'] == null && DateTime.now().difference(created).inHours < 48;
                        return ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 40), children: [
                          Row(children: [
                            Expanded(child: Text(d['reason'].toString(), style: ts(16, w: FontWeight.w500))),
                            StatusChip(open ? 'Open' : (d['status'] == 'resolved' ? 'Resolved' : 'Closed'), open ? 'pending' : (d['status'] == 'resolved' ? 'approved' : 'dismissed')),
                          ]),
                          const SizedBox(height: 6),
                          Text(against ? 'Reported about you ${relTime(created)}' : 'You reported this ${relTime(created)}', style: ts(11, w: FontWeight.w300, color: V.muted)),
                          if ((d['description'] ?? '').toString().isNotEmpty) ...[
                            const Heading('Details', padding: EdgeInsets.fromLTRB(0, 20, 0, 8)),
                            Text(d['description'].toString(), style: ts(12.5, w: FontWeight.w300, h: 1.6)),
                          ],
                          _thumbs((d['media'] as List?) ?? []),
                          if (d['replied_at'] != null) ...[
                            const Heading('Reply', padding: EdgeInsets.fromLTRB(0, 20, 0, 8)),
                            Text((d['reply_text'] ?? '').toString(), style: ts(12.5, w: FontWeight.w300, h: 1.6)),
                            _thumbs((d['reply_media'] as List?) ?? []),
                          ],
                          if ((d['resolution_note'] ?? '').toString().isNotEmpty) ...[
                            const SizedBox(height: 18),
                            InfoCard(d['resolution_note'].toString(), title: 'Veloure decision', icon: VI.shield),
                          ],
                          if (canReply) ...[
                            const Heading('Your reply', padding: EdgeInsets.fromLTRB(0, 24, 0, 8)),
                            VField(controller: _reply, hint: 'Tell your side', maxLines: 5, minLines: 4, maxLength: 800, radius: 18),
                            const SizedBox(height: 10),
                            Wrap(spacing: 8, runSpacing: 8, children: [
                              for (var i = 0; i < _media.length; i++)
                                GestureDetector(
                                  onTap: () => setState(() => _media.removeAt(i)),
                                  child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(Uint8List.fromList(_media[i].bytes), width: 64, height: 64, fit: BoxFit.cover)),
                                ),
                              if (_media.length < 6)
                                GestureDetector(
                                  onTap: () async {
                                    final l = await pickImages(limit: 6 - _media.length);
                                    if (mounted) setState(() => _media.addAll(l.take(6 - _media.length)));
                                  },
                                  child: Container(width: 64, height: 64, decoration: BoxDecoration(color: V.fill, borderRadius: BorderRadius.circular(12)), child: Icon(VI.plus, color: V.maroon)),
                                ),
                            ]),
                            const SizedBox(height: 18),
                            PillButton('SEND REPLY', loading: _busy, onPressed: _send),
                          ] else if (against && open && d['replied_at'] == null) ...[
                            const SizedBox(height: 18),
                            const InfoCard('The 48 hour reply time has passed. Veloure will review with the information we have.', icon: VI.clock),
                          ],
                        ]);
                      }),
          ),
        ]),
      ),
    );
  }
}
