import 'dart:math' as math;

import '../cell/cell_coordinate.dart';
import '../cell/cell_model.dart';
import '../cell/cell_range.dart';
import '../cell/cell_style.dart';
import '../cell/cell_value.dart';
import '../worksheet/worksheet_model.dart';
import 'pivot_model.dart';

/// Pure Dart multi-dimensional in-memory aggregation and grouping engine for pivot tables.
class PivotEngine {
  const PivotEngine._();

  /// Inspects the header row of [range] in [sheet] and returns a list of candidate [PivotField]s.
  static List<PivotField> inspectFields(Worksheet sheet, CellRange range) {
    final fields = <PivotField>[];
    final headerRow = range.topRow;

    for (var col = range.leftCol; col <= range.rightCol; col++) {
      final cell = sheet.getCell(CellCoordinate(headerRow, col));
      final headerName = cell?.displayValue.trim() ?? '';
      final displayName = headerName.isNotEmpty
          ? headerName
          : 'Column ${col + 1}';

      // Sample first 3 data rows to guess if numeric or categorical
      var numericCount = 0;
      var textCount = 0;
      for (
        var r = headerRow + 1;
        r <= math.min(headerRow + 5, range.bottomRow);
        r++
      ) {
        final sampleCell = sheet.getCell(CellCoordinate(r, col));
        if (sampleCell != null && sampleCell.computedValue is! EmptyCellValue) {
          if (sampleCell.computedValue is NumberCellValue) {
            numericCount++;
          } else {
            textCount++;
          }
        }
      }

      final isNumeric = numericCount > textCount && numericCount > 0;

      fields.add(
        PivotField(
          name: displayName,
          sourceColIndex: col,
          area: isNumeric ? PivotFieldArea.value : PivotFieldArea.row,
          aggregation: PivotAggregation.sum,
        ),
      );
    }

    return fields;
  }

  /// Creates a default [PivotTableDefinition] for the given [range].
  static PivotTableDefinition createDefaultDefinition({
    required String id,
    required String name,
    required String sourceSheetId,
    required CellRange range,
    required Worksheet sourceSheet,
  }) {
    final fields = inspectFields(sourceSheet, range);

    // If all are row or all are value, configure sensible defaults
    var hasRow = fields.any((f) => f.area == PivotFieldArea.row);
    var hasValue = fields.any((f) => f.area == PivotFieldArea.value);

    if (!hasRow && fields.isNotEmpty) {
      fields.first.area = PivotFieldArea.row;
    }
    if (!hasValue && fields.length > 1) {
      fields.last.area = PivotFieldArea.value;
      fields.last.aggregation = PivotAggregation.count;
    }

    return PivotTableDefinition(
      id: id,
      name: name,
      sourceSheetId: sourceSheetId,
      sourceRange: range,
      fields: fields,
    );
  }

