import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/media.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../data/repos.dart';
import '../../data/v4.dart';
import '../listing/video_player_page.dart';

bool _isVideoPath(String p) {
  final e = p.split('.').last.toLowerCase();
  return const {'mp4', 'mov', 'webm', '3gp', 'm4v', 'mkv'}.contains(e);
}

class _Proof {
  final String checkId;
  final String path;
  final String addedBy;
  _Proof(this.checkId, this.path, this.addedBy);
  bool get isVideo => _isVideoPath(path);
}

/// Rent request card ke neeche: Before / Received / After proof (photos + video).
/// Owner aur renter DONO add kar sakte hain. Sirf jisne upload kiya wahi apna proof hata sakta hai.
class RentalChecksSection extends StatefulWidget {
  final String requestId;
  final String status; // accepted | on_rent | returned
  final String ownerId;
  const RentalChecksSection({super.key, required this.requestId, required this.status, required this.ownerId});
  @override
  State<RentalChecksSection> createState() => _RentalChecksSectionState();
}

class _RentalChecksSectionState extends State<RentalChecksSection> {
  List<Map<String, dynamic>> _checks = [];
  final Map<String, String> _urls = {};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant RentalChecksSection old) {
    super.didUpdateWidget(old);
    if (old.status != widget.status) _load();
  }

  Future<void> _load() async {
    try {
      final c = await MoneyRepo().rentalChecks(widget.requestId);
      for (final ch in c) {
        for (final p in (ch['photos'] as List)) {
          final k = p.toString();
          if (!_urls.containsKey(k)) {
            try {
              _urls[k] = await MoneyRepo().signed('rental-checks', k);
            } catch (_) {}
          }
        }
      }
      if (mounted) setState(() => _checks = c);
    } catch (_) {}
  }

  /// Photo / video kaise add karni hai
  Future<void> _add(String type) async {
    final a = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 8),
          ListTile(leading: const Icon(VI.camera, color: V.maroon), title: Text('Take a photo', style: ts(13.5)), onTap: () => Navigator.pop(c, 'cam')),
          ListTile(leading: const Icon(VI.video, color: V.maroon), title: Text('Record a video', style: ts(13.5)), onTap: () => Navigator.pop(c, 'vid')),
          ListTile(leading: const Icon(VI.image, color: V.maroon), title: Text('Choose photos from gallery', style: ts(13.5)), onTap: () => Navigator.pop(c, 'gal')),
          ListTile(leading: const Icon(VI.video, color: V.maroon), title: Text('Choose a video from gallery', style: ts(13.5)), onTap: () => Navigator.pop(c, 'galvid')),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (a == null) return;
    setState(() => _busy = true);
    try {
      final items = <(Uint8List, String)>[];
      if (a == 'cam') {
        final p = await pickImage(ImageSource.camera);
        if (p != null) items.add((p.bytes, p.ext));
      } else if (a == 'gal') {
        for (final p in await pickImages(limit: 8)) {
          items.add((p.bytes, p.ext));
        }
      } else {
        final p = await pickVideo(a == 'vid' ? ImageSource.camera : ImageSource.gallery);
        if (p != null) items.add((p.bytes, p.ext));
      }
      if (items.isEmpty) return;
      await MoneyRepo().addRentalCheck(widget.requestId, type, [for (final i in items.take(8)) (i.$1, i.$2)]);
      if (mounted) toast(context, 'Added.');
      await _load();
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(_Proof p) async {
    final ok = await confirmDialog(context,
        title: 'Remove this?',
        message: 'Only you can remove what you added. The other person will no longer see it.',
        yes: 'REMOVE');
    if (!ok) return;
    setState(() => _busy = true);
    try {
      await MoneyRepo().removeRentalMedia(p.checkId, p.path);
      _urls.remove(p.path);
      await _load();
      if (mounted) toast(context, 'Removed.');
    } catch (e) {
      if (mounted) toast(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _view(_Proof p) {
    final u = _urls[p.path];
    if (u == null) return;
    if (p.isVideo) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => VideoPlayerPage(url: u)));
    } else {
      Navigator.push(context, MaterialPageRoute(builder: (_) => _PhotoViewer(url: u)));
    }
  }

  Widget _thumb(_Proof p) {
    final u = _urls[p.path];
    final mine = p.addedBy == myId;
    final who = p.addedBy == widget.ownerId ? 'OWNER' : 'RENTER';
    return Column(mainAxisSize: MainAxisSize.min, children: [
      GestureDetector(
        onTap: () => _view(p),
        child: Stack(clipBehavior: Clip.none, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 62,
              height: 62,
              child: p.isVideo || u == null
                  ? Container(color: p.isVideo ? Colors.black : V.pinkCard, child: Icon(p.isVideo ? VI.play : VI.image, color: p.isVideo ? Colors.white : V.chipBorder, size: 24))
                  : NetImage(u),
            ),
          ),
          if (mine)
            Positioned(
              right: -5,
              top: -5,
              child: GestureDetector(
                onTap: _busy ? null : () => _remove(p),
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(color: V.maroon, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.5)),
                  child: const Icon(VI.close, size: 12, color: Colors.white),
                ),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 3),
      Text(mine ? 'YOU' : who, style: ts(7, w: FontWeight.w600, ls: 1, color: V.muted)),
    ]);
  }

  Widget _group(String type, String title, String hint, bool canAdd) {
    final proofs = <_Proof>[];
    for (final c in _checks.where((c) => c['type'] == type)) {
      for (final p in (c['photos'] as List)) {
        proofs.add(_Proof(c['id'].toString(), p.toString(), c['added_by'].toString()));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title.toUpperCase(), style: ts(10, w: FontWeight.w600, ls: 1.5, color: V.maroon)),
      const SizedBox(height: 2),
      Text(hint, style: ts(10, w: FontWeight.w300, color: V.muted, h: 1.4)),
      const SizedBox(height: 8),
      if (proofs.isEmpty)
        Text('Nothing added yet', style: ts(11, w: FontWeight.w300, color: V.muted))
      else
        Wrap(spacing: 10, runSpacing: 10, children: [for (final p in proofs) _thumb(p)]),
      if (canAdd)
        TextButton(
          onPressed: _busy ? null : () => _add(type),
          style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 34)),
          child: Text('+ ADD PHOTOS OR VIDEO', style: ts(10.5, w: FontWeight.w600, ls: 1.2, color: V.maroon)),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.status;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: V.divider)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(VI.camera, size: 16, color: V.maroon),
          const SizedBox(width: 8),
          Expanded(child: Text('Condition proof', style: ts(12, w: FontWeight.w500))),
          if (_busy) const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 1.5, color: V.maroon)),
        ]),
        const SizedBox(height: 4),
        Text('Both of you can add photos or videos. You can only remove what you added. This protects both of you.',
            style: ts(10.5, w: FontWeight.w300, color: V.muted, h: 1.5)),
        const SizedBox(height: 12),
        _group('before', 'Before handover', 'Owner: show the item before it goes out.', st != 'returned'),
        const SizedBox(height: 12),
        _group('received', 'Received', 'Renter: record an unboxing video when you receive it (very useful for courier).', st != 'accepted'),
        const SizedBox(height: 12),
        _group('after', 'After return', 'Show the condition when it comes back.', st != 'accepted'),
        const Divider(height: 22, color: V.divider),
        GestureDetector(
          onTap: () => context.push('/problem/${widget.requestId}'),
          child: Row(children: [
            const Icon(VI.flag, size: 15, color: V.muted),
            const SizedBox(width: 8),
            Text('Report a problem', style: ts(11.5, w: FontWeight.w400, color: V.muted)),
          ]),
        ),
      ]),
    );
  }
}

class _PhotoViewer extends StatelessWidget {
  final String url;
  const _PhotoViewer({required this.url});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, elevation: 0),
        body: Center(child: InteractiveViewer(child: Image.network(url, fit: BoxFit.contain))),
      );
}
