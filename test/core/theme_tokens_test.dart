import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/theme/app_colors.dart';

/// Locks the light palette: the web-parity work must not change any existing
/// light colour token (parity prompt §3.4).
void main() {
  test('light theme tokens are unchanged', () {
    const expected = {
      'bg': 0xFFF4F7F5,
      'surface': 0xFFFFFFFF,
      'surfaceAlt': 0xFFE8EFEB,
      'border': 0xFFD3DED8,
      'gridLine': 0xFFE3EAE6,
      'primary': 0xFF176B45,
      'onPrimary': 0xFFFFFFFF,
      'textPrimary': 0xFF0F1B16,
      'textSecondary': 0xFF4A5C53,
      'textMuted': 0xFF5F6C66,
      'positive': 0xFF157A49,
      'negative': 0xFFC6303F,
      'warning': 0xFF8F5C00,
    };
    const actual = AppColors.light;
    final values = <String, int>{
      'bg': actual.bg.toARGB32(),
      'surface': actual.surface.toARGB32(),
      'surfaceAlt': actual.surfaceAlt.toARGB32(),
      'border': actual.border.toARGB32(),
      'gridLine': actual.gridLine.toARGB32(),
      'primary': actual.primary.toARGB32(),
      'onPrimary': actual.onPrimary.toARGB32(),
      'textPrimary': actual.textPrimary.toARGB32(),
      'textSecondary': actual.textSecondary.toARGB32(),
      'textMuted': actual.textMuted.toARGB32(),
      'positive': actual.positive.toARGB32(),
      'negative': actual.negative.toARGB32(),
      'warning': actual.warning.toARGB32(),
    };
    for (final entry in expected.entries) {
      expect(
        values[entry.key],
        entry.value,
        reason: 'Light token ${entry.key} must not change.',
      );
    }
  });

  test('dark theme uses the website palette', () {
    const dark = AppColors.dark;
    expect(dark.bg.toARGB32(), 0xFF0B0D10);
    expect(dark.surface.toARGB32(), 0xFF12151A);
    expect(dark.primary.toARGB32(), 0xFF10B981);
    expect(dark.accentText.toARGB32(), 0xFF34D399);
    expect(dark.textPrimary.toARGB32(), 0xFFF1F5F9);
    expect(dark.negative.toARGB32(), 0xFFF87171);
  });

  test('light text/background pairs meet WCAG AA contrast', () {
    const palette = AppColors.light;
    final backgrounds = [palette.bg, palette.surface, palette.surfaceAlt];
    final foregrounds = [
      palette.textPrimary,
      palette.textSecondary,
      palette.textMuted,
      palette.positive,
      palette.negative,
      palette.warning,
    ];
    for (final fg in foregrounds) {
      for (final bg in backgrounds) {
        expect(
          _contrast(fg, bg),
          greaterThanOrEqualTo(4.5),
          reason: 'Expected >= 4.5:1 for $fg on $bg',
        );
      }
    }
  });
}

double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  final lighter = la > lb ? la : lb;
  final darker = la > lb ? lb : la;
  return (lighter + 0.05) / (darker + 0.05);
}

double _luminance(Color color) {
  final r = _channel(color.r);
  final g = _channel(color.g);
  final b = _channel(color.b);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

double _channel(double value) => value <= 0.03928
    ? value / 12.92
    : pow((value + 0.055) / 1.055, 2.4).toDouble();
