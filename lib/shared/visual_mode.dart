import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/theme.dart';
import 'cache.dart';

/// The look of the app, chosen from Settings («شكل التطبيق»):
///   * [light] — white, as the light mode of the other apps (2026-12-02, the
///     owner: «اريد ان اجعل التطبيق فاتح … يكون غامق كما هو عليه الان والفاتح
///     يكون ابيض»). The default of a phone that never chose.
///   * [deep] — the original OLED-friendly dark (0xFF020617).
///   * [calm] — a softer navy dark (0xFF1E293B), the old «عادي», now «كحلي».
/// A choice made before the light mode existed ('deep' / 'calm') is kept.
enum AppVisualMode { light, deep, calm }

const visualModeKey = 'theme:visual-mode';

AppVisualMode decodeVisualMode(String? s) => switch (s) {
      'deep' => AppVisualMode.deep,
      'calm' => AppVisualMode.calm,
      _ => AppVisualMode.light,
    };

/// Whether the LIGHT palette is shown. Before signing in the app stays dark
/// in any mode: the welcome, sign-in and onboarding screens are drawn over the
/// dark photo with white text and drawings, which would vanish on white.
bool lightPaletteFor(AppVisualMode mode, {required bool signedIn}) =>
    signedIn && mode == AppVisualMode.light;

/// Read before runApp, so the first frame is already in the right palette
/// (it would flash in the other one).
AppVisualMode applySavedVisualMode(
  SharedPreferences prefs, {
  required bool signedIn,
}) {
  final mode = decodeVisualMode(prefs.getString(visualModeKey));
  applyAppPalette(light: lightPaletteFor(mode, signedIn: signedIn));
  return mode;
}

/// The chosen mode. The ROOT applies the palette that goes with it (and with
/// the session) before every screen repaints: see EsharyApp in main.dart.
class VisualModeNotifier extends StateNotifier<AppVisualMode> {
  VisualModeNotifier(this._cache)
      : super(decodeVisualMode(_cache.readString(visualModeKey)));

  final JsonCache _cache;

  Future<void> set(AppVisualMode mode) async {
    if (mode == state) return;
    state = mode;
    await _cache.writeString(visualModeKey, mode.name);
  }
}

final visualModeProvider =
    StateNotifierProvider<VisualModeNotifier, AppVisualMode>(
  (ref) => VisualModeNotifier(ref.watch(jsonCacheProvider)),
);
