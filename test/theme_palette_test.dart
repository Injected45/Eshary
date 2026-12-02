import 'dart:math' as math;

import 'package:eshary/core/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// The light / dark palettes (2026-12-02). Contrast is the WCAG ratio:
// 4.5 for text, 3 for large text and icons.

double _lum(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double contrast(Color a, Color b) {
  final x = _lum(a), y = _lum(b);
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

/// What a card looks like: its fill over the field.
Color _card() => Color.alphaBlend(AppColors.glassFill, AppColors.bgDeep);

void main() {
  tearDown(() => applyAppPalette(light: false));

  test('the dark mode is exactly the colours the app always had', () {
    applyAppPalette(light: true);
    applyAppPalette(light: false);
    expect(AppColors.isLight, isFalse);
    expect(AppColors.bgDeep, const Color(0xFF020617));
    expect(AppColors.bgPanel, const Color(0xFF0B1220));
    expect(AppColors.glassFill, const Color(0x14FFFFFF));
    expect(AppColors.glassBorder, const Color(0x1FFFFFFF));
    expect(AppColors.accent, const Color(0xFF22D3EE));
    expect(AppColors.positive, const Color(0xFF22C55E));
    expect(AppColors.negative, const Color(0xFFEF4444));
    expect(AppColors.warning, const Color(0xFFF59E0B));
    expect(AppColors.cancelled, const Color(0xFFE9A80B));
    expect(AppColors.textHigh, const Color(0xFFF8FAFC));
    expect(AppColors.textMid, const Color(0xFFCBD5E1));
    expect(AppColors.textLow, const Color(0xFF94A3B8));
    expect(AppColors.textDim, const Color(0xFF64748B));
    expect(AppColors.onAccent, Colors.black);
  });

  test('the light mode is white: pale field, white cards, dark ink', () {
    applyAppPalette(light: true);
    expect(AppColors.isLight, isTrue);
    expect(_lum(AppColors.bgDeep), greaterThan(0.85));
    expect(_card(), const Color(0xFFFFFFFF));
    expect(_lum(AppColors.textHigh), lessThan(0.02));
    expect(buildAppTheme().colorScheme.brightness, Brightness.light);
  });

  for (final light in [false, true]) {
    final name = light ? 'light' : 'dark';
    group('$name: readable', () {
      setUp(() => applyAppPalette(light: light));

      test('text on the field and on a card', () {
        for (final bg in [AppColors.bgDeep, _card()]) {
          for (final (label, fg, min) in [
            ('textHigh', AppColors.textHigh, 4.5),
            ('textMid', AppColors.textMid, 4.5),
            ('textLow', AppColors.textLow, 4.5),
            ('textDim', AppColors.textDim, 3.0),
          ]) {
            expect(
              contrast(fg, bg),
              greaterThanOrEqualTo(min),
              reason: '$name $label on $bg: ${contrast(fg, bg).toStringAsFixed(2)}',
            );
          }
        }
      });

      test('the accents (bold words, figures, icons)', () {
        // the light accents are text-grade; the dark ones were always ≥ 6
        final min = 4.5;
        for (final bg in [AppColors.bgDeep, _card()]) {
          for (final (label, fg) in [
            ('accent', AppColors.accent),
            ('positive', AppColors.positive),
            ('negative', AppColors.negative),
            ('warning', AppColors.warning),
            ('cancelled', AppColors.cancelled),
          ]) {
            expect(
              contrast(fg, bg),
              greaterThanOrEqualTo(min),
              reason: '$name $label on $bg: ${contrast(fg, bg).toStringAsFixed(2)}',
            );
          }
        }
      });

      test('text on a filled button', () {
        for (final (label, fill) in [
          ('accent', AppColors.accent),
          ('positive', AppColors.positive),
          ('warning', AppColors.warning),
        ]) {
          expect(
            contrast(AppColors.onAccent, fill),
            greaterThanOrEqualTo(4.5),
            reason:
                '$name onAccent on $label: ${contrast(AppColors.onAccent, fill).toStringAsFixed(2)}',
          );
        }
      });
    });
  }
}
