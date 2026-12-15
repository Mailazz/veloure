import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';

class Picked {
  final Uint8List bytes;
  final String ext;
  Picked(this.bytes, this.ext);
}

String _ext(String name, String fallback) {
  final i = name.lastIndexOf('.');
  if (i < 0 || i == name.length - 1) return fallback;
  var e = name.substring(i + 1).toLowerCase();
  if (e == 'jpeg') e = 'jpg';
  return e.length > 5 ? fallback : e;
}

final _picker = ImagePicker();

Future<Picked?> pickImage(ImageSource src, {double maxWidth = 1280, CameraDevice cam = CameraDevice.rear}) async {
  final f = await _picker.pickImage(source: src, maxWidth: maxWidth, imageQuality: 72, preferredCameraDevice: cam);
  if (f == null) return null;
  return Picked(await f.readAsBytes(), _ext(f.name, 'jpg'));
}

Future<List<Picked>> pickImages({double maxWidth = 1280, int limit = 8}) async {
  if (limit <= 1) {
    // pickMultiImage ko limit >= 2 chahiye
    final one = await pickImage(ImageSource.gallery, maxWidth: maxWidth);
    return one == null ? [] : [one];
  }
  final all = await _picker.pickMultiImage(maxWidth: maxWidth, imageQuality: 72);
  final files = all.take(limit).toList();
  final out = <Picked>[];
  for (final f in files) {
    out.add(Picked(await f.readAsBytes(), _ext(f.name, 'jpg')));
  }
  return out;
}

Future<Picked?> pickVideo(ImageSource src, {CameraDevice cam = CameraDevice.rear}) async {
  final f = await _picker.pickVideo(source: src, maxDuration: const Duration(seconds: 20), preferredCameraDevice: cam);
  if (f == null) return null;
  final size = await f.length();
  if (size > 15 * 1024 * 1024) throw Exception('Video is too large (max 15 MB). Record a shorter clip.');
  return Picked(await f.readAsBytes(), _ext(f.name, 'mp4'));
}
