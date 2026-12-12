import 'package:flutter/widgets.dart';

/// Layout spacing and shape constants (web parity §3.2).
class AppSpacing {
  const AppSpacing._();

  static const double screenHorizontal = 18.0;
  static const double screenVertical = 16.0;
  static const double titleSubtitleGap = 4.0;
  static const double titleSectionGap = 18.0;

  static const double cardPadding = 16.0;
  static const double cardGap = 12.0;
  static const double radius = 12.0;
  static const double radiusLg = 22.0;
  static const double inputRadius = 12.0;
  static const double pillRadius = 999.0;

  static const double buttonHeight = 44.0;
  static const double inputHeight = 44.0;
  static const double navHeight = 68.0;
  static const double minTouchTarget = 44.0;

  static const EdgeInsets screenPadding = EdgeInsets.symmetric(
    horizontal: screenHorizontal,
    vertical: screenVertical,
  );

  static const EdgeInsets cardInsets = EdgeInsets.all(cardPadding);
}
