import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/domain.dart';

/// Predefined modern, harmonious color palette for spreadsheet charts.
const List<Color> kChartPalette = [
  Color(0xFF2B579A), // Corporate Blue
  Color(0xFFED7D31), // Warm Amber
  Color(0xFF70AD47), // Fresh Green
  Color(0xFFFFC000), // Gold
  Color(0xFF5B9BD5), // Sky Blue
  Color(0xFF9E480E), // Russet
  Color(0xFF636363), // Slate
  Color(0xFF41719C), // Steel
];

/// Custom painter that renders spreadsheet chart types (Column, Bar, Line, Pie)
/// dynamically reading values from the [worksheet].
class SheetChartPainter extends CustomPainter {
  const SheetChartPainter({required this.worksheet, required this.chart});

  final Worksheet worksheet;
  final SheetChart chart;

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Draw chart container card
    final cardRect = Offset.zero & size;
    final bgPaint = Paint()..color = Colors.white;
    final borderPaint = Paint()
      ..color = AppColors.neutralBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final rrect = RRect.fromRectAndRadius(cardRect, const Radius.circular(6));
    canvas.drawRRect(rrect, bgPaint);
    canvas.drawRRect(rrect, borderPaint);

    // 2. Extract live chart data from worksheet
    final data = ChartDataExtractor.extract(
      worksheet,
      chart.sourceRange,
      hasSeriesHeaders: chart.hasSeriesHeaders,
      hasCategoryLabels: chart.hasCategoryLabels,
      type: chart.type,
    );

    // 3. Draw Title
    _drawTitle(canvas, size, chart.title);

    // If data invalid, draw informative error message
    if (!data.isValid) {
      _drawErrorMessage(
        canvas,
        size,
        data.validationError ?? 'No valid data to plot in selected range.',
      );
      return;
    }

    final topPadding = chart.title.isNotEmpty ? 40.0 : 20.0;
    const bottomPadding = 32.0;
    const leftPadding = 50.0;
    const rightPadding = 20.0;

    // Available plot area
    final plotRect = Rect.fromLTRB(
      leftPadding,
      topPadding,
      size.width - rightPadding,
      size.height - bottomPadding - (chart.showLegend ? 24.0 : 0.0),
    );

    if (plotRect.width <= 10 || plotRect.height <= 10) return;

    // 4. Draw Legend
    if (chart.showLegend) {
      final legendY = size.height - bottomPadding + 4.0;
      _drawLegend(canvas, size, data, legendY);
    }

