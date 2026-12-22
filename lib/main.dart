import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/auth_state.dart';
import 'core/env.dart';
import 'core/theme.dart';
import 'router.dart';

// Sirf testing ke liye: flutter run ... --dart-define=FRESH_START=true  -> har baar login page se shuru
const bool kFreshStart = bool.fromEnvironment('FRESH_START');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kSupabaseAnonKey.startsWith('PASTE')) {
    runApp(const _SetupMissing());
    return;
  }
  await loadThemeMode();
  await Supabase.initialize(url: kSupabaseUrl, anonKey: kSupabaseAnonKey);
  if (kFreshStart) {
    // Google/Facebook se wapsi (?code=...) par sign out MAT karo, warna OAuth login toot jata hai
    final backFromOAuth =
        Uri.base.queryParameters.containsKey('code') || Uri.base.fragment.contains('access_token');
    if (!backFromOAuth && Supabase.instance.client.auth.currentSession != null) {
      await Supabase.instance.client.auth.signOut();
    }
  }
  authNotifier = AuthNotifier();
  runApp(const ProviderScope(child: VeloureApp()));
}

class VeloureApp extends StatelessWidget {
  const VeloureApp({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
        valueListenable: themeModeNotifier,
        builder: (_, mode, __) => MaterialApp.router(
          title: 'Veloure',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: mode,
          themeAnimationDuration: Duration.zero, // theme foran badle, dheere fade na ho
          routerConfig: appRouter,
          builder: (context, child) => ThemeSync(child: child ?? const SizedBox()),
        ),
      );
}

class _SetupMissing extends StatelessWidget {
  const _SetupMissing();
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                'lib/core/env.dart me kSupabaseAnonKey paste karo (Supabase > Project Settings > API > anon public key).',
                textAlign: TextAlign.center,
                style: ts(14, color: V.maroon),
              ),
            ),
          ),
        ),
      );
}
