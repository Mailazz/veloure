import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';

/// Category ke hisaab se approximate size chart. Sirf rehnumai ke liye.
Future<void> showSizeGuide(BuildContext context, String? category) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => _SizeGuide(category),
  );
}

class _SizeGuide extends StatelessWidget {
  final String? category;
  const _SizeGuide(this.category);

  static const _women = [
    ['XS', '32', '25', '35'],
    ['S', '34', '27', '37'],
    ['M', '36', '29', '39'],
    ['L', '38', '31', '41'],
    ['XL', '40', '33', '43'],
    ['XXL', '42', '35', '45'],
  ];
  static const _men = [
    ['S', '36', '30'],
    ['M', '38', '32'],
    ['L', '40', '34'],
    ['XL', '42', '36'],
    ['XXL', '44', '38'],
  ];
  static const _shoes = [
    ['36', '3.5', '22.5'],
    ['37', '4', '23'],
    ['38', '5', '24'],
    ['39', '6', '24.5'],
    ['40', '6.5', '25.5'],
    ['41', '7.5', '26'],
    ['42', '8', '26.5'],
    ['43', '9', '27.5'],
    ['44', '10', '28.5'],
  ];
  static const _kids = [
    ['0-6M', 'up to 68'],
    ['6-12M', '68 - 80'],
    ['1-2Y', '80 - 92'],
    ['2-3Y', '92 - 98'],
    ['3-4Y', '98 - 104'],
    ['5-6Y', '110 - 116'],
    ['7-8Y', '122 - 128'],
    ['9-10Y', '134 - 140'],
    ['11-12Y', '146 - 152'],
  ];

  Widget _table(List<String> head, List<List<String>> rows) {
    TableRow row(List<String> c, {bool header = false}) => TableRow(
          decoration: BoxDecoration(
            border: const Border(bottom: BorderSide(color: V.divider)),
            color: header ? V.fill : null,
          ),
          children: [
            for (final t in c)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
                child: Text(t,
                    textAlign: TextAlign.center,
                    style: ts(header ? 10.5 : 12, w: header ? FontWeight.w600 : FontWeight.w400, ls: header ? 1 : 0, color: header ? V.maroon : V.ink)),
              ),
          ],
        );
    return Table(children: [row(head, header: true), for (final r in rows) row(r)]);
  }

  @override
  Widget build(BuildContext context) {
    late final String title;
    late final String note;
    late final Widget table;
    switch (category) {
      case 'men':
        title = "Men's size guide";
        note = 'Body measurements in inches (chest and waist).';
        table = _table(['SIZE', 'CHEST', 'WAIST'], _men);
        break;
      case 'footwear_men':
      case 'footwear_women':
        title = 'Shoe size guide';
        note = 'EU size, UK size and foot length in cm.';
        table = _table(['EU', 'UK', 'FOOT (CM)'], _shoes);
        break;
      case 'kids':
        title = 'Kids size guide';
        note = 'Approximate height in cm.';
        table = _table(['AGE', 'HEIGHT (CM)'], _kids);
        break;
      default:
        title = "Women's size guide";
        note = 'Body measurements in inches (bust, waist and hip).';
        table = _table(['SIZE', 'BUST', 'WAIST', 'HIP'], _women);
    }
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(
            child: Container(width: 40, height: 4, decoration: BoxDecoration(color: V.chipBorder, borderRadius: BorderRadius.circular(2))),
          ),
          const SizedBox(height: 16),
          Text(title.toUpperCase(), style: ts(13, w: FontWeight.w600, ls: 3, color: V.maroon)),
          const SizedBox(height: 6),
          Text(note, style: ts(11.5, w: FontWeight.w300, color: V.muted)),
          const SizedBox(height: 14),
          table,
          const SizedBox(height: 14),
          Text(
              'These are approximate. Every brand fits a little differently, so check the owner\'s measurements on the listing or ask in chat before you book.',
              style: ts(11, w: FontWeight.w300, color: V.muted, h: 1.5)),
        ]),
      ),
    );
  }
}
