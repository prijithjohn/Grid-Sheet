import '../../../domain/domain.dart';

/// Aggregation functions supported by Subtotals.
enum SubtotalFunction {
  sum(9, 'Sum'),
  count(2, 'Count'),
  average(1, 'Average'),
  max(4, 'Max'),
  min(5, 'Min'),
  product(6, 'Product');

  final int functionCode;
  final String displayName;
  const SubtotalFunction(this.functionCode, this.displayName);
}

/// Parameters configuring automatic subtotal insertion.
class SubtotalParams {
  const SubtotalParams({
    required this.range,
    required this.groupByCol,
    required this.function,
    required this.targetCols,
    this.replaceCurrentSubtotals = true,
    this.summaryBelowData = true,
  });

  final CellRange range;
  final int groupByCol;
  final SubtotalFunction function;
  final List<int> targetCols;
  final bool replaceCurrentSubtotals;
  final bool summaryBelowData;
}

/// Result of applying subtotals containing state for complete rollback.
class SubtotalResult {
  const SubtotalResult({
    required this.insertedRowIndices,
    required this.insertedCells,
    required this.previousOutline,
    required this.previousCells,
  });

  final List<int> insertedRowIndices;
  final List<Cell> insertedCells;
  final List<OutlineGroup> previousOutline;
  final Map<CellCoordinate, Cell?> previousCells;
}

/// Engine service that calculates category boundaries and injects SUBTOTAL formulas & outlines.
class SubtotalService {
  const SubtotalService._();

