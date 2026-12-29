import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'dashboard_models.dart';
import 'dashboard_widgets.dart';

/// Nice round axis steps: 1, 2, 2.5, 5 or 10 times a power of ten.
double _niceStep(double raw) {
  if (raw <= 0) return 1;
  final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  final norm = raw / mag;
  final nice = norm <= 1
      ? 1
      : norm <= 2
          ? 2
          : norm <= 2.5
              ? 2.5
              : norm <= 5
                  ? 5
                  : 10;
  return nice * mag;
}

String _axisLabel(double v) =>
    v == v.roundToDouble() ? formatNumber(v) : v.toStringAsFixed(1);

/// Line chart with a soft filled area, y-axis labels and month labels.
class LineAreaChart extends StatelessWidget {
  final List<double> values;
  final List<String> labels;
  final double height;

  const LineAreaChart({
    super.key,
    required this.values,
    required this.labels,
    this.height = 190,
  });

  @override
  Widget build(BuildContext context) {
    final maxValue = values.reduce(math.max);
    final step = _niceStep(maxValue / 5);
    final yMax = (maxValue / step).ceil() * step;
    final ticks = [
      for (var t = step; t <= yMax + step / 1000; t += step) t,
    ];

    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _LineAreaPainter(
          values: values,
          labels: labels,
          ticks: ticks,
          yMax: yMax,
        ),
      ),
    );
  }
}

class _LineAreaPainter extends CustomPainter {
  final List<double> values;
  final List<String> labels;
  final List<double> ticks;
  final double yMax;

  _LineAreaPainter({
    required this.values,
    required this.labels,
    required this.ticks,
    required this.yMax,
  });

  void _text(
    Canvas canvas,
    String text,
    Offset anchor, {
    required bool rightAlign,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(fontSize: 9.5, color: AppColors.textGrey),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = rightAlign ? anchor.dx - tp.width : anchor.dx - tp.width / 2;
    final dy = rightAlign ? anchor.dy - tp.height / 2 : anchor.dy;
    tp.paint(canvas, Offset(dx, dy));
  }

  @override
  void paint(Canvas canvas, Size size) {
    const left = 46.0, right = 8.0, top = 8.0, bottom = 24.0;
    final chart = Rect.fromLTRB(left, top, size.width - right, size.height - bottom);

    double yFor(double v) => chart.bottom - (v / yMax) * chart.height;
    double xFor(int i) =>
        values.length == 1 ? chart.center.dx : chart.left + i * chart.width / (values.length - 1);

    // grid lines + y labels
    final grid = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1;
    for (final t in ticks) {
      final y = yFor(t);
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), grid);
      _text(canvas, _axisLabel(t), Offset(chart.left - 6, y), rightAlign: true);
    }
    canvas.drawLine(Offset(chart.left, chart.bottom), Offset(chart.right, chart.bottom), grid);

    // line + area
    final points = [for (var i = 0; i < values.length; i++) Offset(xFor(i), yFor(values[i]))];
    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      line.lineTo(p.dx, p.dy);
    }
    final area = Path.from(line)
      ..lineTo(points.last.dx, chart.bottom)
      ..lineTo(points.first.dx, chart.bottom)
      ..close();

    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.green.withValues(alpha: 0.28),
            AppColors.green.withValues(alpha: 0.02),
          ],
        ).createShader(chart),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = AppColors.green
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    final dot = Paint()..color = AppColors.green;
    for (final p in points) {
      canvas.drawCircle(p, 3, dot);
    }

    // x labels
    for (var i = 0; i < labels.length && i < points.length; i++) {
      _text(canvas, labels[i], Offset(points[i].dx, chart.bottom + 7), rightAlign: false);
    }
  }

  @override
  bool shouldRepaint(covariant _LineAreaPainter old) =>
      old.values != values || old.labels != labels || old.yMax != yMax;
}

/// Donut chart with a text in the middle (e.g. "70%").
class DonutChart extends StatelessWidget {
  final List<DistributionSlice> slices;
  final String centerText;
  final double size;

  const DonutChart({
    super.key,
    required this.slices,
    required this.centerText,
    this.size = 112,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _DonutPainter(slices),
        child: Center(
          child: Text(
            centerText,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.dark,
            ),
          ),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<DistributionSlice> slices;
  _DonutPainter(this.slices);

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 20.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final total = slices.fold<double>(0, (sum, s) => sum + s.percent);
    if (total <= 0) return;

    var start = -math.pi / 2;
    for (final s in slices) {
      final sweep = s.percent / total * 2 * math.pi;
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..color = s.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => old.slices != slices;
}
