import 'package:flutter/material.dart';

/// Semantic colour tokens.
///
/// Dark values are copied from the QuantaChain website
/// (`reference/quantachain-web/src/app/globals.css`). Light values are the
/// app's existing light palette, unchanged.
///
/// This is the ONLY file in `lib/` that defines hex colour values.
/// All widgets read colours through `context.colors`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bg,
    required this.rail,
    required this.surface,
    required this.surfaceAlt,
    required this.hover,
    required this.border,
    required this.borderStrong,
    required this.gridLine,
    required this.primary,
    required this.primaryPressed,
    required this.onPrimary,
    required this.accentSoft,
    required this.accentText,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.positive,
    required this.negative,
    required this.dangerSoft,
    required this.warning,
    required this.warningSoft,
    required this.info,
    required this.infoSoft,
    required this.disabledBg,
    required this.disabledText,
  });

  final Color bg;
  final Color rail;
  final Color surface;
  final Color surfaceAlt;
  final Color hover;
  final Color border;
  final Color borderStrong;
  final Color gridLine;
  final Color primary;
  final Color primaryPressed;
  final Color onPrimary;
  final Color accentSoft;
  final Color accentText;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color positive;
  final Color negative;
  final Color dangerSoft;
  final Color warning;
  final Color warningSoft;
  final Color info;
  final Color infoSoft;
  final Color disabledBg;
  final Color disabledText;

  /// Website dark palette (`:root, [data-theme="dark"]`).
  static const AppColors dark = AppColors(
    bg: Color(0xFF0B0D10),
    rail: Color(0xFF090B0E),
    surface: Color(0xFF12151A),
    surfaceAlt: Color(0xFF191D24),
    hover: Color(0xFF222731),
    border: Color(0xFF232933),
    borderStrong: Color(0xFF353D4B),
    gridLine: Color(0xFF232933),
    primary: Color(0xFF10B981),
    primaryPressed: Color(0xFF059669),
    onPrimary: Color(0xFF06140E),
    accentSoft: Color(0x2110B981), // #10B981 at 13%
    accentText: Color(0xFF34D399),
    textPrimary: Color(0xFFF1F5F9),
    textSecondary: Color(0xFFCBD5E1),
    textMuted: Color(0xFF8B95A7),
    positive: Color(0xFF34D399),
    negative: Color(0xFFF87171),
    dangerSoft: Color(0x21F87171), // #F87171 at 13%
    warning: Color(0xFFFBBF24),
    warningSoft: Color(0x21FBBF24), // #FBBF24 at 13%
    info: Color(0xFF38BDF8),
    infoSoft: Color(0x2138BDF8), // #38BDF8 at 13%
    disabledBg: Color(0x99191D24), // #191D24 at 60%
    disabledText: Color(0xB38B95A7), // #8B95A7 at 70%
  );

  /// Existing light palette (does not change).
  static const AppColors light = AppColors(
    bg: Color(0xFFF4F7F5),
    rail: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFE8EFEB),
    hover: Color(0xFFE8EFEB),
    border: Color(0xFFD3DED8),
    borderStrong: Color(0xFFD3DED8),
    gridLine: Color(0xFFE3EAE6),
    primary: Color(0xFF176B45),
    primaryPressed: Color(0xFF176B45),
    onPrimary: Color(0xFFFFFFFF),
    accentSoft: Color(0x22176B45), // #176B45 at 13%
    accentText: Color(0xFF176B45),
    textPrimary: Color(0xFF0F1B16),
    textSecondary: Color(0xFF4A5C53),
    textMuted: Color(0xFF5F6C66),
    positive: Color(0xFF157A49),
    negative: Color(0xFFC6303F),
    dangerSoft: Color(0x21C6303F), // #C6303F at 13%
    warning: Color(0xFF8F5C00),
    warningSoft: Color(0x218F5C00), // #8F5C00 at 13%
    info: Color(0xFF0F766E),
    infoSoft: Color(0x210F766E), // #0F766E at 13%
    disabledBg: Color(0x99E8EFEB), // #E8EFEB at 60%
    disabledText: Color(0xFF5F6C66),
  );

  @override
  AppColors copyWith({
    Color? bg,
    Color? rail,
    Color? surface,
    Color? surfaceAlt,
    Color? hover,
    Color? border,
    Color? borderStrong,
    Color? gridLine,
    Color? primary,
    Color? primaryPressed,
    Color? onPrimary,
    Color? accentSoft,
    Color? accentText,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? positive,
    Color? negative,
    Color? dangerSoft,
    Color? warning,
    Color? warningSoft,
    Color? info,
    Color? infoSoft,
    Color? disabledBg,
    Color? disabledText,
  }) {
    return AppColors(
      bg: bg ?? this.bg,
      rail: rail ?? this.rail,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      hover: hover ?? this.hover,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      gridLine: gridLine ?? this.gridLine,
      primary: primary ?? this.primary,
      primaryPressed: primaryPressed ?? this.primaryPressed,
      onPrimary: onPrimary ?? this.onPrimary,
      accentSoft: accentSoft ?? this.accentSoft,
      accentText: accentText ?? this.accentText,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      positive: positive ?? this.positive,
      negative: negative ?? this.negative,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      info: info ?? this.info,
      infoSoft: infoSoft ?? this.infoSoft,
      disabledBg: disabledBg ?? this.disabledBg,
      disabledText: disabledText ?? this.disabledText,
    );
  }

  @override
  AppColors lerp(covariant ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      bg: c(bg, other.bg),
      rail: c(rail, other.rail),
      surface: c(surface, other.surface),
      surfaceAlt: c(surfaceAlt, other.surfaceAlt),
      hover: c(hover, other.hover),
      border: c(border, other.border),
      borderStrong: c(borderStrong, other.borderStrong),
      gridLine: c(gridLine, other.gridLine),
      primary: c(primary, other.primary),
      primaryPressed: c(primaryPressed, other.primaryPressed),
      onPrimary: c(onPrimary, other.onPrimary),
      accentSoft: c(accentSoft, other.accentSoft),
      accentText: c(accentText, other.accentText),
      textPrimary: c(textPrimary, other.textPrimary),
      textSecondary: c(textSecondary, other.textSecondary),
      textMuted: c(textMuted, other.textMuted),
      positive: c(positive, other.positive),
      negative: c(negative, other.negative),
      dangerSoft: c(dangerSoft, other.dangerSoft),
      warning: c(warning, other.warning),
      warningSoft: c(warningSoft, other.warningSoft),
      info: c(info, other.info),
      infoSoft: c(infoSoft, other.infoSoft),
      disabledBg: c(disabledBg, other.disabledBg),
      disabledText: c(disabledText, other.disabledText),
    );
  }
}

