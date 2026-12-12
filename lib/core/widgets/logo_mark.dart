import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import 'brand_text.dart';

/// The provided QuantaChain brand mark (`assets/branding/logo_mark.svg`),
/// tinted `positive` in dark mode and `primary` in light mode.
class QuantaChainMark extends StatelessWidget {
  const QuantaChainMark({this.size = 28, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SvgPicture.asset(
      'assets/branding/logo_mark.svg',
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(
        context.isDarkTheme ? c.positive : c.primary,
        BlendMode.srcIn,
      ),
    );
  }
}

/// Mark + "quantachain" wordmark in Prosto One.
class QuantaChainLogo extends StatelessWidget {
  const QuantaChainLogo({this.size = 28, this.showWordmark = true, super.key});

  final double size;
  final bool showWordmark;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        QuantaChainMark(size: size),
        if (showWordmark) ...[
          const SizedBox(width: 8),
          BrandText(
            style: TextStyle(
              fontFamily: AppText.logoFamily,
              fontSize: size * 0.62,
              color: c.textPrimary,
              letterSpacing: -0.035,
              height: 1,
            ),
            chainColor: c.primary,
          ),
        ],
      ],
    );
  }
}
