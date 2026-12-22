import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:veloure/core/widgets/common.dart';

TextEditingValue _type(String old, String typed) {
  const f = ThousandsFormatter();
  return f.formatEditUpdate(
    TextEditingValue(text: old, selection: TextSelection.collapsed(offset: old.length)),
    TextEditingValue(text: typed, selection: TextSelection.collapsed(offset: typed.length)),
  );
}

void main() {
  test('commas lagte hain', () {
    expect(_type('300', '3000').text, '3,000');
    expect(_type('', '1250000').text, '1,250,000');
    expect(_type('', '600').text, '600');
  });

  test('letters, minus aur point nahi likhe jate', () {
    expect(_type('600', '600abc').text, '600');
    expect(_type('', '-50').text, '50');
    expect(_type('', '12.5').text, '125');
  });

  test('shuru ke zero hat jate hain', () {
    expect(_type('', '0500').text, '500');
    expect(_type('', '0').text, '');
  });

  test('7 digit se zyada nahi', () {
    expect(_type('9,999,999', '9,999,9999').text, '9,999,999');
  });

  test('cursor beech me sahi jagah rehta hai', () {
    const f = ThousandsFormatter();
    // "3,000" me "3" ke baad "5" likha -> "35,000", cursor "5" ke baad
    final r = f.formatEditUpdate(
      const TextEditingValue(text: '3,000', selection: TextSelection.collapsed(offset: 1)),
      const TextEditingValue(text: '35,000', selection: TextSelection.collapsed(offset: 2)),
    );
    expect(r.text, '35,000');
    expect(r.selection.baseOffset, 2);
  });

  test('parseMoney aur moneyText', () {
    expect(parseMoney('3,000'), 3000);
    expect(parseMoney(''), null);
    expect(parseMoney('Rs 1,200'), 1200);
    expect(moneyText(2500), '2,500');
    expect(moneyText(null), '');
  });
}