/// Dark-mode material gradients from the website. Light mode stays flat.
class AppGradients {
  const AppGradients._();

  static const LinearGradient page = LinearGradient(
    begin: Alignment(-0.9, -1),
    end: Alignment(0.6, 1),
    colors: [Color(0xFF0F1217), Color(0xFF0A0C0F)],
    stops: [0, 0.65],
  );

  static const LinearGradient rail = LinearGradient(
    begin: Alignment(-0.9, -1),
    end: Alignment(0.6, 1),
    colors: [Color(0xFF0D1014), Color(0xFF090B0E)],
  );

  static const LinearGradient surface = LinearGradient(
    begin: Alignment(-0.8, -1),
    end: Alignment(0.7, 1),
    colors: [Color(0xFF161A21), Color(0xFF111419)],
  );

  static const LinearGradient raised = LinearGradient(
    begin: Alignment(-0.8, -1),
    end: Alignment(0.7, 1),
    colors: [Color(0xFF1E232C), Color(0xFF171B22)],
  );

  static const LinearGradient input = LinearGradient(
    begin: Alignment(-0.9, -1),
    end: Alignment(0.6, 1),
    colors: [Color(0xFF0E1116), Color(0xFF12161C)],
  );

  static const LinearGradient action = LinearGradient(
    begin: Alignment(-0.9, -1),
    end: Alignment(0.6, 1),
    colors: [Color(0xFF22C55E), Color(0xFF10B981)],
  );

  static const LinearGradient actionHover = LinearGradient(
    begin: Alignment(-0.9, -1),
    end: Alignment(0.6, 1),
    colors: [Color(0xFF34D399), Color(0xFF059669)],
  );
}

/// Elevation shadows from the website.
class AppShadows {
  const AppShadows._();

  static const List<BoxShadow> elevation1 = [
    BoxShadow(color: Color(0x38000000), blurRadius: 5, offset: Offset(0, 2)),
    BoxShadow(color: Color(0x29000000), blurRadius: 20, offset: Offset(0, 8)),
  ];

  static const List<BoxShadow> elevation2 = [
    BoxShadow(color: Color(0x47000000), blurRadius: 10, offset: Offset(0, 4)),
    BoxShadow(color: Color(0x33000000), blurRadius: 30, offset: Offset(0, 12)),
  ];

  static const List<BoxShadow> elevation3 = [
    BoxShadow(color: Color(0x57000000), blurRadius: 15, offset: Offset(0, 6)),
    BoxShadow(color: Color(0x3D000000), blurRadius: 40, offset: Offset(0, 18)),
  ];

  static const List<BoxShadow> materialEdge = [
    BoxShadow(color: Color(0x0EFFFFFF), spreadRadius: 1),
  ];

  static const List<BoxShadow> actionGlow = [
    BoxShadow(color: Color(0x2910B981), spreadRadius: 4),
  ];
}

extension AppColorsContext on BuildContext {
  AppColors get colors =>
      Theme.of(this).extension<AppColors>() ?? AppColors.dark;

  bool get isDarkTheme => Theme.of(this).brightness == Brightness.dark;
}

/// Semantic extras that are shared by both themes and are not part of the
/// theme extension (chart overlays, transparent fills).
class AppExtraColors {
  const AppExtraColors._();

  static const Color transparent = Color(0x00000000);
  static const Color chartEmaFast = Color(0xFF6EE7B7);
  static const Color chartEmaSlow = Color(0xFFF59E0B);
  static const Color chartSma = Color(0xFF38BDF8);
  static const Color chartBollingerDark = Color(0x736EE7B7);
  static const Color chartBollingerLight = Color(0x73059669);
  static const Color chartVolumeUp = Color(0x4752D399);
  static const Color chartVolumeDown = Color(0x47F26D7D);
}
