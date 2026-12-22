import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/media.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../data/repos.dart';

/// Gol photo + camera badge. Tap -> Camera / Gallery / Remove.
/// Pick hote hi turant upload hota hai (avatars bucket) aur onChanged(url) chalta hai.
class AvatarPicker extends StatefulWidget {
  final String? url;
  final String name;
  final double size;
  final ValueChanged<String?> onChanged;
  const AvatarPicker({super.key, required this.url, required this.name, required this.onChanged, this.size = 104});
  @override
  State<AvatarPicker> createState() => _AvatarPickerState();
}

class _AvatarPickerState extends State<AvatarPicker> {
  bool _busy = false;
  Uint8List? _preview;

  Future<void> _choose() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 10),
          _tile(c, VI.camera, 'Take a photo', 'camera'),
          _tile(c, VI.image, 'Choose from gallery', 'gallery'),
          if ((widget.url ?? '').isNotEmpty) _tile(c, VI.trash, 'Remove photo', 'remove'),
          const SizedBox(height: 10),
        ]),
      ),
    );
    if (action == null) return;
    setState(() => _busy = true);
    try {
      if (action == 'remove') {
        await ProfileRepo().removeAvatar();
        setState(() => _preview = null);
        widget.onChanged(null);
      } else {
        final p = await pickImage(action == 'camera' ? ImageSource.camera : ImageSource.gallery, maxWidth: 900);
        if (p == null) {
          setState(() => _busy = false);
          return;
        }
        setState(() => _preview = p.bytes);
        final url = await ProfileRepo().uploadAvatar(p.bytes, p.ext);
        widget.onChanged(url);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _preview = null);
        toast(context, friendlyError(e), error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _tile(BuildContext c, IconData i, String t, String v) => ListTile(
        leading: Icon(i, color: V.maroon),
        title: Text(t, style: ts(13.5, w: FontWeight.w400)),
        onTap: () => Navigator.pop(c, v),
      );

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return GestureDetector(
      onTap: _busy ? null : _choose,
      child: SizedBox(
        width: s + 8,
        height: s + 8,
        child: Stack(
          children: [
            Positioned.fill(
              child: Center(
                child: _preview != null
                    ? ClipOval(child: Image.memory(_preview!, width: s, height: s, fit: BoxFit.cover))
                    : Avatar(url: widget.url, name: widget.name, size: s),
              ),
            ),
            if (_busy)
              Positioned.fill(
                child: Center(
                  child: Container(
                    width: s,
                    height: s,
                    decoration: BoxDecoration(color: Colors.black.withOpacity(0.35), shape: BoxShape.circle),
                    child: const Center(
                        child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))),
                  ),
                ),
              ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                    color: V.brand,
                    shape: BoxShape.circle,
                    border: Border.all(color: V.bg, width: 2.5)),
                child: const Icon(VI.camera, size: 17, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
