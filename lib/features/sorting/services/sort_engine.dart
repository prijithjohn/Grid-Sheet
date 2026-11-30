import 'dart:math' as math;

import '../../../domain/domain.dart';
import '../models/sort_options.dart';

/// Single row record holding its original index and row slice of cells.
class _RowEntry {
  final int originalRow;
  final List<Cell?> cells;

  _RowEntry({required this.originalRow, required this.cells});
}

/// Algorithmic service that calculates sorted row layouts within a bounding range.
class SortEngine {
  const SortEngine();

  /// Sorts row slices within [options.range] on [worksheet].
  ///
  /// Returns a map of `CellCoordinate -> Cell?` representing the new cell state
  /// for the entire range.
  Map<CellCoordinate, Cell?> sortRange(
    Worksheet worksheet,
    SortOptions options,
  ) {
    final range = options.range;
    final startRow = options.hasHeader ? range.topRow + 1 : range.topRow;
    final rowEntries = _sortedRows(worksheet, options);
    if (rowEntries.isEmpty) return {};

    // 3. Map sorted row entries to their destination coordinates
    final resultMap = <CellCoordinate, Cell?>{};

    for (var i = 0; i < rowEntries.length; i++) {
      final targetRow = startRow + i;
      final entry = rowEntries[i];
      final deltaRows = targetRow - entry.originalRow;

      for (var j = 0; j < entry.cells.length; j++) {
        final targetCol = range.leftCol + j;
        final targetCoord = CellCoordinate(targetRow, targetCol);
        final sourceCell = entry.cells[j];

        if (sourceCell == null || sourceCell.isEmpty) {
          resultMap[targetCoord] = null;
        } else {
          // If the cell contains a formula, adjust relative references by row delta
          String rawInput = sourceCell.rawInput;
          if (sourceCell.isFormula && deltaRows != 0) {
            rawInput = FormulaReferenceAdjuster.adjustReferences(
              sourceCell.rawInput,
              deltaRows: deltaRows,
            );
          }

          resultMap[targetCoord] = Cell(
            coordinate: targetCoord,
            rawInput: rawInput,
            computedValue: sourceCell.computedValue,
            style: sourceCell.style,
          );
        }
      }
    }

    return resultMap;
  }

  /// Returns source row indices in their sorted destination order.
  ///
  /// The header, when present, is excluded because it remains fixed.
  List<int> sortedSourceRows(Worksheet worksheet, SortOptions options) =>
      _sortedRows(
        worksheet,
        options,
      ).map((entry) => entry.originalRow).toList(growable: false);

  List<_RowEntry> _sortedRows(Worksheet worksheet, SortOptions options) {
    final range = options.range;
    final startRow = options.hasHeader ? range.topRow + 1 : range.topRow;
    final effectiveBottomRow = math.min(
      range.bottomRow,
      math.max(startRow, worksheet.maxPopulatedRow),
    );
    final effectiveRightCol = math.min(
      range.rightCol,
      math.max(range.leftCol, worksheet.maxPopulatedCol),
    );
    if (startRow > effectiveBottomRow) return [];

    final rowEntries = <_RowEntry>[];
    for (var row = startRow; row <= effectiveBottomRow; row++) {
      final cells = <Cell?>[];
      for (var col = range.leftCol; col <= effectiveRightCol; col++) {
        cells.add(worksheet.getCell(CellCoordinate(row, col)));
      }
      rowEntries.add(_RowEntry(originalRow: row, cells: cells));
    }

    rowEntries.sort((a, b) {
      for (final level in options.levels) {
        final sortColOffset = level.column - range.leftCol;
        if (sortColOffset < 0 || sortColOffset >= a.cells.length) continue;

        final cellA = a.cells[sortColOffset];
        final cellB = b.cells[sortColOffset];
        final aEmpty = cellA == null || cellA.isEmpty;
        final bEmpty = cellB == null || cellB.isEmpty;
        if (aEmpty && bEmpty) continue;
        if (aEmpty) return 1;
        if (bEmpty) return -1;

        final cmp = compareCells(cellA, cellB);
        if (cmp != 0) return level.ascending ? cmp : -cmp;
      }
      return a.originalRow.compareTo(b.originalRow);
    });
    return rowEntries;
  }

  /// Compares two cells for sorting.
  ///
  /// Standard spreadsheet order:
  /// - Non-empty vs Empty: Empty/Blank ALWAYS sorts to the bottom (returns 1 if a is empty, -1 if b is empty).
  /// - Numbers: compared numerically.
  /// - Booleans: FALSE < TRUE.
  /// - Text: compared case-insensitively.
  /// - Numbers vs Text: Numbers come before Text.
  static int compareCells(Cell? a, Cell? b) {
    final aEmpty = a == null || a.isEmpty;
    final bEmpty = b == null || b.isEmpty;

    if (aEmpty && bEmpty) return 0;
    if (aEmpty) return 1; // blanks to bottom
    if (bEmpty) return -1; // blanks to bottom

    final valA = a.computedValue;
    final valB = b.computedValue;

    // Numbers
    if (valA is NumberCellValue && valB is NumberCellValue) {
      return valA.value.compareTo(valB.value);
    }

    // Number vs Text
    if (valA is NumberCellValue && valB is TextCellValue) {
      return -1;
    }
    if (valA is TextCellValue && valB is NumberCellValue) {
      return 1;
    }

    // Booleans
    if (valA is BooleanCellValue && valB is BooleanCellValue) {
      if (valA.value == valB.value) return 0;
      return valA.value ? 1 : -1;
    }

    if (valA is DateTimeCellValue && valB is DateTimeCellValue) {
      return valA.dateTime.compareTo(valB.dateTime);
    }

    // Default to string compare on formatted/display text
    final strA = a.displayValue.toLowerCase();
    final strB = b.displayValue.toLowerCase();
    return strA.compareTo(strB);
  }
}
