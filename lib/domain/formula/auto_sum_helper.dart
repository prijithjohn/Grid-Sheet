import '../cell/cell_model.dart';
import '../cell/cell_coordinate.dart';
import '../cell/cell_range.dart';
import '../cell/cell_value.dart';
import '../worksheet/worksheet_model.dart';
import 'functions.dart';

/// Intelligent helper for calculating spreadsheet AutoSum ranges.
///
/// Follows standard spreadsheet rules:
/// 1. Searches vertically above the target cell for contiguous numeric cells.
/// 2. If no numeric range is found above, searches horizontally to the left.
/// 3. Ignores empty cells and stops at non-numeric header labels or preceding SUM formulas.
/// 4. If neither direction has numeric data, generates an empty `=SUM()`.
class AutoSumHelper {
  const AutoSumHelper._();

  /// Inspects [worksheet] around [target] and determines the most appropriate
  /// contiguous numeric range to sum.
  ///
  /// Returns `null` if no numeric cells are found in either direction.
  static CellRange? findSumRange(Worksheet worksheet, CellCoordinate target) {
    // 1. Check above first (highest priority in standard spreadsheets)
    final aboveRange = _findRangeAbove(worksheet, target);
    if (aboveRange != null) {
      return aboveRange;
    }

    // 2. Check to the left if nothing above
    final leftRange = _findRangeLeft(worksheet, target);
    if (leftRange != null) {
      return leftRange;
    }

    return null;
  }

  /// Generates the formula string proposing the AutoSum expression at [target].
  ///
  /// Examples:
  /// - Column above: `=SUM(B1:B3)`
  /// - Row left: `=SUM(A5:C5)`
  /// - Empty / No data: `=SUM()`
  static String generateAutoSumFormula(
    Worksheet worksheet,
    CellCoordinate target, {
    String functionName = 'SUM',
  }) {
    if (!FunctionRegistry.hasFunction(functionName)) {
      throw ArgumentError.value(
        functionName,
        'functionName',
        'No formula evaluator is registered for this function.',
      );
    }
    final range = findSumRange(worksheet, target);
    if (range != null) {
      return '=${functionName.toUpperCase()}(${range.a1})';
    }
    return '=${functionName.toUpperCase()}()';
  }

  /// Scans contiguous numeric cells directly above [target].
  static CellRange? _findRangeAbove(
    Worksheet worksheet,
    CellCoordinate target,
  ) {
    if (target.row <= 0) return null;

    final targetCol = target.col;
    final startRow = target.row - 1;

    // Check if the cell immediately above is numeric
    final cellAbove = worksheet.getCell(CellCoordinate(startRow, targetCol));
    if (!_isNumericCell(cellAbove)) {
      return null;
    }

    int topRow = startRow;
    for (int r = startRow - 1; r >= 0; r--) {
      final cell = worksheet.getCell(CellCoordinate(r, targetCol));
      if (_isNumericCell(cell)) {
        // If the cell contains an existing SUM formula, stop before it to avoid double-summing
        if (_isSumFormula(cell)) {
          break;
        }
        topRow = r;
      } else {
        // Stop at blank cell or non-numeric header
        break;
      }
    }

    return CellRange.fromBounds(
      topRow: topRow,
      bottomRow: startRow,
      leftCol: targetCol,
      rightCol: targetCol,
    );
  }

  /// Scans contiguous numeric cells directly to the left of [target].
  static CellRange? _findRangeLeft(Worksheet worksheet, CellCoordinate target) {
    if (target.col <= 0) return null;

    final targetRow = target.row;
    final startCol = target.col - 1;

    // Check if the cell immediately to the left is numeric
    final cellLeft = worksheet.getCell(CellCoordinate(targetRow, startCol));
    if (!_isNumericCell(cellLeft)) {
      return null;
    }

    int leftCol = startCol;
    for (int c = startCol - 1; c >= 0; c--) {
      final cell = worksheet.getCell(CellCoordinate(targetRow, c));
      if (_isNumericCell(cell)) {
        if (_isSumFormula(cell)) {
          break;
        }
        leftCol = c;
      } else {
        // Stop at blank cell or non-numeric label
        break;
      }
    }

    return CellRange.fromBounds(
      topRow: targetRow,
      bottomRow: targetRow,
      leftCol: leftCol,
      rightCol: startCol,
    );
  }

  /// Determines whether [cell] has a numeric value.
  static bool _isNumericCell(Cell? cell) {
    if (cell == null || cell.isEmpty) return false;

    // 1. Direct number value
    if (cell.value is NumberCellValue) return true;

    // 2. Evaluated formula result is numeric
    if (cell.isFormula) {
      if (cell.computedValue is NumberCellValue) return true;
    }

    // 3. String that parses cleanly as a number
    final trimmed = cell.rawInput.trim();
    if (trimmed.isNotEmpty && double.tryParse(trimmed) != null) {
      return true;
    }

    return false;
  }

  /// Returns true if [cell] contains a SUM formula.
  static bool _isSumFormula(Cell? cell) {
    if (cell == null || !cell.isFormula) return false;
    final upper = cell.rawInput.trim().toUpperCase();
    return upper.startsWith('=SUM(');
  }
}
