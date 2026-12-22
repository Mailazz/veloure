import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:veloure/core/theme.dart';

void main() {
  testWidgets('starts in Light, button switches to Dark and back', (t) async {
    SharedPreferences.setMockInitialValues({});
    await loadThemeMode();
    expect(V.dark, isFalse);
    expect(themeModeNotifier.value, ThemeMode.light);

    await t.pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: ThemeToggleButton()))));
    await t.tap(find.byType(IconButton));
    await t.pump();
    expect(V.dark, isTrue);
    expect(themeModeNotifier.value, ThemeMode.dark);
    expect((await SharedPreferences.getInstance()).getString('theme_mode'), 'dark');

    await t.tap(find.byType(IconButton));
    await t.pump();
    expect(V.dark, isFalse);
  });

  testWidgets('old "system" choice opens in Light', (t) async {
    SharedPreferences.setMockInitialValues({'theme_mode': 'system'});
    await loadThemeMode();
    expect(V.dark, isFalse);
  });
}