  /// Computes the cross-tabulated aggregated data from [sourceSheet] according to [definition].
  static PivotTableResult compute(
    Worksheet sourceSheet,
    PivotTableDefinition definition,
  ) {
    final range = definition.sourceRange;
    final rowFields = definition.rowFields;
    final colFields = definition.colFields;
    final valueFields = definition.valueFields.isNotEmpty
        ? definition.valueFields
        : [
            PivotField(
              name: 'Count',
              sourceColIndex: range.leftCol,
              area: PivotFieldArea.value,
              aggregation: PivotAggregation.count,
            ),
          ];

    final filters = definition.filters;

    // Data structures for grouping
    // bucket[rowKey][colKey] = list of numeric values for primary value field
    final bucket = <String, Map<String, List<double>>>{};
    final uniqueRowKeys = <String>{};
    final uniqueColKeys = <String>{};

    final headerRow = range.topRow;
    final dataStartRow = headerRow + 1;
    final dataEndRow = range.bottomRow;

    for (var r = dataStartRow; r <= dataEndRow; r++) {
      // 1. Check Filters
      var passFilter = true;
      for (final filterField in definition.filterFields) {
        final cell = sourceSheet.getCell(
          CellCoordinate(r, filterField.sourceColIndex),
        );
        final val = cell?.displayValue.trim() ?? '(blank)';
        final allowed = filters[filterField.name];
        if (allowed != null && allowed.isNotEmpty && !allowed.contains(val)) {
          passFilter = false;
          break;
        }
      }
      if (!passFilter) continue;

      // 2. Build Row Key
      String rowKey;
      if (rowFields.isEmpty) {
        rowKey = 'Total';
      } else {
        final rowVals = rowFields.map((f) {
          final cell = sourceSheet.getCell(CellCoordinate(r, f.sourceColIndex));
          final val = cell?.displayValue.trim() ?? '';
          return val.isNotEmpty ? val : '(blank)';
        }).toList();
        rowKey = rowVals.join(' - ');
      }
      uniqueRowKeys.add(rowKey);

      // 3. Build Col Key
      String colKey;
      if (colFields.isEmpty) {
        colKey = 'Total';
      } else {
        final colVals = colFields.map((f) {
          final cell = sourceSheet.getCell(CellCoordinate(r, f.sourceColIndex));
          final val = cell?.displayValue.trim() ?? '';
          return val.isNotEmpty ? val : '(blank)';
        }).toList();
        colKey = colVals.join(' - ');
      }
      uniqueColKeys.add(colKey);

      // 4. Value extraction
      // Use the first value field for the primary matrix
      final primaryValField = valueFields.first;
      final valCell = sourceSheet.getCell(
        CellCoordinate(r, primaryValField.sourceColIndex),
      );
      double numVal;
      if (valCell != null) {
        if (valCell.computedValue is NumberCellValue) {
          numVal = (valCell.computedValue as NumberCellValue).value.toDouble();
        } else {
          final parsed = double.tryParse(valCell.displayValue.trim());
          if (parsed != null) {
            numVal = parsed;
          } else {
            numVal = valCell.displayValue.trim().isNotEmpty ? 1.0 : 0.0;
          }
        }
      } else {
        numVal = 0.0;
      }

      bucket.putIfAbsent(rowKey, () => <String, List<double>>{});
      bucket[rowKey]!.putIfAbsent(colKey, () => <double>[]);
      bucket[rowKey]![colKey]!.add(numVal);
    }

    final sortedRowKeys = uniqueRowKeys.toList()..sort();
    final sortedColKeys = uniqueColKeys.toList()..sort();

    final primaryAgg = valueFields.first.aggregation;
    final matrix = <String, Map<String, double>>{};
    final rowTotals = <String, double>{};
    final colTotals = <String, double>{};
    for (final ck in sortedColKeys) {
      colTotals[ck] = 0.0;
    }

    final allValuesForGrandTotal = <double>[];

    for (final rk in sortedRowKeys) {
      matrix[rk] = {};
      final rowAllValues = <double>[];

      for (final ck in sortedColKeys) {
        final vals = bucket[rk]?[ck] ?? const [];
        final aggregated = _aggregate(vals, primaryAgg);
        matrix[rk]![ck] = aggregated;

        if (vals.isNotEmpty) {
          rowAllValues.addAll(vals);
          allValuesForGrandTotal.addAll(vals);
        }
      }

      rowTotals[rk] = _aggregate(rowAllValues, primaryAgg);
    }

    // Col totals
    for (final ck in sortedColKeys) {
      final colAllValues = <double>[];
      for (final rk in sortedRowKeys) {
        final vals = bucket[rk]?[ck];
        if (vals != null) {
          colAllValues.addAll(vals);
        }
      }
      colTotals[ck] = _aggregate(colAllValues, primaryAgg);
    }

    final grandTotal = _aggregate(allValuesForGrandTotal, primaryAgg);

    // Build tabular 2D representation for rendering
    final headers = <String>[];
    final rowHeaderTitle = rowFields.isNotEmpty
        ? rowFields.map((f) => f.name).join(' / ')
        : 'Row Labels';
    headers.add(rowHeaderTitle);

    if (colFields.isNotEmpty) {
      headers.addAll(sortedColKeys);
    } else {
      headers.add(
        '${valueFields.first.aggregation.displayName} of ${valueFields.first.name}',
      );
    }
    if (colFields.isNotEmpty) {
      headers.add('Grand Total');
    }

    final displayRows = <List<dynamic>>[];

    // Data rows
    for (final rk in sortedRowKeys) {
      final rowCells = <dynamic>[rk];
      for (final ck in sortedColKeys) {
        rowCells.add(matrix[rk]?[ck] ?? 0.0);
      }
      if (colFields.isNotEmpty) {
        rowCells.add(rowTotals[rk] ?? 0.0);
      }
      displayRows.add(rowCells);
    }

    // Grand total row
    final grandTotalRow = <dynamic>['Grand Total'];
    for (final ck in sortedColKeys) {
      grandTotalRow.add(colTotals[ck] ?? 0.0);
    }
    if (colFields.isNotEmpty) {
      grandTotalRow.add(grandTotal);
    }
    displayRows.add(grandTotalRow);

    return PivotTableResult(
      definition: definition,
      headers: headers,
      rows: displayRows,
      rowKeys: sortedRowKeys,
      colKeys: sortedColKeys,
      matrix: matrix,
      rowTotals: rowTotals,
      colTotals: colTotals,
      grandTotal: grandTotal,
      rowCount: displayRows.length + 1, // +1 for header
      colCount: headers.length,
    );
  }

