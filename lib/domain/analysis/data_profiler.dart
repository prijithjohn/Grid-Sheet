import 'dart:math' as math;

import '../cell/cell_coordinate.dart';
import '../cell/cell_range.dart';
import '../cell/cell_value.dart';
import '../worksheet/worksheet_model.dart';

/// Inferred fundamental data type of a column.
enum ColumnDataType {
  numeric('Numeric'),
  text('Text'),
  boolean('Boolean'),
  empty('Empty'),
  mixed('Mixed');

  final String displayName;
  const ColumnDataType(this.displayName);
}

/// Comprehensive exploratory data analysis and statistical telemetry for a column.
class ColumnProfile {
  const ColumnProfile({
    required this.columnName,
    required this.columnIndex,
    required this.totalRows,
    required this.filledCount,
    required this.emptyCount,
    required this.emptyPercentage,
    required this.distinctCount,
    required this.inferredType,
    this.sum,
    this.average,
    this.min,
    this.max,
    this.median,
    this.stdDev,
    this.q1,
    this.q3,
    this.outliers = const [],
    this.histogramBins = const [],
    this.topFrequencies = const {},
    this.minLength,
    this.maxLength,
    this.averageLength,
  });

  final String columnName;
  final int columnIndex;
  final int totalRows;
  final int filledCount;
  final int emptyCount;
  final double emptyPercentage;
  final int distinctCount;
  final ColumnDataType inferredType;

  // Numeric statistics
  final double? sum;
  final double? average;
  final double? min;
  final double? max;
  final double? median;
  final double? stdDev;
  final double? q1;
  final double? q3;
  final List<double> outliers;
  final List<int> histogramBins; // 5-bucket distribution

  // Text statistics
  final Map<String, int> topFrequencies;
  final int? minLength;
  final int? maxLength;
  final double? averageLength;
}

/// Pure Dart analytical telemetry engine for computing column statistics.
class DataProfiler {
  const DataProfiler._();

