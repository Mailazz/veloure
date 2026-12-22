import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:veloure/core/media.dart';

void main() {
  group('cleanPicked privacy guarantees', () {
    test('rejects empty image bytes', () async {
      await expectLater(
        cleanPicked(Uint8List(0), 'jpg'),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects undecodable image bytes instead of returning originals', () async {
      final invalid = Uint8List.fromList(<int>[0, 1, 2, 3, 4, 5, 6]);
      await expectLater(
        cleanPicked(invalid, 'jpg'),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects image input larger than the processing limit', () async {
      final oversized = Uint8List(20 * 1024 * 1024 + 1);
      await expectLater(
        cleanPicked(oversized, 'jpg'),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
