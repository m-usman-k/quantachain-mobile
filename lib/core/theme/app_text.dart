import 'package:flutter/material.dart';

/// Typography scale (web parity §3.3).
///
/// Anybody (headings) · Hanken Grotesk (body) · Azeret Mono (numbers, kickers,
/// pills) · Prosto One (logo). Colours are applied by the caller, never here.
class AppText {
  const AppText._();

  static const String headingFamily = 'Anybody';
  static const String fontFamily = 'HankenGrotesk';
  static const String monoFamily = 'AzeretMono';
  static const String logoFamily = 'ProstoOne';

  static const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

  static List<FontVariation> _wght(double weight) => [
    FontVariation('wght', weight),
  ];

  static TextStyle _heading(
    double size,
    double weight, {
    double? height,
    double letterSpacing = -0.035,
  }) => TextStyle(
    fontFamily: headingFamily,
    fontSize: size,
    fontWeight: _weightOf(weight),
    fontVariations: _wght(weight),
    height: height ?? 1.2,
    letterSpacing: letterSpacing,
  );

  static TextStyle _body(
    double size,
    double weight, {
    double? height,
    bool tabular = false,
  }) => TextStyle(
    fontFamily: fontFamily,
    fontSize: size,
    fontWeight: _weightOf(weight),
    fontVariations: _wght(weight),
    height: height ?? 1.45,
    fontFeatures: tabular ? _tabular : null,
  );

  static TextStyle _mono(
    double size,
    double weight, {
    double? height,
    double? letterSpacing,
  }) => TextStyle(
    fontFamily: monoFamily,
    fontSize: size,
    fontWeight: _weightOf(weight),
    fontVariations: _wght(weight),
    height: height ?? 1.35,
    letterSpacing: letterSpacing,
    fontFeatures: _tabular,
  );

  static FontWeight _weightOf(double w) {
    if (w >= 800) return FontWeight.w800;
    if (w >= 700) return FontWeight.w700;
    if (w >= 600) return FontWeight.w600;
    if (w >= 500) return FontWeight.w500;
    return FontWeight.w400;
  }

  static final TextStyle screenTitle = _heading(24, 700);
  static final TextStyle screenSubtitle = _body(12, 400, height: 1.35);
  static final TextStyle heroDisplay = _heading(32, 700, height: 1.1);
  static final TextStyle heroNumber = _mono(34, 600, height: 1.15);
  static final TextStyle cardTitle = _heading(16, 600, letterSpacing: -0.02);
  static final TextStyle sectionLabel = _body(14, 600);
  static final TextStyle body = _body(14, 400);
  static final TextStyle bodyTabular = _body(14, 400, tabular: true);
  static final TextStyle button = _body(14, 600, height: 1.2);
  static final TextStyle caption = _body(12, 400, height: 1.35);
  static final TextStyle captionSmall = _body(11, 400, height: 1.3);

  /// Small caps label above section titles.
  static final TextStyle kicker = _mono(
    10,
    500,
    letterSpacing: 1.2,
    height: 1.2,
  );

  static final TextStyle mono = _mono(13, 500);
}
