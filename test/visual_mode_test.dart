import 'dart:io';

import 'package:eshary/core/theme.dart';
import 'package:eshary/shared/cache.dart';
import 'package:eshary/shared/glass.dart';
import 'package:eshary/shared/liquid_background.dart';
import 'package:eshary/shared/visual_mode.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// identity helper (just forwards): avoids a naming clash in the widget tests
// below where the field 'container' shadows the function.
ProviderContainer container(ProviderContainer c) => c;

void main() {
  test('the visual mode is remembered on this phone', () async {
    SharedPreferences.setMockInitialValues({'theme:visual-mode': 'calm'});
    final sp = await SharedPreferences.getInstance();
    final c = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(sp)],
    );
    addTearDown(c.dispose);
    expect(c.read(visualModeProvider), AppVisualMode.calm);

    await c.read(visualModeProvider.notifier).set(AppVisualMode.deep);
    expect(c.read(visualModeProvider), AppVisualMode.deep);
    expect(sp.getString('theme:visual-mode'), 'deep');
  });

  test('default is light on a fresh install (2026-12-02)', () async {
    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();
    final c = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(sp)],
    );
    addTearDown(c.dispose);
    expect(c.read(visualModeProvider), AppVisualMode.light);
  });

  test('a choice from before the light mode is kept', () {
    expect(decodeVisualMode('deep'), AppVisualMode.deep);
    expect(decodeVisualMode('calm'), AppVisualMode.calm);
    expect(decodeVisualMode(null), AppVisualMode.light);
    expect(decodeVisualMode('light'), AppVisualMode.light);
  });

  test('every screen follows the mode, the sign-in ones too', () {
    expect(lightPaletteFor(AppVisualMode.light), isTrue);
    expect(lightPaletteFor(AppVisualMode.deep), isFalse);
    expect(lightPaletteFor(AppVisualMode.calm), isFalse);
  });

  test('the photo of the sign-in screens: a white veil on light, black on dark',
      () {
    addTearDown(() => applyAppPalette(light: false));
    applyAppPalette(light: true);
    expect(photoVeil().every((c) => c.r == 1 && c.g == 1 && c.b == 1), isTrue);
    expect(photoVeil().first.a, greaterThanOrEqualTo(0.8));
    applyAppPalette(light: false);
    expect(photoVeil().every((c) => c.r == 0 && c.g == 0 && c.b == 0), isTrue);
  });

  testWidgets(
      'switching repaints the screen in place: new colours, the typed text '
      'kept', (tester) async {
    applyAppPalette(light: false);
    addTearDown(() => applyAppPalette(light: false));
    final typed = TextEditingController();
    addTearDown(typed.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GlassCard(
            key: const ValueKey('card'),
            child: Column(
              children: [
                // a widget that reads a colour in its build
                Builder(
                  builder: (_) => Text(
                    'الرصيد',
                    key: const ValueKey('label'),
                    style: TextStyle(color: AppColors.textHigh),
                  ),
                ),
                TextField(key: const ValueKey('field'), controller: typed),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byKey(const ValueKey('field')), '1500');
    Color label() =>
        tester.widget<Text>(find.byKey(const ValueKey('label'))).style!.color!;
    Color cardFill() {
      final box = tester
          .widgetList<Container>(
            find.descendant(
              of: find.byKey(const ValueKey('card')),
              matching: find.byType(Container),
            ),
          )
          .map((c) => c.decoration)
          .whereType<BoxDecoration>()
          .firstWhere((d) => d.gradient != null);
      return (box.gradient! as LinearGradient).colors.first;
    }

    expect(label(), DarkColors.textHigh);
    expect(cardFill(), DarkColors.glassFill);

    // what the root does on a change: the palette, then every element
    applyAppPalette(light: true);
    repaintAllElements(tester.binding.rootElement!);
    await tester.pump();

    expect(label(), LightColors.textHigh, reason: 'the text repainted');
    expect(cardFill(), LightColors.glassFill, reason: 'the card repainted');
    expect(typed.text, '1500', reason: 'what was typed stays');
    expect(find.text('1500'), findsOneWidget);
  });

  testWidgets('LiquidBackground paints the base colour of the chosen mode',
      (tester) async {
    SharedPreferences.setMockInitialValues({'theme:visual-mode': 'calm'});
    final sp = await SharedPreferences.getInstance();
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final c = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(sp)],
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container(c),
        child: const MaterialApp(home: LiquidBackground(child: SizedBox())),
      ),
    );
    await tester.pump();
    expect(
      tester
          .widget<ColoredBox>(find.byKey(const ValueKey('liquid-base')))
          .color,
      AppColors.bgCalm,
    );

    await c.read(visualModeProvider.notifier).set(AppVisualMode.deep);
    await tester.pump();
    expect(
      tester
          .widget<ColoredBox>(find.byKey(const ValueKey('liquid-base')))
          .color,
      AppColors.bgDeep,
    );
    // stop the animation so the harness can tear down cleanly
    await tester.pumpWidget(const SizedBox());
  });

  test('Settings has the three choices with their keys', () {
    final src = File('lib/features/settings/presentation/settings_screen.dart')
        .readAsStringSync();
    expect(src, contains("ValueKey('visual-mode-light')"));
    expect(src, contains("ValueKey('visual-mode-deep')"));
    expect(src, contains("ValueKey('visual-mode-calm')"));
    expect(src, contains("'شكل التطبيق'"));
    expect(src, contains("'داكن'"));
    expect(src, contains("'فاتح'"));
    expect(src, contains("'كحلي'"));
  });
}
