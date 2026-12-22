import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:veloure/core/media.dart';

Uint8List _jpg(int w, int h) => Uint8List.fromList(img.encodeJpg(img.Image(width: w, height: h)));

void main() {
  group('thumbnail (v16)', () {
    test('big photo becomes 300px wide and keeps its shape', () {
      final t = thumbnailJob(_jpg(1280, 960));
      expect(t, isNotNull);
      final d = img.decodeJpg(t!)!;
      expect(d.width, kThumbWidth);
      expect(d.height, 225); // 1280x960 = 4:3, 300x225
    });

    test('small photo is not made bigger', () {
      final d = img.decodeJpg(thumbnailJob(_jpg(200, 150))!)!;
      expect(d.width, 200);
      expect(d.height, 150);
    });

    test('thumbnail has no EXIF (no GPS / device info)', () {
      final d = img.decodeJpg(thumbnailJob(_jpg(1280, 960))!)!;
      expect(d.exif.isEmpty, isTrue);
    });

    test('broken bytes give null, not a crash', () {
      expect(thumbnailJob(Uint8List.fromList([1, 2, 3, 4])), isNull);
    });
  });
}
