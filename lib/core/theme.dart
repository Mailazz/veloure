import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class V {
  static const maroon = Color(0xFF6B0F28);
  static const ink = Color(0xFF111111);
  static const muted = Color(0xFF6E6064); // pehle halka tha (8A7A7E), ab saaf padhta hai
  static const fill = Color(0xFFF5F4F4);
  static const pinkCard = Color(0xFFFAF3F5);
  static const chipBorder = Color(0xFFE6D3D8);
  static const divider = Color(0xFFF0E6E9);
  static const white = Colors.white;
}

/// true = poori app ka text ek step zyada bold (halka text saaf padhne ke liye).
/// Purana patla look wapas chahiye to false kar do.
const bool kBolderText = true;

FontWeight _boost(FontWeight w) {
  if (!kBolderText) return w;
  switch (w.value) {
    case 300:
      return FontWeight.w400;
    case 400:
      return FontWeight.w500;
    case 500:
      return FontWeight.w600;
    case 600:
      return FontWeight.w700;
    default:
      return w;
  }
}

/// Montserrat text helper. Weights: 300, 400, 500, 600, 700 (har ek ko _boost ek step upar karta hai).
TextStyle ts(double size,
    {FontWeight w = FontWeight.w400,
    Color color = V.ink,
    double ls = 0,
    double? h,
    TextDecoration? deco}) {
  return GoogleFonts.montserrat(
    fontSize: size,
    fontWeight: _boost(w),
    color: color,
    letterSpacing: ls,
    height: h,
    decoration: deco,
  );
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
        seedColor: V.maroon, primary: V.maroon, surface: Colors.white),
    scaffoldBackgroundColor: Colors.white,
    splashFactory: InkRipple.splashFactory,
  );
  return base.copyWith(
    textTheme: GoogleFonts.montserratTextTheme(base.textTheme)
        .apply(bodyColor: V.ink, displayColor: V.ink),
    appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0),
    dialogTheme: DialogTheme(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
    textSelectionTheme: const TextSelectionThemeData(
        cursorColor: V.maroon, selectionHandleColor: V.maroon),
  );
}
