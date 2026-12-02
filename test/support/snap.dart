import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A picture of the whole screen, for looking at the design: does nothing
/// unless SNAPSHOTS names a folder, then writes `<folder>/<name>-<mode>.png`
/// (mode = light / dark, from ESHARY_LIGHT). Run with --update-goldens:
///   set SNAPSHOTS=C:\shots && set ESHARY_LIGHT=1 && flutter test --update-goldens
Future<void> snap(WidgetTester tester, String name) async {
  final dir = Platform.environment['SNAPSHOTS'];
  if (dir == null || dir.isEmpty) return;
  final mode = Platform.environment['ESHARY_LIGHT'] == '1' ? 'light' : 'dark';
  await expectLater(
    find.byType(MaterialApp).first,
    matchesGoldenFile(Uri.file('$dir/$name-$mode.png')),
  );
}
