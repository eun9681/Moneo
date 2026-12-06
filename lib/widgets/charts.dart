library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';
import '../util/format.dart';

class DonutSegment {
  const DonutSegment({required this.value, required this.color});

  final double value;
  final Color color;
}

double _segmentTotal(List<DonutSegment> segments) {
  double total = 0.0;
  for (final segment in segments) {
    total += segment.value;
  }
  return total;
}

// 도넛 그래프
class DonutChart extends StatelessWidget {
  const DonutChart({
    super.key,
    required this.segments,
    required this.center,
    this.size = 180,
    this.thickness = 26,
    this.selected,
    this.onTap,
  });

  final List<DonutSegment> segments;
  final Widget center;
  final double size;
  final double thickness;
  final int? selected;
  final ValueChanged<int>? onTap;

  int? _hit(Offset tapPosition) {
    final chartCenter = Offset(size / 2, size / 2);
    final distanceFromCenter = (tapPosition - chartCenter).distance;
    final ringRadius = (size - thickness) / 2;
    if ((distanceFromCenter - ringRadius).abs() > thickness / 2 + 4) {
      return null;
    }
    final xFromCenter = tapPosition.dx - chartCenter.dx;
    final yFromCenter = tapPosition.dy - chartCenter.dy;
    double tapAngle = math.atan2(yFromCenter, xFromCenter) + math.pi / 2;
    if (tapAngle < 0) {
      tapAngle += 2 * math.pi;
    }
    final total = _segmentTotal(segments);
    double segmentEnd = 0.0;
    for (int index = 0; index < segments.length; index++) {
      segmentEnd += segments[index].value / total * 2 * math.pi;
      if (tapAngle <= segmentEnd) {
        return index;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final selectSegment = onTap;
    GestureTapUpCallback? handleTap;
    if (selectSegment != null) {
      handleTap = (details) {
        final index = _hit(details.localPosition);
        if (index != null) {
          selectSegment(index);
        }
      };
    }
    return SizedBox(
      width: size,
      height: size,
      child: GestureDetector(
        onTapUp: handleTap,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: Size.square(size),
              painter: _DonutPainter(segments, thickness, selected),
            ),
            center,
          ],
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.segments, this.thickness, this.selected);

  final List<DonutSegment> segments;
  final double thickness;
  final int? selected;

  @override
  void paint(Canvas canvas, Size size) {
    final total = _segmentTotal(segments);
    final radius = (size.width - thickness) / 2;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: radius,
    );
    if (total <= 0) {
      canvas.drawCircle(
        rect.center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = thickness
          ..color = MoneoColors.background,
      );
      return;
    }
    // stroke-dasharray="len-2" → 조각 끝마다 2px 틈
    final gap = segments.length > 1 ? 2 / radius : 0.0;
    double startAngle = -math.pi / 2;
    for (int index = 0; index < segments.length; index++) {
      final segment = segments[index];
      final sweepAngle = segment.value / total * 2 * math.pi;
      double strokeWidth = thickness;
      Color segmentColor = segment.color;
      if (selected == index) {
        strokeWidth += 6;
      } else if (selected != null) {
        segmentColor = segmentColor.withValues(alpha: .25);
      }
      canvas.drawArc(
        rect,
        startAngle,
        math.max(0, sweepAngle - gap),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..color = segmentColor,
      );
      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.segments != segments || old.selected != selected;
}

class TrendBar {
  const TrendBar({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final int value;
  final bool highlight;
}

// 월별 소비 추이 막대 그래프
class TrendBarChart extends StatelessWidget {
  const TrendBarChart({super.key, required this.bars, this.average});

  final List<TrendBar> bars;
  final int? average;

  static const _barArea = 120.0;
  static Widget _label(String text, TextStyle style) {
    return SizedBox(
      height: 16,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(text, style: style),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    int maxValue = math.max(0, average ?? 0);
    for (final bar in bars) {
      if (bar.value > maxValue) {
        maxValue = bar.value;
      }
    }
    double barHeight(int value) {
      if (maxValue == 0) {
        return 0;
      }
      return value / maxValue * _barArea;
    }

    return SizedBox(
      height: 170,
      child: Stack(
        children: [
          if (average != null && average! > 0)
            Positioned(
              left: 0,
              right: 0,
              // 월 이름(16) + 간격(4)
              bottom: 20 + barHeight(average!),
              child: CustomPaint(
                size: const Size(double.infinity, 2),
                painter: _DashPainter(),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final bar in bars)
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      _label(
                        bar.value == 0 ? '-' : manwon(bar.value),
                        bar.highlight
                            ? MoneoText.c12b.copyWith(color: MoneoColors.wine)
                            : MoneoText.c12.copyWith(color: MoneoColors.t70),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        width: 28,
                        height: math.max(
                          bar.value > 0 ? 2.0 : 0.0,
                          barHeight(bar.value),
                        ),
                        decoration: BoxDecoration(
                          color: bar.highlight
                              ? MoneoColors.primary
                              : MoneoColors.navy,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(6),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      _label(
                        bar.label,
                        bar.highlight
                            ? MoneoText.c12b
                            : MoneoText.c12.copyWith(color: MoneoColors.t70),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = MoneoColors.sky
      ..strokeWidth = 2;
    for (double x = 0; x < size.width; x += 10) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(math.min(x + 6, size.width), 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => false;
}

// 점선 범례 조각
class DashLegend extends StatelessWidget {
  const DashLegend({super.key});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(14, 2), painter: _DashPainter());
}
