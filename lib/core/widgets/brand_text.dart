import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Builds the "QuantaChain" brand span: capital Q and C, with "Chain" in the
/// primary colour.
TextSpan brandTextSpan(
  BuildContext context, {
  TextStyle? style,
  Color? chainColor,
}) {
  final colors = context.colors;
  final base = style ?? const TextStyle();
  return TextSpan(
    style: base,
    children: [
      const TextSpan(text: 'Quanta'),
      TextSpan(
        text: 'Chain',
        style: base.copyWith(color: chainColor ?? colors.primary),
      ),
    ],
  );
}

/// The QuantaChain wordmark with "Chain" tinted primary.
class BrandText extends StatelessWidget {
  const BrandText({this.style, this.chainColor, this.textAlign, super.key});

  final TextStyle? style;
  final Color? chainColor;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      brandTextSpan(context, style: style, chainColor: chainColor),
      textAlign: textAlign ?? TextAlign.start,
      semanticsLabel: 'QuantaChain',
    );
  }
}
