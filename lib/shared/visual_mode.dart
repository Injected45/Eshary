import 'package:flutter/widgets.dart';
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

/// The screens drawn over the dark photo, with white text and drawings that
/// would vanish on white: dark in ANY mode. Keyed on the screen, not on the
/// session — an employee's anonymous session starts while the sign-in screen
/// is still showing (and the QR preview keeps one there).
const kAlwaysDarkRoutes = {
  '/sign-in', // the welcome screen
  '/admin-sign-in',
  '/phone-login',
  '/sign-up',
  '/employee-sign-in',
  '/trial-request',
  '/trial-follow',
  '/onboarding',
};

/// Whether the LIGHT palette is shown on [route].
bool lightPaletteFor(AppVisualMode mode, {required String route}) =>
    mode == AppVisualMode.light && !kAlwaysDarkRoutes.contains(route);

/// Read before runApp (the app starts on the splash), so the first frame is
/// already in the right palette (it would flash in the other one).
AppVisualMode applySavedVisualMode(SharedPreferences prefs) {
  final mode = decodeVisualMode(prefs.getString(visualModeKey));
  applyAppPalette(light: lightPaletteFor(mode, route: '/splash'));
  return mode;
}

/// Repaints every screen under [root] after the palette changed: the colours
/// are plain statics, so a widget shows the new ones only when it builds
/// again. Marking every element dirty keeps where the user is and what they
/// typed (a remount would not).
void repaintAllElements(Element root) {
  void mark(Element e) {
    e.markNeedsBuild();
    e.visitChildren(mark);
  }

  root.visitChildren(mark);
}

/// The chosen mode. The ROOT applies the palette that goes with it (and with
/// the screen shown) before every screen repaints: see EsharyApp in main.dart.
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
