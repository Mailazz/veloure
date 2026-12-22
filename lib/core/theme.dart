import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ek theme ke saare rang. Light = purana Veloure look, Dark = raat wala look.
class VPalette {
  final Color maroon, brand, ink, muted, fill, pinkCard, chipBorder, divider, bg, overlay;
  const VPalette({
    required this.maroon,
    required this.brand,
    required this.ink,
    required this.muted,
    required this.fill,
    required this.pinkCard,
    required this.chipBorder,
    required this.divider,
    required this.bg,
    required this.overlay,
  });
}

const kLightPalette = VPalette(
  maroon: Color(0xFF6B0F28),
  brand: Color(0xFF6B0F28),
  ink: Color(0xFF111111),
  muted: Color(0xFF6E6064),
  fill: Color(0xFFF5F4F4),
  pinkCard: Color(0xFFFAF3F5),
  chipBorder: Color(0xFFE6D3D8),
  divider: Color(0xFFF0E6E9),
  bg: Colors.white,
  overlay: Color(0xFFF1DDE3),
);

/// Dark mode: icons, headings aur links safed (gulabi nahi). Maroon sirf bhare hue buttons/chips
/// (V.brand) me rehta hai, un par safed text.
const kDarkPalette = VPalette(
  maroon: Colors.white,
  brand: Color(0xFF8E2141),
  ink: Color(0xFFF2ECEE),
  muted: Color(0xFFB3A6AA),
  fill: Color(0xFF241D20),
  pinkCard: Color(0xFF2C1D23),
  chipBorder: Color(0xFF4A3640),
  divider: Color(0xFF30262A),
  bg: Color(0xFF151113),
  overlay: Color(0xFF3A2630),
);

/// App ke rang. Light/Dark ke hisaab se khud badal jate hain (V.dark).
/// Note: yeh ab `const` nahi hain, is liye inhein `const` widget ke andar use nahi kar sakte.
class V {
  static bool dark = false;
  static VPalette get p => dark ? kDarkPalette : kLightPalette;

  /// Text / icon / heading ka accent rang. Light me maroon, dark me safed.
  static Color get maroon => p.maroon;

  /// Bhare hue maroon button, chip, bubble, badge ka background (dono themes me maroon).
  static Color get brand => p.brand;
  static Color get ink => p.ink;
  static Color get muted => p.muted;
  static Color get fill => p.fill;
  static Color get pinkCard => p.pinkCard;
  static Color get chipBorder => p.chipBorder;
  static Color get divider => p.divider;

  /// Screen / card ka background (light me safed, dark me kaala).
  static Color get bg => p.bg;

  /// Halka gulabi gola / booked din wala rang.
  static Color get overlay => p.overlay;

  /// Maroon button ke upar ka text: dono themes me safed.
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
/// color na do to theme ka text rang (V.ink) lagta hai.
TextStyle ts(double size,
    {FontWeight w = FontWeight.w400,
    Color? color,
    double ls = 0,
    double? h,
    TextDecoration? deco}) {
  return GoogleFonts.montserrat(
    fontSize: size,
    fontWeight: _boost(w),
    color: color ?? V.ink,
    letterSpacing: ls,
    height: h,
    decoration: deco,
  );
}

// ---------------- Theme mode (Light / Dark) ----------------

const _kThemeKey = 'theme_mode';

/// Shuru me har user ke liye Light. User upar wale chand/suraj button se Dark kar sakta hai.
final themeModeNotifier = ValueNotifier<ThemeMode>(ThemeMode.light);

/// App start par saved choice load karo (main() me runApp se pehle).
Future<void> loadThemeMode() async {
  var dark = false;
  try {
    final sp = await SharedPreferences.getInstance();
    dark = sp.getString(_kThemeKey) == 'dark'; // purana 'system' ya kuch aur = light
  } catch (_) {}
  V.dark = dark;
  themeModeNotifier.value = dark ? ThemeMode.dark : ThemeMode.light;
}

/// Light <-> Dark. Foran badalta hai: rang pehle set, phir poori app isi frame me dobara banti hai.
Future<void> toggleTheme() async {
  final dark = !V.dark;
  V.dark = dark;
  themeModeNotifier.value = dark ? ThemeMode.dark : ThemeMode.light;
  _rebuildAll();
  try {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_kThemeKey, dark ? 'dark' : 'light');
  } catch (_) {}
}

void _rebuildAll() {
  void mark(Element e) {
    e.markNeedsBuild();
    e.visitChildren(mark);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(mark);
}

/// Chand / suraj wala button. Dabao to Light <-> Dark.
class ThemeToggleButton extends StatelessWidget {
  final Color? color;
  const ThemeToggleButton({super.key, this.color});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
        valueListenable: themeModeNotifier,
        builder: (_, mode, __) => IconButton(
          tooltip: mode == ThemeMode.dark ? 'Light mode' : 'Dark mode',
          onPressed: toggleTheme,
          icon: Icon(mode == ThemeMode.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              size: 25, color: color ?? V.maroon),
        ),
      );
}

/// MaterialApp.builder me lagta hai. Agar kisi aur wajah se theme badle to bhi V.dark sahi rahe.
class ThemeSync extends StatelessWidget {
  final Widget child;
  const ThemeSync({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final d = Theme.of(context).brightness == Brightness.dark;
    if (d != V.dark) {
      V.dark = d;
      SchedulerBinding.instance.addPostFrameCallback((_) => _rebuildAll());
    }
    return child;
  }
}

ThemeData buildTheme(Brightness b) {
  final c = b == Brightness.dark ? kDarkPalette : kLightPalette;
  final base = ThemeData(
    useMaterial3: true,
    brightness: b,
    colorScheme: ColorScheme.fromSeed(
        seedColor: kLightPalette.maroon,
        brightness: b,
        primary: c.brand,
        onPrimary: Colors.white,
        surface: c.bg,
        onSurface: c.ink,
        background: c.bg,
        onBackground: c.ink),
    scaffoldBackgroundColor: c.bg,
    canvasColor: c.bg,
    dividerColor: c.divider,
    splashFactory: InkRipple.splashFactory,
  );
  return base.copyWith(
    textTheme: GoogleFonts.montserratTextTheme(base.textTheme).apply(bodyColor: c.ink, displayColor: c.ink),
    iconTheme: IconThemeData(color: c.ink),
    appBarTheme: AppBarTheme(
        backgroundColor: c.bg, surfaceTintColor: c.bg, foregroundColor: c.ink, elevation: 0),
    dialogTheme: DialogTheme(
      backgroundColor: c.bg,
      surfaceTintColor: c.bg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.bg,
      surfaceTintColor: c.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
    popupMenuTheme: PopupMenuThemeData(color: c.bg, surfaceTintColor: c.bg),
    datePickerTheme: DatePickerThemeData(backgroundColor: c.bg, surfaceTintColor: c.bg),
    textSelectionTheme: TextSelectionThemeData(cursorColor: c.maroon, selectionHandleColor: c.maroon),
  );
}
