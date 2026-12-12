import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../backend/backend_gateway.dart';
import '../../utils/formatters.dart';
import 'chart_theme.dart';

/// On-chain wallet cluster graph, ported from the website's SVG on
/// `src/app/onchain/page.tsx` (600 × 220 viewBox, scaled to the card width).
class ClusterGraph extends StatefulWidget {
  const ClusterGraph({required this.graph, super.key});

  final ClusterGraphOut graph;

  @override
  State<ClusterGraph> createState() => _ClusterGraphState();
}

class _ClusterGraphState extends State<ClusterGraph> {
  int? _selected;

  @override
  void didUpdateWidget(covariant ClusterGraph old) {
    super.didUpdateWidget(old);
    if (old.graph != widget.graph) _selected = null;
  }

  List<_NodePosition> _positions(double width) {
    final scale = width / 600;
    final nodes = widget.graph.nodes.take(6).toList();
    if (nodes.isEmpty) return const [];
    return [
      for (var i = 0; i < nodes.length; i++)
        _NodePosition(
          node: nodes[i],
          center: Offset(
            300 * scale +
                math.cos(i / nodes.length * math.pi * 2) * 165 * scale,
            110 * scale + math.sin(i / nodes.length * math.pi * 2) * 75 * scale,
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = ChartColors.of(context);
    final walletCount = widget.graph.nodes.length;
    return Semantics(
      label: 'Observed wallet transfer graph, $walletCount connected wallets',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final height = width * 220 / 600;
          final positions = _positions(width);
          return GestureDetector(
            onTapUp: (details) {
              int? hit;
              for (var i = 0; i < positions.length; i++) {
                if ((positions[i].center - details.localPosition).distance <
                    math.max(20, width / 30)) {
                  hit = i;
                  break;
                }
              }
              setState(() => _selected = hit == _selected ? null : hit);
            },
            child: Container(
              decoration: BoxDecoration(
                color: colors.surfaceAlt,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: colors.border),
              ),
              child: Stack(
                children: [
                  SizedBox(
                    width: width,
                    height: height,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _ClusterGraphPainter(
                          graph: widget.graph,
                          positions: positions,
                          colors: colors,
                          scale: width / 600,
                          selected: _selected,
                        ),
                      ),
                    ),
                  ),
                  if (_selected != null && _selected! < positions.length)
                    Positioned(
                      left: (positions[_selected!].center.dx + 16).clamp(
                        0,
                        math.max(0, width - 170),
                      ),
                      top: (positions[_selected!].center.dy + 10).clamp(
                        0,
                        math.max(0, height - 52),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: colors.tooltipBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: colors.tooltipBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              positions[_selected!].node.label ??
                                  'Unknown identity',
                              style: TextStyle(
                                fontFamily: 'HankenGrotesk',
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: colors.textPrimary,
                              ),
                            ),
                            Text(
                              shortenHash(positions[_selected!].node.id),
                              style: TextStyle(
                                fontFamily: 'AzeretMono',
                                fontSize: 9,
                                color: colors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _NodePosition {
  const _NodePosition({required this.node, required this.center});

  final WalletGraphNode node;
  final Offset center;
}

class _ClusterGraphPainter extends CustomPainter {
  _ClusterGraphPainter({
    required this.graph,
    required this.positions,
    required this.colors,
    required this.scale,
    this.selected,
  });

  final ClusterGraphOut graph;
  final List<_NodePosition> positions;
  final ChartColors colors;
  final double scale;
  final int? selected;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final centerRadius = 24 * scale;
    final nodeRadius = 14 * scale;

    final linePaint = Paint()
      ..color = colors.borderStrong
      ..strokeWidth = 1.5;
    for (final pos in positions) {
      canvas.drawLine(center, pos.center, linePaint);
    }

    canvas.drawCircle(
      center,
      centerRadius,
      Paint()..color = colors.primary.withValues(alpha: 0.25),
    );
    canvas.drawCircle(
      center,
      centerRadius,
      Paint()
        ..color = colors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    _label(
      canvas,
      shortenHash(graph.centerAddress ?? 'center', head: 6, tail: 4),
      center + Offset(0, 3 * scale),
      colors.textPrimary,
      10 * scale,
      center: true,
    );

    for (var i = 0; i < positions.length; i++) {
      final pos = positions[i];
      final isSelected = selected == i;
      canvas.drawCircle(
        pos.center,
        nodeRadius,
        Paint()..color = colors.surface,
      );
      canvas.drawCircle(
        pos.center,
        nodeRadius,
        Paint()
          ..color = isSelected ? colors.primary : colors.info
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      _label(
        canvas,
        pos.node.label ?? 'Unknown identity',
        pos.center + Offset(0, nodeRadius + 6 * scale),
        colors.textSecondary,
        9 * scale,
        center: true,
      );
    }
  }

  void _label(
    Canvas canvas,
    String text,
    Offset at,
    Color color,
    double size, {
    bool center = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: size),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: 140 * scale);
    painter.paint(canvas, center ? at - Offset(painter.width / 2, 0) : at);
  }

  @override
  bool shouldRepaint(covariant _ClusterGraphPainter old) =>
      old.graph != graph ||
      old.colors != colors ||
      old.scale != scale ||
      old.selected != selected;
}