  /// Applies subtotals and outline groups to [sheet] according to [params].
  static SubtotalResult apply(Worksheet sheet, SubtotalParams params) {
    final range = params.range;
    final topRow = range.topRow;
    final dataStartRow = topRow + 1;
    final bottomRow = range.bottomRow;

    final previousOutline = sheet.outline.rowGroups
        .map((g) => g.copyWith())
        .toList();
    final previousCells = <CellCoordinate, Cell?>{};

    if (params.replaceCurrentSubtotals) {
      removeSubtotals(sheet, range);
    }

    // 1. Scan rows and identify category groups
    final groups = <_CategoryGroup>[];
    String? currentCategory;
    var groupStart = dataStartRow;

    for (var r = dataStartRow; r <= bottomRow; r++) {
      final cell = sheet.getCell(CellCoordinate(r, params.groupByCol));
      final val = cell?.displayValue.trim() ?? '';

      // Skip existing subtotal rows if any
      if (val.endsWith(' Total') || val == 'Grand Total') continue;

      if (currentCategory == null) {
        currentCategory = val;
        groupStart = r;
      } else if (val != currentCategory) {
        // Category changed -> record previous group
        groups.add(
          _CategoryGroup(
            category: currentCategory,
            startRow: groupStart,
            endRow: r - 1,
          ),
        );
        currentCategory = val;
        groupStart = r;
      }
    }

    if (currentCategory != null) {
      groups.add(
        _CategoryGroup(
          category: currentCategory,
          startRow: groupStart,
          endRow: bottomRow,
        ),
      );
    }

    final insertedCells = <Cell>[];
    final insertedRowIndices = <int>[];

    // Style for subtotal cells
    const subtotalStyle = CellStyle(
      isBold: true,
      fillColor: 0xFFF2F4F8,
      horizontalAlignment: CellHorizontalAlignment.right,
    );
    const subtotalLabelStyle = CellStyle(
      isBold: true,
      fillColor: 0xFFF2F4F8,
      horizontalAlignment: CellHorizontalAlignment.left,
    );

    // 2. Insert subtotal rows for each group
    // In GridSheet's sparse matrix, we write subtotal rows directly into the grid.
    var nextRow = bottomRow + 1;

    for (final grp in groups) {
      final subtotalRow = nextRow++;
      insertedRowIndices.add(subtotalRow);

      // Label cell
      final labelCoord = CellCoordinate(subtotalRow, params.groupByCol);
      previousCells[labelCoord] = sheet.getCell(labelCoord);
      final labelCell = Cell(
        coordinate: labelCoord,
        rawInput: '${grp.category} Total',
        computedValue: TextCellValue('${grp.category} Total'),
        style: subtotalLabelStyle,
      );
      sheet.setCell(labelCell);
      insertedCells.add(labelCell);

      // Value cells with =SUBTOTAL(...)
      for (final col in params.targetCols) {
        final startCoord = CellCoordinate(grp.startRow, col);
        final endCoord = CellCoordinate(grp.endRow, col);
        final formulaStr =
            '=SUBTOTAL(${params.function.functionCode}, ${startCoord.toA1()}:${endCoord.toA1()})';

        final targetCoord = CellCoordinate(subtotalRow, col);
        previousCells[targetCoord] = sheet.getCell(targetCoord);

        final formulaCell = Cell.fromInput(
          targetCoord,
          formulaStr,
          style: subtotalStyle,
        );
        sheet.setCell(formulaCell);
        insertedCells.add(formulaCell);
      }

      // Group the detail rows into outline
      sheet.outline.groupRows(grp.startRow, grp.endRow);
    }

    // 3. Insert Grand Total row
    final grandTotalRow = nextRow++;
    insertedRowIndices.add(grandTotalRow);

    const grandTotalStyle = CellStyle(
      isBold: true,
      fillColor: 0xFFE5E9F0,
      horizontalAlignment: CellHorizontalAlignment.right,
    );
    const grandTotalLabelStyle = CellStyle(
      isBold: true,
      fillColor: 0xFFE5E9F0,
      horizontalAlignment: CellHorizontalAlignment.left,
    );

    final gtLabelCoord = CellCoordinate(grandTotalRow, params.groupByCol);
    previousCells[gtLabelCoord] = sheet.getCell(gtLabelCoord);
    final gtLabelCell = Cell(
      coordinate: gtLabelCoord,
      rawInput: 'Grand Total',
      computedValue: const TextCellValue('Grand Total'),
      style: grandTotalLabelStyle,
    );
    sheet.setCell(gtLabelCell);
    insertedCells.add(gtLabelCell);

    for (final col in params.targetCols) {
      final startCoord = CellCoordinate(dataStartRow, col);
      final endCoord = CellCoordinate(nextRow - 2, col);
      final formulaStr =
          '=SUBTOTAL(${params.function.functionCode}, ${startCoord.toA1()}:${endCoord.toA1()})';

      final targetCoord = CellCoordinate(grandTotalRow, col);
      previousCells[targetCoord] = sheet.getCell(targetCoord);

      final gtFormulaCell = Cell.fromInput(
        targetCoord,
        formulaStr,
        style: grandTotalStyle,
      );
      sheet.setCell(gtFormulaCell);
      insertedCells.add(gtFormulaCell);
    }

    // Add top-level outline grouping
    sheet.outline.groupRows(dataStartRow, nextRow - 2);

    return SubtotalResult(
      insertedRowIndices: insertedRowIndices,
      insertedCells: insertedCells,
      previousOutline: previousOutline,
      previousCells: previousCells,
    );
  }

  /// Removes all subtotals and restores original outline.
  static void removeSubtotals(Worksheet sheet, CellRange range) {
    sheet.outline.clear();

    final toRemove = <CellCoordinate>[];
    for (var r = range.topRow; r <= range.bottomRow + 50; r++) {
      for (var c = range.leftCol; c <= range.rightCol; c++) {
        final coord = CellCoordinate(r, c);
        final cell = sheet.getCell(coord);
        if (cell != null) {
          final text = cell.displayValue.trim();
          if (text.endsWith(' Total') ||
              text == 'Grand Total' ||
              cell.rawInput.contains('SUBTOTAL(')) {
            toRemove.add(coord);
          }
        }
      }
    }

    for (final coord in toRemove) {
      sheet.removeCell(coord);
    }
  }
}

class _CategoryGroup {
  const _CategoryGroup({
    required this.category,
    required this.startRow,
    required this.endRow,
  });

  final String category;
  final int startRow;
  final int endRow;
}
