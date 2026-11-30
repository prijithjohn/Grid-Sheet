import '../cell/cell_coordinate.dart';
import '../cell/cell_range.dart';
import '../cell/cell_value.dart';
import '../worksheet/worksheet_model.dart';
import 'sheet_chart.dart';

/// A single series of data points for a chart.
class ChartSeries {
  const ChartSeries({required this.name, required this.values});

  /// Name of the series (from header row or default e.g. "Series 1").
  final String name;

  /// Numeric values for each category index. `null` indicates a missing/blank point.
  final List<double?> values;

  /// Returns true if this series has at least one valid numeric data point.
  bool get hasValidData => values.any((v) => v != null);
}

/// Extracted data layout ready for chart rendering and previewing.
class ChartData {
  const ChartData({
    required this.categories,
    required this.series,
    this.validationError,
  });

  /// Category labels (along X-axis for Column/Line/Pie, along Y-axis for Bar).
  final List<String> categories;

  /// Ordered series of values.
  final List<ChartSeries> series;

  /// Non-null if source data layout cannot produce a meaningful chart.
  final String? validationError;

  bool get isValid =>
      validationError == null &&
      series.isNotEmpty &&
      series.any((s) => s.hasValidData);
}

/// Service that interprets worksheet rectangular ranges into structured chart series and categories.
class ChartDataExtractor {
  const ChartDataExtractor._();

  /// Extracts [ChartData] from [worksheet] over [range].
  static ChartData extract(
    Worksheet worksheet,
    CellRange range, {
    bool hasSeriesHeaders = true,
    bool hasCategoryLabels = true,
    ChartType type = ChartType.column,
  }) {
    if (range.cellCount <= 0) {
      return const ChartData(
        categories: [],
        series: [],
        validationError: 'Selected cell range is empty.',
      );
    }

    final int headerRowCount = hasSeriesHeaders ? 1 : 0;
    final int categoryColCount = hasCategoryLabels ? 1 : 0;

    final int totalRows = range.rowCount;
    final int totalCols = range.colCount;

    final int dataRowCount = totalRows - headerRowCount;
    final int dataColCount = totalCols - categoryColCount;

    if (dataRowCount <= 0) {
      return const ChartData(
        categories: [],
        series: [],
        validationError: 'Selected range has no data rows below headers.',
      );
    }

    if (dataColCount <= 0) {
      return const ChartData(
        categories: [],
        series: [],
        validationError:
            'Selected range has no data columns next to category labels.',
      );
    }

    final int dataStartRow = range.topRow + headerRowCount;
    final int dataEndRow = range.bottomRow;
    final int dataStartCol = range.leftCol + categoryColCount;

    // 1. Extract category labels
    final categories = <String>[];
    for (var r = dataStartRow; r <= dataEndRow; r++) {
      if (hasCategoryLabels) {
        final coord = CellCoordinate(r, range.leftCol);
        final cell = worksheet.getCell(coord);
        final text = cell?.displayValue.trim() ?? '';
        categories.add(text.isNotEmpty ? text : 'Row ${r + 1}');
      } else {
        categories.add('Row ${r + 1}');
      }
    }

    // 2. Extract series names and values
    final seriesList = <ChartSeries>[];

    for (var colIndex = 0; colIndex < dataColCount; colIndex++) {
      final col = dataStartCol + colIndex;

      // Series name
      String seriesName;
      if (hasSeriesHeaders) {
        final headerCoord = CellCoordinate(range.topRow, col);
        final headerCell = worksheet.getCell(headerCoord);
        final headerText = headerCell?.displayValue.trim() ?? '';
        seriesName = headerText.isNotEmpty
            ? headerText
            : 'Series ${colIndex + 1}';
      } else {
        seriesName = 'Series ${colIndex + 1}';
      }

      // Series values
      final values = <double?>[];
      for (var r = dataStartRow; r <= dataEndRow; r++) {
        final coord = CellCoordinate(r, col);
        final cell = worksheet.getCell(coord);
        values.add(_extractNumericValue(cell));
      }

      seriesList.add(ChartSeries(name: seriesName, values: values));
    }

    // 3. Validation checks
    final totalValidNumericPoints = seriesList.fold<int>(
      0,
      (sum, s) => sum + s.values.where((v) => v != null).length,
    );

    if (totalValidNumericPoints == 0) {
      return ChartData(
        categories: categories,
        series: seriesList,
        validationError: 'Selected range contains no numerical data to plot.',
      );
    }

    // Pie / Doughnut chart specific validation
    if (type == ChartType.pie || type == ChartType.doughnut) {
      if (seriesList.length > 1) {
        return ChartData(
          categories: categories,
          series: seriesList,
          validationError:
              '${type.displayName} charts only support a single numerical series.',
        );
      }
      final firstSeries = seriesList.first;
      final positivePoints = firstSeries.values
          .where((v) => v != null && v > 0)
          .length;
      if (positivePoints == 0) {
        return ChartData(
          categories: categories,
          series: seriesList,
          validationError:
              'Pie charts require at least one positive numerical value.',
        );
      }
    }

    return ChartData(categories: categories, series: seriesList);
  }

  static double? _extractNumericValue(dynamic cell) {
    if (cell == null) return null;

    final computed = cell.computedValue;
    if (computed is NumberCellValue) {
      return computed.value.toDouble();
    }

    final text = cell.displayValue?.toString().trim();
    if (text == null || text.isEmpty) return null;

    // Clean currency and commas
    final sanitized = text
        .replaceAll('\$', '')
        .replaceAll(',', '')
        .replaceAll('%', '');
    final parsed = double.tryParse(sanitized);
    if (parsed != null) {
      if (text.endsWith('%')) {
        return parsed / 100.0;
      }
      return parsed;
    }

    return null;
  }
}
