import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The DARK palette exactly as the app always had it, as constants: the
/// source of the dark mode, and what the screens drawn over the dark photo
/// (sign-in, welcome, employee sign-in) keep in either mode.
class DarkColors {
  DarkColors._();

  // OLED-friendly base.
  static const bgDeep = Color(0xFF020617); // slate-950 — the "deep" mode
  static const bgCalm = Color(0xFF1E293B); // slate-800 — the "calm" mode
  static const bgPanel = Color(0xFF0B1220); // slightly lighter for stacking

  // Glass overlay tones.
  static const glassFill = Color(0x14FFFFFF); // 8% white
  static const glassFillStrong = Color(0x1FFFFFFF); // 12%
  static const glassBorder = Color(0x1FFFFFFF); // 12% white
  static const glassBorderStrong = Color(0x33FFFFFF); // 20%

  // Accents.
  static const accent = Color(0xFF22D3EE); // cyan-400, primary brand glow
  static const accentDim = Color(0xFF0E7490); // cyan-700
  static const positive =
      Color(0xFF22C55E); // green-500 — currency buy / income
  static const negative = Color(0xFFEF4444); // red-500 — transfers / outflow
  static const warning = Color(0xFFF59E0B); // amber-500 — pending

  // Golden yellow leaning to orange (softer than yellow-400): everything about a
  // cancellation (button, word, number, value).
  static const cancelled = Color(0xFFE9A80B);

  // Text.
  static const textHigh = Color(0xFFF8FAFC); // slate-50
  static const textMid = Color(0xFFCBD5E1); // slate-300
  static const textLow = Color(0xFF94A3B8); // slate-400
  static const textDim = Color(0xFF64748B); // slate-500

  /// Text and icons ON an accent-filled button.
  static const onAccent = Colors.black;
}

/// The LIGHT palette (2026-12-02, the owner: «فاتح … ابيض تمام مثل الفاتح في
/// كل التطبيقات التى عملناها» — the light mode of Adayl-family): a pale field,
/// white cards with a hairline, near-black ink. The accents are the dark
/// palette's hues, deeper: cyan-400 on white is about 1.8:1, cyan-700 is 5.4:1
/// (test/theme_palette_test.dart checks every text colour on the field and on
/// a card).
class LightColors {
  LightColors._();

  static const bgDeep = Color(0xFFF1F5F9); // slate-100 — the field
  static const bgCalm = bgDeep;
  static const bgPanel = Color(0xFFFFFFFF); // dialogs, menus, snack bars

  static const glassFill = Color(0xFFFFFFFF); // a card is white
  static const glassFillStrong = Color(0xFFE8EEF4);
  static const glassBorder = Color(0xFFDDE5EC); // its hairline
  static const glassBorderStrong = Color(0xFFCBD5E1);

  static const accent = Color(0xFF0E7490); // cyan-700
  static const accentDim = Color(0xFF155E75); // cyan-800
  static const positive = Color(0xFF15803D); // green-700
  static const negative = Color(0xFFB91C1C); // red-700
  static const warning = Color(0xFFB45309); // amber-700
  static const cancelled = Color(0xFF946300); // deep gold (4.7:1 on the field)

  static const textHigh = Color(0xFF0B1220);
  static const textMid = Color(0xFF334155); // slate-700
  static const textLow = Color(0xFF475569); // slate-600
  static const textDim = Color(0xFF64748B); // slate-500

  static const onAccent = Colors.white;
}

/// The colours every screen reads. MUTABLE STATICS, swapped all at once by
/// [applyAppPalette] (before runApp from the saved choice, and on every
/// change in Settings, before the screens repaint): turning the 1,340 uses
/// into Theme lookups would be a rewrite. So NOTHING may keep a colour: no
/// `const` widget, `static final` or top-level `final` built from one (they
/// are getters), or it would stay in the old mode. They start dark, as the
/// app always was.
class AppColors {
  AppColors._();

  /// True in the light mode.
  static bool isLight = false;

  static Color bgDeep = DarkColors.bgDeep;
  static Color bgCalm = DarkColors.bgCalm;
  static Color bgPanel = DarkColors.bgPanel;

  static Color glassFill = DarkColors.glassFill;
  static Color glassFillStrong = DarkColors.glassFillStrong;
  static Color glassBorder = DarkColors.glassBorder;
  static Color glassBorderStrong = DarkColors.glassBorderStrong;

  static Color accent = DarkColors.accent;
  static Color accentDim = DarkColors.accentDim;
  static Color positive = DarkColors.positive;
  static Color negative = DarkColors.negative;
  static Color warning = DarkColors.warning;
  static Color cancelled = DarkColors.cancelled;

  static Color textHigh = DarkColors.textHigh;
  static Color textMid = DarkColors.textMid;
  static Color textLow = DarkColors.textLow;
  static Color textDim = DarkColors.textDim;

  /// Text and icons on an accent-filled button.
  static Color onAccent = DarkColors.onAccent;

  /// The shadow under a card: deep on black, a soft lift on white.
  static Color get cardShadow =>
      isLight ? const Color(0x140B1220) : const Color(0x66000000);
}

