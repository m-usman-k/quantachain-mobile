import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

/// Every chart's colour source. No chart widget may hard-code a colour;
/// indicator line colours are the only exception (defined here, from the
/// website's `CandlestickChart.tsx`).
class ChartColors {
  const ChartColors(this.tokens, {required this.isDark});

  final AppColors tokens;
  final bool isDark;

  factory ChartColors.of(BuildContext context) =>
      ChartColors(context.colors, isDark: context.isDarkTheme);

  Color get background => AppExtraColors.transparent;
  Color get axisText => tokens.textMuted;
  Color get grid => tokens.gridLine;
  Color get axisBorder => tokens.border;

  Color get up => tokens.positive;
  Color get down => tokens.negative;
  Color get main => tokens.primary;
  Color get info => tokens.info;
  Color get warning => tokens.warning;

  Color get tooltipBg => tokens.surfaceAlt;
  Color get tooltipBorder => tokens.borderStrong;
  Color get crosshair => tokens.textMuted.withValues(alpha: 0.6);

  Color get textPrimary => tokens.textPrimary;
  Color get textSecondary => tokens.textSecondary;
  Color get textMuted => tokens.textMuted;
  Color get surface => tokens.surface;
  Color get surfaceAlt => tokens.surfaceAlt;
  Color get rail => tokens.rail;
  Color get border => tokens.border;
  Color get borderStrong => tokens.borderStrong;
  Color get primary => tokens.primary;
  Color get positive => tokens.positive;
  Color get negative => tokens.negative;

  Color get volumeUp => tokens.positive.withValues(alpha: 0.28);
  Color get volumeDown => tokens.negative.withValues(alpha: 0.28);

  /// Indicator line colours (website §4.4), kept in the theme file.
  Color get ema9 => AppExtraColors.chartEmaFast;
  Color get ema21 => AppExtraColors.chartEmaSlow;
  Color get sma50 => AppExtraColors.chartSma;
  Color get bollinger => isDark
      ? AppExtraColors.chartBollingerDark
      : AppExtraColors.chartBollingerLight;
}