    // 5. Draw specific chart type
    switch (chart.type) {
      case ChartType.column:
        _drawColumnChart(canvas, plotRect, data);
        break;
      case ChartType.bar:
        _drawBarChart(canvas, plotRect, data);
        break;
      case ChartType.line:
        _drawLineChart(canvas, plotRect, data);
        break;
      case ChartType.pie:
        _drawPieChart(canvas, plotRect, data);
        break;
      case ChartType.area:
        _drawAreaChart(canvas, plotRect, data);
        break;
      case ChartType.doughnut:
        _drawDoughnutChart(canvas, plotRect, data);
        break;
      case ChartType.scatter:
        _drawScatterChart(canvas, plotRect, data);
        break;
      case ChartType.combo:
        _drawComboChart(canvas, plotRect, data);
        break;
    }
  }

  void _drawTitle(Canvas canvas, Size size, String title) {
    if (title.isEmpty) return;
    final tp = TextPainter(
      text: TextSpan(
        text: title,
        style: const TextStyle(
          fontFamily: AppTypography.uiFontFamily,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '...',
    )..layout(maxWidth: size.width - 32);

    tp.paint(canvas, Offset((size.width - tp.width) / 2, 12));
  }

  void _drawErrorMessage(Canvas canvas, Size size, String message) {
    final tp = TextPainter(
      text: TextSpan(
        text: message,
        style: const TextStyle(
          fontFamily: AppTypography.uiFontFamily,
          fontSize: 12,
          color: AppColors.textSecondary,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 3,
    )..layout(maxWidth: size.width - 40);

    tp.paint(
      canvas,
      Offset((size.width - tp.width) / 2, (size.height - tp.height) / 2),
    );
  }

  void _drawLegend(Canvas canvas, Size size, ChartData data, double y) {
    final items = <MapEntry<String, Color>>[];

    if (chart.type == ChartType.pie || chart.type == ChartType.doughnut) {
      for (var i = 0; i < data.categories.length; i++) {
        items.add(
          MapEntry(data.categories[i], kChartPalette[i % kChartPalette.length]),
        );
      }
    } else {
      for (var i = 0; i < data.series.length; i++) {
        items.add(
          MapEntry(
            data.series[i].name,
            kChartPalette[i % kChartPalette.length],
          ),
        );
      }
    }

    if (items.isEmpty) return;

    var currentX = 24.0;
    for (final item in items) {
      if (currentX >= size.width - 40) break;

      // Color swatch
      final swatchPaint = Paint()..color = item.value;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(currentX, y + 2, 10, 10),
          const Radius.circular(2),
        ),
        swatchPaint,
      );
      currentX += 14.0;

      // Label
      final tp = TextPainter(
        text: TextSpan(
          text: item.key,
          style: const TextStyle(
            fontFamily: AppTypography.uiFontFamily,
            fontSize: 10,
            color: AppColors.textSecondary,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();

      tp.paint(canvas, Offset(currentX, y));
      currentX += tp.width + 16.0;
    }
  }

  // ---------------------------------------------------------------------------
  // 1. Column Chart (Vertical Bars)
  // ---------------------------------------------------------------------------
  void _drawColumnChart(Canvas canvas, Rect plotRect, ChartData data) {
    final (minVal, maxVal) = _calculateMinMax(data);
    _drawHorizontalGridlines(canvas, plotRect, minVal, maxVal);

    final catCount = data.categories.length;
    final seriesCount = data.series.length;
    if (catCount == 0 || seriesCount == 0) return;

    final groupWidth = plotRect.width / catCount;
    final barPadding = math.min(groupWidth * 0.15, 8.0);
    final availableBarSpace = groupWidth - (barPadding * 2);
    final barWidth = (availableBarSpace / seriesCount).clamp(4.0, 32.0);

    final zeroY = _getYForValue(0, minVal, maxVal, plotRect);

    for (var catIdx = 0; catIdx < catCount; catIdx++) {
      final groupLeft = plotRect.left + (catIdx * groupWidth) + barPadding;

      for (var seriesIdx = 0; seriesIdx < seriesCount; seriesIdx++) {
        final val = data.series[seriesIdx].values[catIdx];
        if (val == null) continue;

        final barLeft = groupLeft + (seriesIdx * barWidth);
        final barY = _getYForValue(val, minVal, maxVal, plotRect);

        final top = math.min(zeroY, barY);
        final bottom = math.max(zeroY, barY);
        final barRect = Rect.fromLTRB(
          barLeft,
          top,
          barLeft + barWidth - 2,
          bottom,
        );

        final barPaint = Paint()
          ..color = kChartPalette[seriesIdx % kChartPalette.length];
        canvas.drawRRect(
          RRect.fromRectAndRadius(barRect, const Radius.circular(2)),
          barPaint,
        );
      }

      // Category label below X-axis
      _drawXAxisLabel(
        canvas,
        data.categories[catIdx],
        groupLeft + (availableBarSpace / 2),
        plotRect.bottom + 6,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // 2. Bar Chart (Horizontal Bars)
  // ---------------------------------------------------------------------------
  void _drawBarChart(Canvas canvas, Rect plotRect, ChartData data) {
    final (minVal, maxVal) = _calculateMinMax(data);
    _drawVerticalGridlines(canvas, plotRect, minVal, maxVal);

    final catCount = data.categories.length;
    final seriesCount = data.series.length;
    if (catCount == 0 || seriesCount == 0) return;

    final groupHeight = plotRect.height / catCount;
    final barPadding = math.min(groupHeight * 0.15, 6.0);
    final availableBarSpace = groupHeight - (barPadding * 2);
    final barHeight = (availableBarSpace / seriesCount).clamp(4.0, 28.0);

    final zeroX = _getXForValue(0, minVal, maxVal, plotRect);

    for (var catIdx = 0; catIdx < catCount; catIdx++) {
      final groupTop = plotRect.top + (catIdx * groupHeight) + barPadding;

      for (var seriesIdx = 0; seriesIdx < seriesCount; seriesIdx++) {
        final val = data.series[seriesIdx].values[catIdx];
        if (val == null) continue;

        final barTop = groupTop + (seriesIdx * barHeight);
        final barX = _getXForValue(val, minVal, maxVal, plotRect);

        final left = math.min(zeroX, barX);
        final right = math.max(zeroX, barX);
        final barRect = Rect.fromLTRB(
          left,
          barTop,
          right,
          barTop + barHeight - 2,
        );

        final barPaint = Paint()
          ..color = kChartPalette[seriesIdx % kChartPalette.length];
        canvas.drawRRect(
          RRect.fromRectAndRadius(barRect, const Radius.circular(2)),
          barPaint,
        );
      }

      // Category label along left Y-axis
      _drawYAxisCategoryLabel(
        canvas,
        data.categories[catIdx],
        plotRect.left - 6,
        groupTop + (availableBarSpace / 2),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // 3. Line Chart
  // ---------------------------------------------------------------------------
  void _drawLineChart(Canvas canvas, Rect plotRect, ChartData data) {
    final (minVal, maxVal) = _calculateMinMax(data);
    _drawHorizontalGridlines(canvas, plotRect, minVal, maxVal);

    final catCount = data.categories.length;
    if (catCount == 0) return;

    final xStep = catCount > 1
        ? plotRect.width / (catCount - 1)
        : plotRect.width;

    for (var seriesIdx = 0; seriesIdx < data.series.length; seriesIdx++) {
      final series = data.series[seriesIdx];
      final color = kChartPalette[seriesIdx % kChartPalette.length];

      final linePaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      final dotPaint = Paint()..color = color;
      final whitePaint = Paint()..color = Colors.white;

      final path = Path();
      bool firstPoint = true;

      for (var catIdx = 0; catIdx < catCount; catIdx++) {
        final val = series.values[catIdx];
        if (val == null) continue;

        final x = catCount > 1
            ? plotRect.left + (catIdx * xStep)
            : plotRect.center.dx;
        final y = _getYForValue(val, minVal, maxVal, plotRect);

        if (firstPoint) {
          path.moveTo(x, y);
          firstPoint = false;
        } else {
          path.lineTo(x, y);
        }

        // Draw point marker
        canvas.drawCircle(Offset(x, y), 4.0, whitePaint);
        canvas.drawCircle(Offset(x, y), 3.0, dotPaint);
      }

      canvas.drawPath(path, linePaint);
    }

    // Category labels along X-axis
    for (var catIdx = 0; catIdx < catCount; catIdx++) {
      final x = catCount > 1
          ? plotRect.left + (catIdx * xStep)
          : plotRect.center.dx;
      _drawXAxisLabel(canvas, data.categories[catIdx], x, plotRect.bottom + 6);
    }
  }

  // ---------------------------------------------------------------------------
  // 4. Pie Chart
  // ---------------------------------------------------------------------------
  void _drawPieChart(Canvas canvas, Rect plotRect, ChartData data) {
    if (data.series.isEmpty) return;
    final firstSeries = data.series.first;
    final values = firstSeries.values;

    final validEntries = <MapEntry<int, double>>[];
    double total = 0;
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (v != null && v > 0) {
        validEntries.add(MapEntry(i, v));
        total += v;
      }
    }

    if (total <= 0) return;

    final center = plotRect.center;
    final radius = math.min(plotRect.width, plotRect.height) / 2.2;
    final pieRect = Rect.fromCircle(center: center, radius: radius);

    var startAngle = -math.pi / 2; // 12 o'clock

    for (final entry in validEntries) {
      final idx = entry.key;
      final val = entry.value;
      final sweepAngle = (val / total) * 2 * math.pi;

      final paint = Paint()
        ..color = kChartPalette[idx % kChartPalette.length]
        ..style = PaintingStyle.fill;

      canvas.drawArc(pieRect, startAngle, sweepAngle, true, paint);

      // Thin separator line between slices
      final separatorPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawArc(pieRect, startAngle, sweepAngle, true, separatorPaint);

      startAngle += sweepAngle;
    }
  }

  // ---------------------------------------------------------------------------
  // 5. Area Chart
  // ---------------------------------------------------------------------------
  void _drawAreaChart(Canvas canvas, Rect plotRect, ChartData data) {
    final (minVal, maxVal) = _calculateMinMax(data);
    _drawHorizontalGridlines(canvas, plotRect, minVal, maxVal);

    final catCount = data.categories.length;
    if (catCount == 0) return;

    final xStep = catCount > 1
        ? plotRect.width / (catCount - 1)
        : plotRect.width;

    final zeroY = _getYForValue(0.0, minVal, maxVal, plotRect);

    for (var seriesIdx = 0; seriesIdx < data.series.length; seriesIdx++) {
      final series = data.series[seriesIdx];
      final color = kChartPalette[seriesIdx % kChartPalette.length];

      final fillPaint = Paint()
        ..color = color.withValues(alpha: 0.3)
        ..style = PaintingStyle.fill;

      final linePaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      final path = Path();
      final linePath = Path();
      bool firstPoint = true;
      double lastX = plotRect.left;

      for (var catIdx = 0; catIdx < catCount; catIdx++) {
        final val = series.values[catIdx];
        if (val == null) continue;

        final x = catCount > 1
            ? plotRect.left + (catIdx * xStep)
            : plotRect.center.dx;
        final y = _getYForValue(val, minVal, maxVal, plotRect);

        if (firstPoint) {
          path.moveTo(x, zeroY);
          path.lineTo(x, y);
          linePath.moveTo(x, y);
          firstPoint = false;
        } else {
          path.lineTo(x, y);
          linePath.lineTo(x, y);
        }
        lastX = x;

        canvas.drawCircle(Offset(x, y), 3.0, Paint()..color = color);
      }

      if (!firstPoint) {
        path.lineTo(lastX, zeroY);
        path.close();
        canvas.drawPath(path, fillPaint);
        canvas.drawPath(linePath, linePaint);
      }
    }

    // Category labels along X-axis
    for (var catIdx = 0; catIdx < catCount; catIdx++) {
      final x = catCount > 1
          ? plotRect.left + (catIdx * xStep)
          : plotRect.center.dx;
      _drawXAxisLabel(canvas, data.categories[catIdx], x, plotRect.bottom + 6);
    }
  }

  // ---------------------------------------------------------------------------
  // 6. Doughnut Chart
  // ---------------------------------------------------------------------------
  void _drawDoughnutChart(Canvas canvas, Rect plotRect, ChartData data) {
    if (data.series.isEmpty) return;
    final firstSeries = data.series.first;
    final values = firstSeries.values;

    final validEntries = <MapEntry<int, double>>[];
    double total = 0;
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (v != null && v > 0) {
        validEntries.add(MapEntry(i, v));
        total += v;
      }
    }

    if (total <= 0) return;

    final center = plotRect.center;
    final outerRadius = math.min(plotRect.width, plotRect.height) / 2.2;
    final innerRadius = outerRadius * 0.55;
    final pieRect = Rect.fromCircle(center: center, radius: outerRadius);

    var startAngle = -math.pi / 2; // 12 o'clock

    for (final entry in validEntries) {
      final idx = entry.key;
      final val = entry.value;
      final sweepAngle = (val / total) * 2 * math.pi;

      final paint = Paint()
        ..color = kChartPalette[idx % kChartPalette.length]
        ..style = PaintingStyle.fill;

      canvas.drawArc(pieRect, startAngle, sweepAngle, true, paint);

      final separatorPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawArc(pieRect, startAngle, sweepAngle, true, separatorPaint);

      startAngle += sweepAngle;
    }

    // Hollow cutout for doughnut center
    final holePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, innerRadius, holePaint);

    final holeBorder = Paint()
      ..color = AppColors.neutralBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawCircle(center, innerRadius, holeBorder);
  }

  // ---------------------------------------------------------------------------
  // 7. Scatter Chart
  // ---------------------------------------------------------------------------
  void _drawScatterChart(Canvas canvas, Rect plotRect, ChartData data) {
    final (minVal, maxVal) = _calculateMinMax(data);
    _drawHorizontalGridlines(canvas, plotRect, minVal, maxVal);

    final catCount = data.categories.length;
    if (catCount == 0) return;

    final xStep = catCount > 1
        ? plotRect.width / (catCount - 1)
        : plotRect.width;

    // Draw vertical gridlines
    final gridPaint = Paint()
      ..color = Colors.grey.shade200
      ..strokeWidth = 1.0;
    for (var i = 0; i < catCount; i++) {
      final x = catCount > 1 ? plotRect.left + (i * xStep) : plotRect.center.dx;
      canvas.drawLine(
        Offset(x, plotRect.top),
        Offset(x, plotRect.bottom),
        gridPaint,
      );
    }

    for (var seriesIdx = 0; seriesIdx < data.series.length; seriesIdx++) {
      final series = data.series[seriesIdx];
      final color = kChartPalette[seriesIdx % kChartPalette.length];

      final pointPaint = Paint()
        ..color = color
        ..style = PaintingStyle.fill;
      final pointBorder = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;

      for (var catIdx = 0; catIdx < catCount; catIdx++) {
        final val = series.values[catIdx];
        if (val == null) continue;

        final x = catCount > 1
            ? plotRect.left + (catIdx * xStep)
            : plotRect.center.dx;
        final y = _getYForValue(val, minVal, maxVal, plotRect);

        canvas.drawCircle(Offset(x, y), 5.0, pointPaint);
        canvas.drawCircle(Offset(x, y), 5.0, pointBorder);
      }
    }

    // Category labels along X-axis
    for (var catIdx = 0; catIdx < catCount; catIdx++) {
      final x = catCount > 1
          ? plotRect.left + (catIdx * xStep)
          : plotRect.center.dx;
      _drawXAxisLabel(canvas, data.categories[catIdx], x, plotRect.bottom + 6);
    }
  }

  // ---------------------------------------------------------------------------
  // 8. Combo Chart (Column + Line)
  // ---------------------------------------------------------------------------
  void _drawComboChart(Canvas canvas, Rect plotRect, ChartData data) {
    final (minVal, maxVal) = _calculateMinMax(data);
    _drawHorizontalGridlines(canvas, plotRect, minVal, maxVal);

    final catCount = data.categories.length;
    if (catCount == 0) return;

    final groupWidth = plotRect.width / catCount;
    final columnSeriesCount = math.max(1, data.series.length - 1);
    const barPadding = 4.0;
    final barWidth = math.max(
      4.0,
      (groupWidth - (barPadding * 2)) / columnSeriesCount,
    );

    // 1. Draw Columns for series 0 .. N-2
    for (var seriesIdx = 0; seriesIdx < columnSeriesCount; seriesIdx++) {
      final series = data.series[seriesIdx];
      final color = kChartPalette[seriesIdx % kChartPalette.length];
      final paint = Paint()..color = color;

      for (var catIdx = 0; catIdx < catCount; catIdx++) {
        final val = series.values[catIdx];
        if (val == null) continue;

        final groupLeft = plotRect.left + (catIdx * groupWidth);
        final barLeft = groupLeft + barPadding + (seriesIdx * barWidth);
        final barY = _getYForValue(val, minVal, maxVal, plotRect);
        final zeroY = _getYForValue(0.0, minVal, maxVal, plotRect);

        final rect = Rect.fromLTRB(
          barLeft,
          math.min(barY, zeroY),
          barLeft + barWidth - 2.0,
          math.max(barY, zeroY),
        );
        canvas.drawRect(rect, paint);
      }
    }

    // 2. Draw Line on top for the last series
    if (data.series.length > 1) {
      final lineSeries = data.series.last;
      final lineColor =
          kChartPalette[(data.series.length - 1) % kChartPalette.length];

      final linePaint = Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      final path = Path();
      bool firstPoint = true;

      for (var catIdx = 0; catIdx < catCount; catIdx++) {
        final val = lineSeries.values[catIdx];
        if (val == null) continue;

        final x = plotRect.left + (catIdx * groupWidth) + (groupWidth / 2);
        final y = _getYForValue(val, minVal, maxVal, plotRect);

        if (firstPoint) {
          path.moveTo(x, y);
          firstPoint = false;
        } else {
          path.lineTo(x, y);
        }

        canvas.drawCircle(Offset(x, y), 4.0, Paint()..color = Colors.white);
        canvas.drawCircle(Offset(x, y), 3.0, Paint()..color = lineColor);
      }

      canvas.drawPath(path, linePaint);
    }

    // Category labels
    for (var catIdx = 0; catIdx < catCount; catIdx++) {
      final x = plotRect.left + (catIdx * groupWidth) + (groupWidth / 2);
      _drawXAxisLabel(canvas, data.categories[catIdx], x, plotRect.bottom + 6);
    }
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------
  (double, double) _calculateMinMax(ChartData data) {
    double minVal = 0.0;
    double maxVal = 10.0;
    bool hasData = false;

    for (final s in data.series) {
      for (final v in s.values) {
        if (v != null) {
          if (!hasData) {
            minVal = v;
            maxVal = v;
            hasData = true;
          } else {
            if (v < minVal) minVal = v;
            if (v > maxVal) maxVal = v;
          }
        }
      }
    }

    if (minVal > 0) minVal = 0; // standard spreadsheet zero-baseline
    if (maxVal <= minVal) maxVal = minVal + 10.0;

    // Add 10% breathing room at top
    final range = maxVal - minVal;
    maxVal += range * 0.1;

    return (minVal, maxVal);
  }

  double _getYForValue(
    double val,
    double minVal,
    double maxVal,
    Rect plotRect,
  ) {
    final range = maxVal - minVal;
    if (range <= 0) return plotRect.bottom;
    final frac = (val - minVal) / range;
    return plotRect.bottom - (frac * plotRect.height);
  }

  double _getXForValue(
    double val,
    double minVal,
    double maxVal,
    Rect plotRect,
  ) {
    final range = maxVal - minVal;
    if (range <= 0) return plotRect.left;
    final frac = (val - minVal) / range;
    return plotRect.left + (frac * plotRect.width);
  }

  void _drawHorizontalGridlines(
    Canvas canvas,
    Rect plotRect,
    double minVal,
    double maxVal,
  ) {
    const steps = 4;
    final gridPaint = Paint()
      ..color = AppColors.gridline
      ..strokeWidth = 1.0;

    for (var i = 0; i <= steps; i++) {
      final y = plotRect.bottom - (i * plotRect.height / steps);
      canvas.drawLine(
        Offset(plotRect.left, y),
        Offset(plotRect.right, y),
        gridPaint,
      );

      // Value label on left
      final val = minVal + (i * (maxVal - minVal) / steps);
      final label = val.abs() >= 1000
          ? '${(val / 1000).toStringAsFixed(1)}k'
          : val.toStringAsFixed(val.truncateToDouble() == val ? 0 : 1);
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            fontFamily: AppTypography.monoFontFamily,
            fontSize: 9,
            color: AppColors.textSecondary,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      tp.paint(
        canvas,
        Offset(plotRect.left - tp.width - 6, y - (tp.height / 2)),
      );
    }
  }

  void _drawVerticalGridlines(
    Canvas canvas,
    Rect plotRect,
    double minVal,
    double maxVal,
  ) {
    const steps = 4;
    final gridPaint = Paint()
      ..color = AppColors.gridline
      ..strokeWidth = 1.0;

    for (var i = 0; i <= steps; i++) {
      final x = plotRect.left + (i * plotRect.width / steps);
      canvas.drawLine(
        Offset(x, plotRect.top),
        Offset(x, plotRect.bottom),
        gridPaint,
      );

      // Value label below
      final val = minVal + (i * (maxVal - minVal) / steps);
      final label = val.abs() >= 1000
          ? '${(val / 1000).toStringAsFixed(1)}k'
          : val.toStringAsFixed(val.truncateToDouble() == val ? 0 : 1);
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            fontFamily: AppTypography.monoFontFamily,
            fontSize: 9,
            color: AppColors.textSecondary,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      tp.paint(canvas, Offset(x - (tp.width / 2), plotRect.bottom + 4));
    }
  }

  void _drawXAxisLabel(Canvas canvas, String text, double centerX, double y) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          fontFamily: AppTypography.uiFontFamily,
          fontSize: 10,
          color: AppColors.textPrimary,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '...',
    )..layout(maxWidth: 70);

    tp.paint(canvas, Offset(centerX - (tp.width / 2), y));
  }

  void _drawYAxisCategoryLabel(
    Canvas canvas,
    String text,
    double rightX,
    double centerY,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          fontFamily: AppTypography.uiFontFamily,
          fontSize: 10,
          color: AppColors.textPrimary,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '...',
    )..layout(maxWidth: 44);

    tp.paint(canvas, Offset(rightX - tp.width, centerY - (tp.height / 2)));
  }

  @override
  bool shouldRepaint(covariant SheetChartPainter oldDelegate) {
    return oldDelegate.worksheet != worksheet ||
        oldDelegate.worksheet.version != worksheet.version ||
        oldDelegate.chart != chart;
  }
}
