import 'package:flutter_test/flutter_test.dart';
import 'package:veloure/core/widgets/safety.dart';
import 'package:veloure/features/auth/signup_screen.dart' show passwordProblem;

void main() {
  group('chat scam warning (looksRisky)', () {
    test('flags advance payment and wallet words', () {
      expect(looksRisky('Pehle paise bhej do phir jora dungi'), isTrue);
      expect(looksRisky('Send advance on JazzCash please'), isTrue);
      expect(looksRisky('mera easypaisa number le lo'), isTrue);
      expect(looksRisky('share your OTP'), isTrue);
    });

    test('flags long account numbers', () {
      expect(looksRisky('account 1234 5678 9012 3456'), isTrue);
    });

    test('does not flag normal chat', () {
      expect(looksRisky('Is the dress still available for Saturday?'), isFalse);
      expect(looksRisky('Size medium hai?'), isFalse);
    });
  });

  group('password rule', () {
    test('needs 8 characters with letters and numbers', () {
      expect(passwordProblem('abc123'), isNotNull);
      expect(passwordProblem('abcdefgh'), isNotNull);
      expect(passwordProblem('12345678'), isNotNull);
      expect(passwordProblem('veloure2026'), isNull);
    });
  });
}