  /// Analyzes a specific column [colIndex] in [sheet] over [range] or entire sheet data.
  static ColumnProfile profileColumn(
    Worksheet sheet,
    int colIndex, {
    int? startRow,
    int? endRow,
    bool hasHeader = true,
  }) {
    final sRow = startRow ?? 0;
    final eRow = endRow ?? _findMaxRowInColumn(sheet, colIndex, sRow);

    final headerRow = hasHeader ? sRow : null;
    final dataStartRow = hasHeader ? sRow + 1 : sRow;

    // Resolve column header name
    String colName;
    if (headerRow != null) {
      final headerCell = sheet.getCell(CellCoordinate(headerRow, colIndex));
      final text = headerCell?.displayValue.trim() ?? '';
      colName = text.isNotEmpty ? text : 'Column ${colIndex + 1}';
    } else {
      colName = 'Column ${colIndex + 1}';
    }

    final totalRows = math.max(0, eRow - dataStartRow + 1);
    if (totalRows <= 0) {
      return ColumnProfile(
        columnName: colName,
        columnIndex: colIndex,
        totalRows: 0,
        filledCount: 0,
        emptyCount: 0,
        emptyPercentage: 0.0,
        distinctCount: 0,
        inferredType: ColumnDataType.empty,
      );
    }

    final numbers = <double>[];
    final texts = <String>[];
    final rawValues = <String>[];
    final frequencyMap = <String, int>{};

    var emptyCount = 0;
    var boolCount = 0;

    for (var r = dataStartRow; r <= eRow; r++) {
      final cell = sheet.getCell(CellCoordinate(r, colIndex));
      if (cell == null || cell.isEmpty) {
        emptyCount++;
        continue;
      }

      final displayVal = cell.displayValue.trim();
      if (displayVal.isEmpty) {
        emptyCount++;
        continue;
      }

      rawValues.add(displayVal);
      frequencyMap[displayVal] = (frequencyMap[displayVal] ?? 0) + 1;

      if (cell.computedValue is BooleanCellValue) {
        boolCount++;
      } else if (cell.computedValue is NumberCellValue) {
        numbers.add((cell.computedValue as NumberCellValue).value.toDouble());
      } else {
        final parsedNum = double.tryParse(displayVal);
        if (parsedNum != null) {
          numbers.add(parsedNum);
        } else {
          texts.add(displayVal);
        }
      }
    }

    final filledCount = totalRows - emptyCount;
    final emptyPercentage = totalRows > 0
        ? (emptyCount / totalRows) * 100.0
        : 0.0;
    final distinctCount = frequencyMap.keys.length;

    // Inferred Type
    ColumnDataType inferredType;
    if (filledCount == 0) {
      inferredType = ColumnDataType.empty;
    } else if (boolCount == filledCount) {
      inferredType = ColumnDataType.boolean;
    } else if (numbers.length == filledCount) {
      inferredType = ColumnDataType.numeric;
    } else if (texts.length == filledCount) {
      inferredType = ColumnDataType.text;
    } else {
      inferredType = ColumnDataType.mixed;
    }

    // Top frequencies (top 5)
    final sortedFreqs = frequencyMap.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topFreqs = <String, int>{};
    for (var i = 0; i < math.min(5, sortedFreqs.length); i++) {
      topFreqs[sortedFreqs[i].key] = sortedFreqs[i].value;
    }

    // Text Length Statistics
    int? minLen;
    int? maxLen;
    double? avgLen;
    if (rawValues.isNotEmpty) {
      var totalLen = 0;
      minLen = rawValues.first.length;
      maxLen = rawValues.first.length;
      for (final s in rawValues) {
        totalLen += s.length;
        if (s.length < minLen!) minLen = s.length;
        if (s.length > maxLen!) maxLen = s.length;
      }
      avgLen = totalLen / rawValues.length;
    }

    // Numeric Statistics
    if (numbers.isEmpty) {
      return ColumnProfile(
        columnName: colName,
        columnIndex: colIndex,
        totalRows: totalRows,
        filledCount: filledCount,
        emptyCount: emptyCount,
        emptyPercentage: emptyPercentage,
        distinctCount: distinctCount,
        inferredType: inferredType,
        topFrequencies: topFreqs,
        minLength: minLen,
        maxLength: maxLen,
        averageLength: avgLen,
      );
    }

    // Calculate sum & average
    final sum = numbers.fold(0.0, (a, b) => a + b);
    final avg = sum / numbers.length;

    // Sort numbers for median, quartiles, and min/max
    final sortedNums = List<double>.from(numbers)..sort();
    final minVal = sortedNums.first;
    final maxVal = sortedNums.last;
    final median = _calculatePercentile(sortedNums, 0.50);
    final q1 = _calculatePercentile(sortedNums, 0.25);
    final q3 = _calculatePercentile(sortedNums, 0.75);

    // Standard deviation
    final variance =
        numbers.map((x) => math.pow(x - avg, 2)).fold(0.0, (a, b) => a + b) /
        numbers.length;
    final stdDev = math.sqrt(variance);

    // Outliers (Tukey's IQR method: < Q1 - 1.5*IQR or > Q3 + 1.5*IQR)
    final iqr = q3 - q1;
    final lowerFence = q1 - 1.5 * iqr;
    final upperFence = q3 + 1.5 * iqr;
    final outliers = numbers
        .where((x) => x < lowerFence || x > upperFence)
        .toList();

    // 5-bucket distribution histogram
    final bins = List<int>.filled(5, 0);
    if (maxVal > minVal) {
      final binWidth = (maxVal - minVal) / 5.0;
      for (final n in numbers) {
        var b = ((n - minVal) / binWidth).floor();
        if (b >= 5) b = 4;
        bins[b]++;
      }
    } else {
      bins[2] = numbers.length;
    }

    return ColumnProfile(
      columnName: colName,
      columnIndex: colIndex,
      totalRows: totalRows,
      filledCount: filledCount,
      emptyCount: emptyCount,
      emptyPercentage: emptyPercentage,
      distinctCount: distinctCount,
      inferredType: inferredType,
      sum: sum,
      average: avg,
      min: minVal,
      max: maxVal,
      median: median,
      stdDev: stdDev,
      q1: q1,
      q3: q3,
      outliers: outliers,
      histogramBins: bins,
      topFrequencies: topFreqs,
      minLength: minLen,
      maxLength: maxLen,
      averageLength: avgLen,
    );
  }

  /// Profiles all columns in [range].
  static List<ColumnProfile> profileRange(
    Worksheet sheet,
    CellRange range, {
    bool hasHeader = true,
  }) {
    final profiles = <ColumnProfile>[];
    for (var c = range.leftCol; c <= range.rightCol; c++) {
      profiles.add(
        profileColumn(
          sheet,
          c,
          startRow: range.topRow,
          endRow: range.bottomRow,
          hasHeader: hasHeader,
        ),
      );
    }
    return profiles;
  }

  static double _calculatePercentile(List<double> sorted, double p) {
    if (sorted.isEmpty) return 0.0;
    if (sorted.length == 1) return sorted.first;

    final index = p * (sorted.length - 1);
    final lower = index.floor();
    final upper = index.ceil();
    final weight = index - lower;

    if (lower == upper) return sorted[lower];
    return sorted[lower] * (1.0 - weight) + sorted[upper] * weight;
  }

  static int _findMaxRowInColumn(Worksheet sheet, int col, int startRow) {
    var maxR = startRow;
    for (final cell in sheet.populatedCells) {
      if (cell.coordinate.col == col && cell.coordinate.row > maxR) {
        maxR = cell.coordinate.row;
      }
    }
    return math.max(startRow + 9, maxR);
  }
}
