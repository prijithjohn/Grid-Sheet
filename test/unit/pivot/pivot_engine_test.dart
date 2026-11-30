import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/core/commands/commands.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('PivotEngine Tests', () {
    late Worksheet sheet;
    late Workbook workbook;

    setUp(() {
      sheet = Worksheet(id: 'sheet1', name: 'SalesData');
      workbook = Workbook(
        id: 'wb1',
        title: 'TestWorkbook.xlsx',
        initialSheets: [sheet],
      );

      // Create sample sales table
      // Headers: Region (Col 0), Rep (Col 1), Quarter (Col 2), Sales (Col 3)
      final headers = ['Region', 'Rep', 'Quarter', 'Sales'];
      for (var c = 0; c < headers.length; c++) {
        sheet.setCell(
          Cell(
            coordinate: CellCoordinate(0, c),
            rawInput: headers[c],
            computedValue: TextCellValue(headers[c]),
          ),
        );
      }

      final data = [
        ['East', 'Alice', 'Q1', 100.0],
        ['East', 'Alice', 'Q2', 150.0],
        ['East', 'Bob', 'Q1', 200.0],
        ['West', 'Charlie', 'Q1', 300.0],
        ['West', 'Charlie', 'Q2', 400.0],
        ['West', 'Diana', 'Q2', 250.0],
      ];

      for (var r = 0; r < data.length; r++) {
        sheet.setCell(
          Cell(
            coordinate: CellCoordinate(r + 1, 0),
            rawInput: data[r][0] as String,
            computedValue: TextCellValue(data[r][0] as String),
          ),
        );
        sheet.setCell(
          Cell(
            coordinate: CellCoordinate(r + 1, 1),
            rawInput: data[r][1] as String,
            computedValue: TextCellValue(data[r][1] as String),
          ),
        );
        sheet.setCell(
          Cell(
            coordinate: CellCoordinate(r + 1, 2),
            rawInput: data[r][2] as String,
            computedValue: TextCellValue(data[r][2] as String),
          ),
        );
        sheet.setCell(
          Cell(
            coordinate: CellCoordinate(r + 1, 3),
            rawInput: (data[r][3] as double).toString(),
            computedValue: NumberCellValue(data[r][3] as double),
          ),
        );
      }
    });

    test('inspectFields identifies columns and guesses data types', () {
      final range = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(6, 3),
      );
      final fields = PivotEngine.inspectFields(sheet, range);

      expect(fields.length, equals(4));
      expect(fields[0].name, equals('Region'));
      expect(fields[0].area, equals(PivotFieldArea.row));
      expect(fields[3].name, equals('Sales'));
      expect(fields[3].area, equals(PivotFieldArea.value));
    });

    test('computes simple 1D aggregation by Row field', () {
      final range = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(6, 3),
      );
      final definition = PivotTableDefinition(
        id: 'p1',
        name: 'RegionSales',
        sourceSheetId: sheet.id,
        sourceRange: range,
        fields: [
          PivotField(
            name: 'Region',
            sourceColIndex: 0,
            area: PivotFieldArea.row,
          ),
          PivotField(
            name: 'Sales',
            sourceColIndex: 3,
            area: PivotFieldArea.value,
            aggregation: PivotAggregation.sum,
          ),
        ],
      );

      final result = PivotEngine.compute(sheet, definition);

      expect(result.rowKeys, equals(['East', 'West']));
      // East: 100 + 150 + 200 = 450
      // West: 300 + 400 + 250 = 950
      expect(result.matrix['East']?['Total'], equals(450.0));
      expect(result.matrix['West']?['Total'], equals(950.0));
      expect(result.grandTotal, equals(1400.0));
    });

    test('computes 2D cross-tabulation by Row and Column fields', () {
      final range = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(6, 3),
      );
      final definition = PivotTableDefinition(
        id: 'p2',
        name: 'RegionQuarterSales',
        sourceSheetId: sheet.id,
        sourceRange: range,
        fields: [
          PivotField(
            name: 'Region',
            sourceColIndex: 0,
            area: PivotFieldArea.row,
          ),
          PivotField(
            name: 'Quarter',
            sourceColIndex: 2,
            area: PivotFieldArea.column,
          ),
          PivotField(
            name: 'Sales',
            sourceColIndex: 3,
            area: PivotFieldArea.value,
            aggregation: PivotAggregation.sum,
          ),
        ],
      );

      final result = PivotEngine.compute(sheet, definition);

      expect(result.rowKeys, equals(['East', 'West']));
      expect(result.colKeys, equals(['Q1', 'Q2']));

      // East Q1: 100 + 200 = 300
      // East Q2: 150
      expect(result.matrix['East']?['Q1'], equals(300.0));
      expect(result.matrix['East']?['Q2'], equals(150.0));
      expect(result.rowTotals['East'], equals(450.0));

      // West Q1: 300
      // West Q2: 400 + 250 = 650
      expect(result.matrix['West']?['Q1'], equals(300.0));
      expect(result.matrix['West']?['Q2'], equals(650.0));
      expect(result.rowTotals['West'], equals(950.0));

      // Col totals
      expect(result.colTotals['Q1'], equals(600.0));
      expect(result.colTotals['Q2'], equals(800.0));
      expect(result.grandTotal, equals(1400.0));
    });

    test('computes Count, Average, Min, and Max aggregations correctly', () {
      final range = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(6, 3),
      );
      for (final agg in [
        PivotAggregation.count,
        PivotAggregation.average,
        PivotAggregation.min,
        PivotAggregation.max,
      ]) {
        final def = PivotTableDefinition(
          id: 'p_$agg',
          name: 'Agg_$agg',
          sourceSheetId: sheet.id,
          sourceRange: range,
          fields: [
            PivotField(
              name: 'Region',
              sourceColIndex: 0,
              area: PivotFieldArea.row,
            ),
            PivotField(
              name: 'Sales',
              sourceColIndex: 3,
              area: PivotFieldArea.value,
              aggregation: agg,
            ),
          ],
        );

        final result = PivotEngine.compute(sheet, def);
        if (agg == PivotAggregation.count) {
          expect(result.matrix['East']?['Total'], equals(3.0));
          expect(result.matrix['West']?['Total'], equals(3.0));
          expect(result.grandTotal, equals(6.0));
        } else if (agg == PivotAggregation.average) {
          expect(result.matrix['East']?['Total'], equals(150.0));
          expect(result.matrix['West']?['Total'], closeTo(316.666, 0.01));
        } else if (agg == PivotAggregation.min) {
          expect(result.matrix['East']?['Total'], equals(100.0));
          expect(result.matrix['West']?['Total'], equals(250.0));
        } else if (agg == PivotAggregation.max) {
          expect(result.matrix['East']?['Total'], equals(200.0));
          expect(result.matrix['West']?['Total'], equals(400.0));
        }
      }
    });

    test('filters rows based on filter criteria', () {
      final range = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(6, 3),
      );
      final definition = PivotTableDefinition(
        id: 'p_filtered',
        name: 'FilteredSales',
        sourceSheetId: sheet.id,
        sourceRange: range,
        fields: [
          PivotField(
            name: 'Rep',
            sourceColIndex: 1,
            area: PivotFieldArea.filter,
          ),
          PivotField(
            name: 'Region',
            sourceColIndex: 0,
            area: PivotFieldArea.row,
          ),
          PivotField(
            name: 'Sales',
            sourceColIndex: 3,
            area: PivotFieldArea.value,
            aggregation: PivotAggregation.sum,
          ),
        ],
        filters: {
          'Rep': {'Alice', 'Charlie'}, // Diana and Bob excluded
        },
      );

      final result = PivotEngine.compute(sheet, definition);

      // Alice: 100 + 150 = 250 (East)
      // Charlie: 300 + 400 = 700 (West)
      expect(result.matrix['East']?['Total'], equals(250.0));
      expect(result.matrix['West']?['Total'], equals(700.0));
      expect(result.grandTotal, equals(950.0));
    });

    test('writeToSheet writes formatted cells to target worksheet', () {
      final targetSheet = Worksheet(id: 'target', name: 'PivotReport');
      final range = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(6, 3),
      );
      final def = PivotTableDefinition(
        id: 'p_write',
        name: 'WriteTest',
        sourceSheetId: sheet.id,
        sourceRange: range,
        fields: [
          PivotField(
            name: 'Region',
            sourceColIndex: 0,
            area: PivotFieldArea.row,
          ),
          PivotField(
            name: 'Sales',
            sourceColIndex: 3,
            area: PivotFieldArea.value,
          ),
        ],
      );

      final result = PivotEngine.compute(sheet, def);
      PivotEngine.writeToSheet(targetSheet, result, startRow: 1, startCol: 1);

      // Header row at row 1
      expect(
        targetSheet.getCell(const CellCoordinate(1, 1))?.displayValue,
        equals('Region'),
      );
      expect(
        targetSheet.getCell(const CellCoordinate(1, 2))?.displayValue,
        equals('Sum of Sales'),
      );

      // Row 2: East
      expect(
        targetSheet.getCell(const CellCoordinate(2, 1))?.displayValue,
        equals('East'),
      );
      expect(
        targetSheet.getCell(const CellCoordinate(2, 2))?.displayValue,
        equals('450'),
      );

      // Row 3: West
      expect(
        targetSheet.getCell(const CellCoordinate(3, 1))?.displayValue,
        equals('West'),
      );
      expect(
        targetSheet.getCell(const CellCoordinate(3, 2))?.displayValue,
        equals('950'),
      );

      // Row 4: Grand Total
      expect(
        targetSheet.getCell(const CellCoordinate(4, 1))?.displayValue,
        equals('Grand Total'),
      );
      expect(
        targetSheet.getCell(const CellCoordinate(4, 2))?.displayValue,
        equals('1400'),
      );
    });

    test('CreatePivotTableCommand executes and undos cleanly', () {
      final initialSheetCount = workbook.sheetCount;
      final range = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(6, 3),
      );
      final def = PivotTableDefinition(
        id: 'p_cmd',
        name: 'PivotCmdTest',
        sourceSheetId: sheet.id,
        sourceRange: range,
        fields: [
          PivotField(
            name: 'Region',
            sourceColIndex: 0,
            area: PivotFieldArea.row,
          ),
          PivotField(
            name: 'Sales',
            sourceColIndex: 3,
            area: PivotFieldArea.value,
          ),
        ],
      );

      final cmd = CreatePivotTableCommand(
        workbook: workbook,
        sourceSheet: sheet,
        definition: def,
        createNewSheet: true,
        includeChart: true,
      );

      cmd.execute();

      expect(workbook.sheetCount, equals(initialSheetCount + 1));
      final newSheet = workbook.activeSheet;
      expect(newSheet.name, startsWith('Pivot_SalesData'));
      expect(newSheet.charts.length, equals(1));
      expect(newSheet.charts.first.title, contains('PivotChart'));

      // Undo
      cmd.undo();
      expect(workbook.sheetCount, equals(initialSheetCount));
    });
  });
}
