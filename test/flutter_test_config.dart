import 'dart:async';
import 'dart:io';

import 'package:eshary/core/theme.dart';

/// Runs before every test file. ESHARY_LIGHT=1 runs the whole suite in the
/// light palette (2026-12-02), so no screen only works in the dark one:
///   set ESHARY_LIGHT=1 && flutter test
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  applyAppPalette(light: Platform.environment['ESHARY_LIGHT'] == '1');
  await testMain();
}
