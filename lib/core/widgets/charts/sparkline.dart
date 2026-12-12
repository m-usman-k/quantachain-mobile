import 'dart:math' as math;

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';

import 'chart_theme.dart';

/// Home hero sparkline, ported from the website's `buildSparkGeometry`.
class Sparkline extends StatelessWidget {
  const Sparkline({required this.values, this.chartHeight = 112, super.key});

  final List<Decimal> values;
  final double chartHeight;

  @override
  Widget build(BuildContext context) {
    final colors = ChartColors.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.rail,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: SizedBox(
        height: chartHeight,
        width: double.infinity,
        child: values.length < 2
            ? Center(
                child: Text(
                  'Loading live 15m curve…',
                  style: TextStyle(
                    fontFamily: 'AzeretMono',
                    fontSize: 12,
                    color: colors.textMuted,
                  ),
                ),
              )
            : RepaintBoundary(
                child: CustomPaint(
                  painter: _SparkPainter(
                    values: values.map((v) => v.toDouble()).toList(),
                    lineColor: colors.primary,
                    dotColor: colors.tokens.accentText,
                  ),
                ),
              ),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter({
    required this.values,
    required this.lineColor,
    required this.dotColor,
  });

  final List<double> values;
  final Color lineColor;
  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final span = (maxV - minV) == 0 ? 1.0 : (maxV - minV);
    const padY = 10.0;
    final usableH = size.height - padY * 2;

    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = i / (values.length - 1) * size.width;
      final y = padY + (1 - (values[i] - minV) / span) * usableH;
      points.add(Offset(x, y));
    }

    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      line.lineTo(point.dx, point.dy);
    }
    final area = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            lineColor.withValues(alpha: 0.28),
            lineColor.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(points.last, 4, Paint()..color = dotColor);
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) =>
      old.values != values ||
      old.lineColor != lineColor ||
      old.dotColor != dotColor;
}