  static double _aggregate(List<double> vals, PivotAggregation agg) {
    if (vals.isEmpty) return 0.0;
    switch (agg) {
      case PivotAggregation.sum:
        return vals.fold(0.0, (a, b) => a + b);
      case PivotAggregation.count:
        return vals.length.toDouble();
      case PivotAggregation.average:
        return vals.fold(0.0, (a, b) => a + b) / vals.length;
      case PivotAggregation.min:
        return vals.reduce(math.min);
      case PivotAggregation.max:
        return vals.reduce(math.max);
      case PivotAggregation.product:
        return vals.reduce((a, b) => a * b);
    }
  }

  /// Writes [result] into [targetSheet] starting at ([startRow], [startCol]).
  static void writeToSheet(
    Worksheet targetSheet,
    PivotTableResult result, {
    int startRow = 1,
    int startCol = 1,
  }) {
    // 1. Header row
    final headerStyle = const CellStyle(
      isBold: true,
      fillColor: 0xFF2B579A,
      textColor: 0xFFFFFFFF,
      horizontalAlignment: CellHorizontalAlignment.center,
    );

    for (var c = 0; c < result.headers.length; c++) {
      final coord = CellCoordinate(startRow, startCol + c);
      targetSheet.setCell(
        Cell(
          coordinate: coord,
          rawInput: result.headers[c],
          computedValue: TextCellValue(result.headers[c]),
          style: headerStyle,
        ),
      );
    }

    // 2. Data rows & Grand Total
    for (var r = 0; r < result.rows.length; r++) {
      final rowData = result.rows[r];
      final isGrandTotal = r == result.rows.length - 1;

      final rowStyle = isGrandTotal
          ? const CellStyle(
              isBold: true,
              fillColor: 0xFFEAEAEA,
              textColor: 0xFF1C1C1C,
            )
          : null;

      for (var c = 0; c < rowData.length; c++) {
        final coord = CellCoordinate(startRow + 1 + r, startCol + c);
        final item = rowData[c];

        CellValue val;
        String raw;
        CellStyle? cellStyle = rowStyle;

        if (c == 0) {
          // Row label
          raw = item.toString();
          val = TextCellValue(raw);
          if (!isGrandTotal) {
            cellStyle = const CellStyle(
              isBold: true,
              horizontalAlignment: CellHorizontalAlignment.left,
            );
          }
        } else {
          // Numeric data or total
          final numVal = item is num
              ? item.toDouble()
              : (double.tryParse(item.toString()) ?? 0.0);
          raw = numVal.toString();
          val = NumberCellValue(numVal);
          cellStyle ??= const CellStyle(
            horizontalAlignment: CellHorizontalAlignment.right,
          );
        }

        targetSheet.setCell(
          Cell(
            coordinate: coord,
            rawInput: raw,
            computedValue: val,
            style: cellStyle ?? const CellStyle(),
          ),
        );
      }
    }
  }
}
