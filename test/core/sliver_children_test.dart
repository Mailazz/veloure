import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

/// CustomScrollView(slivers: [...]) me har cheez Sliver honi chahiye.
/// Ghalti se Heading / Padding / Text daal diya to screen laal ho jati hai
/// ("RenderViewport expected a child of type RenderSliver"). Yeh test har file check karta hai.
List<String> _topLevelItems(String s, int start) {
  final items = <String>[];
  var depth = 1, i = start, cur = start;
  while (i < s.length && depth > 0) {
    final ch = s[i];
    if ('([{'.contains(ch)) {
      depth++;
    } else if (')]}'.contains(ch)) {
      depth--;
      if (depth == 0) items.add(s.substring(cur, i));
    } else if (ch == ',' && depth == 1) {
      items.add(s.substring(cur, i));
      cur = i + 1;
    }
    i++;
  }
  return items;
}

void main() {
  test('every child of slivers: [...] is a Sliver widget', () {
    final bad = <String>[];
    final prefix = RegExp(r'^(if\s*\(.*?\)\s*|for\s*\(.*?\)\s*|else\s*|const\s+|\.\.\.\[?)+', dotAll: true);
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      // poori line wale comments hata do (un me comma bhi ho sakta hai)
      final s = f.readAsStringSync().replaceAll(RegExp(r'^\s*//.*$', multiLine: true), '');
      for (final m in RegExp(r'slivers:\s*\[').allMatches(s)) {
        for (final raw in _topLevelItems(s, m.end)) {
          var t = raw.trim();
          if (t.isEmpty || t.startsWith('//')) continue;
          // spread ...[a, b] : andar wale bhi check karo
          final parts = t.startsWith('if') && t.contains('...[')
              ? _topLevelItems(t, t.indexOf('...[') + 4)
              : [t];
          for (var p in parts) {
            p = p.trim().replaceFirst(prefix, '').trim();
            if (p.isEmpty) continue;
            final name = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*').stringMatch(p) ?? p;
            if (!name.startsWith('Sliver')) bad.add('${f.path}: $name');
          }
        }
      }
    }
    expect(bad, isEmpty, reason: 'Non-sliver widgets inside slivers: [...]');
  });
}
