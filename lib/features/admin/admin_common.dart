import 'package:flutter/material.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../data/v4.dart';

Future<String?> askText(BuildContext context, String title, String hint, {bool required = true}) async {
  final c = TextEditingController();
  final r = await showDialog<String>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(title, style: ts(15, w: FontWeight.w600)),
      content: TextField(controller: c, maxLines: 3, autofocus: true, decoration: InputDecoration(hintText: hint)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: Text('CANCEL', style: ts(11, w: FontWeight.w600, color: V.muted, ls: 1.5))),
        TextButton(
            onPressed: () {
              if (required && c.text.trim().isEmpty) return;
              Navigator.pop(d, c.text.trim());
            },
            child: Text('OK', style: ts(11, w: FontWeight.w600, color: V.maroon, ls: 1.5))),
      ],
    ),
  );
  return r;
}

/// Private bucket ki image: signed url banao aur tap par bada dikhao.
class SignedImage extends StatefulWidget {
  final String bucket;
  final String path;
  final double size;
  const SignedImage(this.bucket, this.path, {super.key, this.size = 110});
  @override
  State<SignedImage> createState() => _SignedImageState();
}

class _SignedImageState extends State<SignedImage> {
  String? _url;
  bool _fail = false;
  @override
  void initState() {
    super.initState();
    MoneyRepo().signed(widget.bucket, widget.path).then((u) {
      if (mounted) setState(() => _url = u);
    }).catchError((_) {
      if (mounted) setState(() => _fail = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final box = widget.size;
    if (_fail) return Container(width: box, height: box, color: V.fill, child: Icon(VI.warning, color: V.muted));
    if (_url == null) return Skeleton(width: box, height: box, radius: 12);
    return GestureDetector(
      onTap: () => showDialog(
        context: context,
        builder: (d) => Dialog(
          insetPadding: const EdgeInsets.all(12),
          child: InteractiveViewer(child: Image.network(_url!, fit: BoxFit.contain)),
        ),
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(12), child: NetImage(_url, width: box, height: box)),
    );
  }
}

class AdminRow extends StatelessWidget {
  final String title;
  final String? sub;
  final Widget? trailing;
  final VoidCallback? onTap;
  const AdminRow(this.title, {super.key, this.sub, this.trailing, this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: ts(13, w: FontWeight.w500)),
                if (sub != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(sub!, style: ts(11, w: FontWeight.w300, color: V.muted))),
              ]),
            ),
            if (trailing != null) trailing!,
          ]),
        ),
      );
}
