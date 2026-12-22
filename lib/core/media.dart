import 'dart:typed_data';
import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

class Picked {
  final Uint8List bytes;
  final String ext;

  /// Photo ka "look-alike" hash (8x8 average hash). Re-save / compress hone par bhi
  /// wahi rehta hai, isliye doosre account ki chori ki hui photo pakadne me kaam aata hai.
  final String? hash;
  Picked(this.bytes, this.ext, [this.hash]);
}

String _ext(String name, String fallback) {
  final i = name.lastIndexOf('.');
  if (i < 0 || i == name.length - 1) return fallback;
  var e = name.substring(i + 1).toLowerCase();
  if (e == 'jpeg') e = 'jpg';
  return e.length > 5 ? fallback : e;
}

/// Upload ke liye sahi content type (image/jpg asli MIME type nahi hai).
String mimeFor(String ext, {bool video = false}) {
  final e = ext.toLowerCase();
  if (video) {
    const v = {
      'mp4': 'video/mp4',
      'm4v': 'video/mp4',
      'mov': 'video/quicktime',
      'webm': 'video/webm',
      '3gp': 'video/3gpp',
      'mkv': 'video/x-matroska',
    };
    return v[e] ?? 'video/mp4';
  }
  if (e == 'jpg' || e == 'jpeg') return 'image/jpeg';
  return 'image/$e';
}

class _Clean {
  final Uint8List bytes;
  final String hash;
  _Clean(this.bytes, this.hash);
}

/// Background isolate me chalta hai:
/// 1. Phone ki photo me chhupi EXIF info (GPS location = ghar ka pata, phone model, time) hata deta hai
/// 2. Rotation photo me hi "bake" kar deta hai taake EXIF hatne ke baad photo ulti na dikhe
/// 3. 8x8 average hash banata hai (duplicate / chori ki photo check ke liye)
_Clean? _cleanJob(Uint8List input) {
  final decoded = img.decodeImage(input);
  if (decoded == null) return null;
  final out = img.bakeOrientation(decoded);
  out.exif = img.ExifData(); // saari EXIF (GPS samet) khatam
  final jpg = Uint8List.fromList(img.encodeJpg(out, quality: 82));

  final small = img.copyResize(out, width: 8, height: 8, interpolation: img.Interpolation.average);
  final lum = <double>[];
  for (final p in small) {
    lum.add((0.299 * p.r + 0.587 * p.g + 0.114 * p.b).toDouble());
  }
  final avg = lum.fold<double>(0, (a, b) => a + b) / lum.length;
  final bits = StringBuffer();
  for (final l in lum) {
    bits.write(l >= avg ? '1' : '0');
  }
  final hex = BigInt.parse(bits.toString(), radix: 2).toRadixString(16).padLeft(16, '0');
  return _Clean(jpg, 'a:$hex');
}

/// Har photo upload se pehle yahan se guzarti hai (listing, chat, avatar, proof, CNIC).
const int _maxImageInputBytes = 20 * 1024 * 1024;

/// Fail closed: an image that cannot be decoded and re-encoded is never uploaded.
/// This is important because passing the original through could retain GPS/EXIF data.
Future<Picked> cleanPicked(Uint8List bytes, String ext) async {
  if (bytes.isEmpty) {
    throw const FormatException('The selected image is empty. Please choose another image.');
  }
  if (bytes.length > _maxImageInputBytes) {
    throw const FormatException('Image is too large to process safely (max 20 MB). Please choose a smaller image.');
  }

  try {
    final c = await compute(_cleanJob, bytes);
    if (c == null || c.bytes.isEmpty || !c.hash.startsWith('a:')) {
      throw const FormatException('This image format could not be processed safely. Please choose a JPG or PNG image.');
    }
    return Picked(c.bytes, 'jpg', c.hash);
  } on FormatException {
    rethrow;
  } catch (_) {
    // Never upload the original as a fallback: it may contain location and device metadata.
    throw const FormatException('We could not remove hidden photo information. Please try another JPG or PNG image.');
  }
}

/// v16: thumbnail ki chaudai (cards, grid, chat). Full photo 1280px rehti hai (listing detail).
const int kThumbWidth = 300;

/// Thumbnail banao: ~300px chaudi JPEG, aspect ratio wahi, koi EXIF / GPS nahi.
/// Pehle se saaf (cleanPicked) ki hui photo par chalta hai. Null = decode na ho saka.
Uint8List? thumbnailJob(Uint8List input) {
  img.Image? decoded;
  try {
    decoded = img.decodeImage(input);
  } catch (_) {
    return null; // toota hua data: thumbnail nahi, card full photo dikhayega
  }
  if (decoded == null) return null;
  final src = img.bakeOrientation(decoded);
  final small = src.width > kThumbWidth
      ? img.copyResize(src, width: kThumbWidth, interpolation: img.Interpolation.average)
      : img.Image.from(src);
  small.exif = img.ExifData(); // thumbnail me bhi koi location / device info nahi
  return Uint8List.fromList(img.encodeJpg(small, quality: 75));
}

/// Background isolate me thumbnail. Fail ho to null (tab card full photo dikhata hai).
Future<Uint8List?> makeThumbnail(Uint8List bytes) async {
  try {
    final t = await compute(thumbnailJob, bytes);
    return (t == null || t.isEmpty) ? null : t;
  } catch (_) {
    return null;
  }
}

final _picker = ImagePicker();

Future<Picked?> pickImage(ImageSource src, {double maxWidth = 1280, CameraDevice cam = CameraDevice.rear}) async {
  final f = await _picker.pickImage(source: src, maxWidth: maxWidth, imageQuality: 72, preferredCameraDevice: cam);
  if (f == null) return null;
  return cleanPicked(await f.readAsBytes(), _ext(f.name, 'jpg'));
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
    out.add(await cleanPicked(await f.readAsBytes(), _ext(f.name, 'jpg')));
  }
  return out;
}

/// Note: video ki location (GPS) app se nahi hatti. Camera app me "location tag" OFF rakhna behtar hai.
Future<Picked?> pickVideo(ImageSource src, {CameraDevice cam = CameraDevice.rear}) async {
  final f = await _picker.pickVideo(source: src, maxDuration: const Duration(seconds: 20), preferredCameraDevice: cam);
  if (f == null) return null;
  final size = await f.length();
  if (size > 15 * 1024 * 1024) throw Exception('Video is too large (max 15 MB). Record a shorter clip.');
  return Picked(await f.readAsBytes(), _ext(f.name, 'mp4'));
}