/// Puts the light or the dark palette in [AppColors]. Call it BEFORE the
/// screens rebuild (the mode's notifier does), never during a build.
void applyAppPalette({required bool light}) {
  AppColors.isLight = light;
  AppColors.bgDeep = light ? LightColors.bgDeep : DarkColors.bgDeep;
  AppColors.bgCalm = light ? LightColors.bgCalm : DarkColors.bgCalm;
  AppColors.bgPanel = light ? LightColors.bgPanel : DarkColors.bgPanel;
  AppColors.glassFill = light ? LightColors.glassFill : DarkColors.glassFill;
  AppColors.glassFillStrong =
      light ? LightColors.glassFillStrong : DarkColors.glassFillStrong;
  AppColors.glassBorder =
      light ? LightColors.glassBorder : DarkColors.glassBorder;
  AppColors.glassBorderStrong =
      light ? LightColors.glassBorderStrong : DarkColors.glassBorderStrong;
  AppColors.accent = light ? LightColors.accent : DarkColors.accent;
  AppColors.accentDim = light ? LightColors.accentDim : DarkColors.accentDim;
  AppColors.positive = light ? LightColors.positive : DarkColors.positive;
  AppColors.negative = light ? LightColors.negative : DarkColors.negative;
  AppColors.warning = light ? LightColors.warning : DarkColors.warning;
  AppColors.cancelled = light ? LightColors.cancelled : DarkColors.cancelled;
  AppColors.textHigh = light ? LightColors.textHigh : DarkColors.textHigh;
  AppColors.textMid = light ? LightColors.textMid : DarkColors.textMid;
  AppColors.textLow = light ? LightColors.textLow : DarkColors.textLow;
  AppColors.textDim = light ? LightColors.textDim : DarkColors.textDim;
  AppColors.onAccent = light ? LightColors.onAccent : DarkColors.onAccent;
}

/// The status and navigation bars of the current palette: dark icons on the
/// light field, light icons on the dark one.
SystemUiOverlayStyle systemBarsStyle() => SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness:
          AppColors.isLight ? Brightness.dark : Brightness.light,
      statusBarBrightness:
          AppColors.isLight ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: AppColors.bgDeep,
      systemNavigationBarIconBrightness:
          AppColors.isLight ? Brightness.dark : Brightness.light,
    );

/// The theme of the CURRENT palette (see [applyAppPalette]).
ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.accent,
    brightness: AppColors.isLight ? Brightness.light : Brightness.dark,
    surface: AppColors.bgDeep,
    primary: AppColors.accent,
    secondary: AppColors.positive,
    error: AppColors.negative,
    onSurface: AppColors.textHigh,
    onPrimary: AppColors.onAccent,
  );

  final base = ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    fontFamily: 'Almarai',
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: AppColors.bgPanel,
  );

  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      bodyLarge: TextStyle(
        fontFamily: 'Almarai',
        fontSize: 13,
        color: AppColors.textHigh,
      ),
    ),
    appBarTheme: AppBarTheme(
      systemOverlayStyle: systemBarsStyle(),
      centerTitle: true,
      elevation: 0,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.textHigh,
      titleTextStyle: TextStyle(
        fontFamily: 'Almarai',
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: AppColors.textHigh,
        letterSpacing: 0.2,
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.glassFill,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: AppColors.glassBorder),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.glassFill,
      isDense: true,
      labelStyle: TextStyle(color: AppColors.textLow, fontSize: 13),
      // One size for every hint in the app (exit / entry, sender / receiver).
      hintStyle: TextStyle(color: AppColors.textDim, fontSize: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppColors.glassBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppColors.glassBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppColors.accent, width: 1.4),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.onAccent,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        textStyle: const TextStyle(
          fontFamily: 'Almarai',
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.textHigh,
        side: BorderSide(color: AppColors.glassBorderStrong),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        textStyle: const TextStyle(
          fontFamily: 'Almarai',
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.accent,
        textStyle: const TextStyle(
          fontFamily: 'Almarai',
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: AppColors.glassBorder,
      space: 1,
      thickness: 1,
    ),
    dropdownMenuTheme: DropdownMenuThemeData(
      menuStyle: MenuStyle(
        backgroundColor: WidgetStateProperty.all(AppColors.bgPanel),
        surfaceTintColor: WidgetStateProperty.all(Colors.transparent),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: AppColors.glassBorder),
          ),
        ),
      ),
      textStyle: TextStyle(
        fontFamily: 'Almarai',
        fontSize: 13,
        color: AppColors.textHigh,
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppColors.bgPanel,
      surfaceTintColor: Colors.transparent,
      textStyle: TextStyle(
        fontFamily: 'Almarai',
        fontSize: 13,
        color: AppColors.textHigh,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors.glassBorder),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.bgPanel,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: AppColors.glassBorder),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.bgPanel,
      contentTextStyle: TextStyle(color: AppColors.textHigh),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.transparent,
      indicatorColor: AppColors.accent.withValues(alpha: 0.18),
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontFamily: 'Almarai',
          fontSize: 12,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          color: selected ? AppColors.accent : AppColors.textLow,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: selected ? AppColors.accent : AppColors.textLow,
        );
      }),
    ),
    dataTableTheme: DataTableThemeData(
      headingTextStyle: TextStyle(
        fontFamily: 'Almarai',
        color: AppColors.textMid,
        fontWeight: FontWeight.w600,
      ),
      dataTextStyle: TextStyle(
        fontFamily: 'Almarai',
        color: AppColors.textHigh,
      ),
      dividerThickness: 0.5,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: AppColors.textMid,
      textColor: AppColors.textHigh,
    ),
    iconTheme: IconThemeData(color: AppColors.textMid),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: AppColors.accent,
    ),
  );
}
