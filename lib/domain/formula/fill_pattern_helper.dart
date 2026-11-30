import '../cell/cell_coordinate.dart';
import '../worksheet/worksheet_model.dart';
import 'reference_adjuster.dart';

/// Intelligent helper for detecting and extending patterns during spreadsheet Fill operations.
///
/// Supports:
/// - Single value copying (numeric, text, bool)
/// - Relative and absolute formula reference adjustments
/// - Arithmetic progressions (e.g. 1, 2 -> 3, 4, 5, 6; 10, 20 -> 30, 40...)
/// - Weekday names (Monday, Tuesday... / Mon, Tue...)
/// - Month names (January, February... / Jan, Feb...)
/// - Quarters (Q1, Q2, Q3, Q4)
/// - Alphanumeric progressions (e.g. Item 1, Item 2 -> Item 3; Q1, Q2 -> Q3)
/// - Date series progressions (e.g. 2024-01-01, 2024-01-02 -> 2024-01-03)
class FillPatternHelper {
  const FillPatternHelper._();

  static final RegExp _alphaNumericPattern = RegExp(r'^(.*?)(\d+)$');
  static final RegExp _isoDatePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  static const List<String> _weekdaysFull = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  static const List<String> _weekdaysShort = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];
  static const List<String> _monthsFull = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  static const List<String> _monthsShort = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  static const List<String> _quartersShort = ['Q1', 'Q2', 'Q3', 'Q4'];

  static ({List<String> list, int index, bool isLower, bool isUpper})?
  _matchCyclicList(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final lower = trimmed.toLowerCase();

    int idx = _weekdaysFull.indexWhere((s) => s.toLowerCase() == lower);
    if (idx != -1) {
      return (
        list: _weekdaysFull,
        index: idx,
        isLower: trimmed == lower,
        isUpper: trimmed == trimmed.toUpperCase(),
      );
    }

    idx = _weekdaysShort.indexWhere((s) => s.toLowerCase() == lower);
    if (idx != -1) {
      return (
        list: _weekdaysShort,
        index: idx,
        isLower: trimmed == lower,
        isUpper: trimmed == trimmed.toUpperCase(),
      );
    }

    idx = _monthsFull.indexWhere((s) => s.toLowerCase() == lower);
    if (idx != -1) {
      return (
        list: _monthsFull,
        index: idx,
        isLower: trimmed == lower,
        isUpper: trimmed == trimmed.toUpperCase(),
      );
    }

    idx = _monthsShort.indexWhere((s) => s.toLowerCase() == lower);
    if (idx != -1) {
      return (
        list: _monthsShort,
        index: idx,
        isLower: trimmed == lower,
        isUpper: trimmed == trimmed.toUpperCase(),
      );
    }

    idx = _quartersShort.indexWhere((s) => s.toLowerCase() == lower);
    if (idx != -1) {
      return (
        list: _quartersShort,
        index: idx,
        isLower: trimmed == lower,
        isUpper: trimmed == trimmed.toUpperCase(),
      );
    }

    return null;
  }

  static String _formatCyclicValue(
    List<String> list,
    int idx, {
    required bool isLower,
    required bool isUpper,
  }) {
    final mod = ((idx % list.length) + list.length) % list.length;
    final str = list[mod];
    if (isUpper) return str.toUpperCase();
    if (isLower) return str.toLowerCase();
    return str;
  }

  /// Computes the new raw inputs for rows [topRow + 1 .. bottomRow] in [col].
  static Map<CellCoordinate, String?> computeFillDown({
    required Worksheet worksheet,
    required int col,
    required int topRow,
    required int bottomRow,
  }) {
    final results = <CellCoordinate, String?>{};
    if (topRow >= bottomRow) return results;

    final cell0 = worksheet.getCell(CellCoordinate(topRow, col));
    if (cell0 == null || cell0.isEmpty) {
      for (int r = topRow + 1; r <= bottomRow; r++) {
        results[CellCoordinate(r, col)] = null;
      }
      return results;
    }

    // 1. Formula Fill (adjusts relative references, keeps absolute references intact)
    if (cell0.isFormula) {
      for (int r = topRow + 1; r <= bottomRow; r++) {
        final delta = r - topRow;
        results[CellCoordinate(
          r,
          col,
        )] = FormulaReferenceAdjuster.adjustReferences(
          cell0.rawInput,
          deltaRows: delta,
        );
      }
      return results;
    }

    // Check if cell 1 exists and is non-empty for multi-cell pattern detection
    final cell1 = worksheet.getCell(CellCoordinate(topRow + 1, col));
    final hasSecondCell = cell1 != null && !cell1.isEmpty;

    if (hasSecondCell) {
      // 2. Cyclic named series progression (Weekdays, Months, Quarters) with 2 cells
      final c0 = _matchCyclicList(cell0.rawInput);
      final c1 = _matchCyclicList(cell1.rawInput);
      if (c0 != null && c1 != null && identical(c0.list, c1.list)) {
        var step = c1.index - c0.index;
        if (step <= 0) step += c0.list.length;
        for (int r = topRow + 2; r <= bottomRow; r++) {
          final targetIdx = c0.index + step * (r - topRow);
          results[CellCoordinate(r, col)] = _formatCyclicValue(
            c0.list,
            targetIdx,
            isLower: c0.isLower,
            isUpper: c0.isUpper,
          );
        }
        return results;
      }

      // 3. Numeric arithmetic progression
      final n0 = double.tryParse(cell0.rawInput.trim());
      final n1 = double.tryParse(cell1.rawInput.trim());

      if (n0 != null && n1 != null) {
        final step = n1 - n0;
        final isInt =
            !cell0.rawInput.contains('.') &&
            !cell1.rawInput.contains('.') &&
            (step == step.roundToDouble());

        for (int r = topRow + 2; r <= bottomRow; r++) {
          final val = n0 + step * (r - topRow);
          results[CellCoordinate(r, col)] = isInt
              ? val.round().toString()
              : ((val % 1 == 0)
                    ? val.toInt().toString()
                    : val.toStringAsFixed(2));
        }
        return results;
      }

      // 4. Date series progression
      final d0 = _tryParseDate(cell0.rawInput.trim());
      final d1 = _tryParseDate(cell1.rawInput.trim());

      if (d0 != null && d1 != null) {
        final dayDiff = d1.difference(d0).inDays;
        if (dayDiff != 0) {
          final isIso = _isoDatePattern.hasMatch(cell0.rawInput.trim());
          for (int r = topRow + 2; r <= bottomRow; r++) {
            final nextDate = d0.add(Duration(days: dayDiff * (r - topRow)));
            results[CellCoordinate(r, col)] = _formatDate(nextDate, isIso);
          }
          return results;
        }
      }

      // 5. Alphanumeric series progression (e.g. Item 1, Item 2)
      final m0 = _alphaNumericPattern.firstMatch(cell0.rawInput.trim());
      final m1 = _alphaNumericPattern.firstMatch(cell1.rawInput.trim());

      if (m0 != null && m1 != null && m0.group(1) == m1.group(1)) {
        final prefix = m0.group(1)!;
        final num0 = int.tryParse(m0.group(2)!);
        final num1 = int.tryParse(m1.group(2)!);

        if (num0 != null && num1 != null) {
          final step = num1 - num0;
          for (int r = topRow + 2; r <= bottomRow; r++) {
            results[CellCoordinate(r, col)] =
                '$prefix${num0 + step * (r - topRow)}';
          }
          return results;
        }
      }
    } else {
      // Single-cell intelligent progressions (e.g. "Monday" -> Tuesday; "January" -> February)
      final c0 = _matchCyclicList(cell0.rawInput);
      if (c0 != null) {
        for (int r = topRow + 1; r <= bottomRow; r++) {
          final targetIdx = c0.index + (r - topRow);
          results[CellCoordinate(r, col)] = _formatCyclicValue(
            c0.list,
            targetIdx,
            isLower: c0.isLower,
            isUpper: c0.isUpper,
          );
        }
        return results;
      }
    }

    // 6. Default: Single value copy across all destination rows
    for (int r = topRow + 1; r <= bottomRow; r++) {
      results[CellCoordinate(r, col)] = cell0.rawInput;
    }

    return results;
  }

  /// Computes the new raw inputs for columns [leftCol + 1 .. rightCol] in [row].
  static Map<CellCoordinate, String?> computeFillRight({
    required Worksheet worksheet,
    required int row,
    required int leftCol,
    required int rightCol,
  }) {
    final results = <CellCoordinate, String?>{};
    if (leftCol >= rightCol) return results;

    final cell0 = worksheet.getCell(CellCoordinate(row, leftCol));
    if (cell0 == null || cell0.isEmpty) {
      for (int c = leftCol + 1; c <= rightCol; c++) {
        results[CellCoordinate(row, c)] = null;
      }
      return results;
    }

    // 1. Formula Fill (adjusts relative column references)
    if (cell0.isFormula) {
      for (int c = leftCol + 1; c <= rightCol; c++) {
        final delta = c - leftCol;
        results[CellCoordinate(
          row,
          c,
        )] = FormulaReferenceAdjuster.adjustReferences(
          cell0.rawInput,
          deltaCols: delta,
        );
      }
      return results;
    }

    // Check if cell 1 exists and is non-empty for multi-cell pattern detection
    final cell1 = worksheet.getCell(CellCoordinate(row, leftCol + 1));
    final hasSecondCell = cell1 != null && !cell1.isEmpty;

    if (hasSecondCell) {
      // 2. Cyclic named series progression (Weekdays, Months, Quarters) with 2 cells
      final c0 = _matchCyclicList(cell0.rawInput);
      final c1 = _matchCyclicList(cell1.rawInput);
      if (c0 != null && c1 != null && identical(c0.list, c1.list)) {
        var step = c1.index - c0.index;
        if (step <= 0) step += c0.list.length;
        for (int c = leftCol + 2; c <= rightCol; c++) {
          final targetIdx = c0.index + step * (c - leftCol);
          results[CellCoordinate(row, c)] = _formatCyclicValue(
            c0.list,
            targetIdx,
            isLower: c0.isLower,
            isUpper: c0.isUpper,
          );
        }
        return results;
      }

      // 3. Numeric arithmetic progression
      final n0 = double.tryParse(cell0.rawInput.trim());
      final n1 = double.tryParse(cell1.rawInput.trim());

      if (n0 != null && n1 != null) {
        final step = n1 - n0;
        final isInt =
            !cell0.rawInput.contains('.') &&
            !cell1.rawInput.contains('.') &&
            (step == step.roundToDouble());

        for (int c = leftCol + 2; c <= rightCol; c++) {
          final val = n0 + step * (c - leftCol);
          results[CellCoordinate(row, c)] = isInt
              ? val.round().toString()
              : ((val % 1 == 0)
                    ? val.toInt().toString()
                    : val.toStringAsFixed(2));
        }
        return results;
      }

      // 4. Date series progression
      final d0 = _tryParseDate(cell0.rawInput.trim());
      final d1 = _tryParseDate(cell1.rawInput.trim());

      if (d0 != null && d1 != null) {
        final dayDiff = d1.difference(d0).inDays;
        if (dayDiff != 0) {
          final isIso = _isoDatePattern.hasMatch(cell0.rawInput.trim());
          for (int c = leftCol + 2; c <= rightCol; c++) {
            final nextDate = d0.add(Duration(days: dayDiff * (c - leftCol)));
            results[CellCoordinate(row, c)] = _formatDate(nextDate, isIso);
          }
          return results;
        }
      }

      // 5. Alphanumeric series progression (e.g. Item 1, Item 2)
      final m0 = _alphaNumericPattern.firstMatch(cell0.rawInput.trim());
      final m1 = _alphaNumericPattern.firstMatch(cell1.rawInput.trim());

      if (m0 != null && m1 != null && m0.group(1) == m1.group(1)) {
        final prefix = m0.group(1)!;
        final num0 = int.tryParse(m0.group(2)!);
        final num1 = int.tryParse(m1.group(2)!);

        if (num0 != null && num1 != null) {
          final step = num1 - num0;
          for (int c = leftCol + 2; c <= rightCol; c++) {
            results[CellCoordinate(row, c)] =
                '$prefix${num0 + step * (c - leftCol)}';
          }
          return results;
        }
      }
    } else {
      // Single-cell intelligent progressions (e.g. "Monday" -> Tuesday; "January" -> February)
      final c0 = _matchCyclicList(cell0.rawInput);
      if (c0 != null) {
        for (int c = leftCol + 1; c <= rightCol; c++) {
          final targetIdx = c0.index + (c - leftCol);
          results[CellCoordinate(row, c)] = _formatCyclicValue(
            c0.list,
            targetIdx,
            isLower: c0.isLower,
            isUpper: c0.isUpper,
          );
        }
        return results;
      }
    }

    // 6. Default: Single value copy across all destination columns
    for (int c = leftCol + 1; c <= rightCol; c++) {
      results[CellCoordinate(row, c)] = cell0.rawInput;
    }

    return results;
  }

  static DateTime? _tryParseDate(String input) {
    if (input.isEmpty) return null;
    return DateTime.tryParse(input);
  }

  static String _formatDate(DateTime dt, bool isIso) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    if (isIso) {
      return '$y-$m-$d';
    }
    return '$m/$d/$y';
  }
}
