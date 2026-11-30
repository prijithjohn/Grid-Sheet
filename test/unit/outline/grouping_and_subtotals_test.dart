import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/core/commands/commands.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/data_tools/services/subtotal_service.dart';

void main() {
  group('Feature 09: Grouping & Subtotals Tests', () {
    late Worksheet sheet;
    late Workbook workbook;

    setUp(() {
      sheet = Worksheet(id: 's1', name: 'Sales');
      workbook = Workbook(
        id: 'wb1',
        title: 'Test.xlsx',
        initialSheets: [sheet],
      );

      // Setup standard test dataset
      // Headers at Row 0: Department (Col 0), Employee (Col 1), Sales (Col 2)
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(0, 0),
          rawInput: 'Dept',
          computedValue: TextCellValue('Dept'),
        ),
      );
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(0, 1),
          rawInput: 'Emp',
          computedValue: TextCellValue('Emp'),
        ),
      );
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(0, 2),
          rawInput: 'Sales',
          computedValue: TextCellValue('Sales'),
        ),
      );

      final rows = [
        ['Engineering', 'Alice', 100.0],
        ['Engineering', 'Bob', 200.0],
        ['Marketing', 'Charlie', 300.0],
        ['Marketing', 'Diana', 400.0],
      ];

      for (var r = 0; r < rows.length; r++) {
        sheet.setCell(
          Cell(
            coordinate: CellCoordinate(r + 1, 0),
            rawInput: rows[r][0] as String,
            computedValue: TextCellValue(rows[r][0] as String),
          ),
        );
        sheet.setCell(
          Cell(
            coordinate: CellCoordinate(r + 1, 1),
            rawInput: rows[r][1] as String,
            computedValue: TextCellValue(rows[r][1] as String),
          ),
        );
        sheet.setCell(
          Cell(
            coordinate: CellCoordinate(r + 1, 2),
            rawInput: (rows[r][2] as double).toString(),
            computedValue: NumberCellValue(rows[r][2] as double),
          ),
        );
      }
    });

    test('WorksheetOutline groups and ungroups rows with levels', () {
      final outline = sheet.outline;
      expect(outline.rowGroups.isEmpty, isTrue);

      // Group rows 1 to 2 (Engineering)
      outline.groupRows(1, 2);
      expect(outline.rowGroups.length, equals(1));
      expect(outline.rowGroups.first.level, equals(1));
      expect(outline.rowGroups.first.start, equals(1));
      expect(outline.rowGroups.first.end, equals(2));

      // Nested group inside rows 1 to 2
      outline.groupRows(1, 2);
      expect(outline.rowGroups.length, equals(2));
      expect(outline.getMaxRowLevel(), equals(2));

      // Ungroup
      outline.ungroupRows(1, 2);
      expect(outline.rowGroups.length, equals(1));
      expect(outline.getMaxRowLevel(), equals(1));
    });

    test('WorksheetOutline collapsing and expanding hides rows correctly', () {
      final outline = sheet.outline;
      outline.groupRows(1, 2);

      expect(sheet.isRowHidden(1), isFalse);
      expect(sheet.isRowHidden(2), isFalse);

      // Collapse group
      outline.toggleRowGroup(0);
      expect(outline.rowGroups[0].isCollapsed, isTrue);
      expect(sheet.isRowHidden(1), isTrue);
      expect(sheet.isRowHidden(2), isTrue);
      expect(sheet.isRowHidden(3), isFalse);

      // Row height becomes 0 when hidden
      expect(sheet.getRowHeight(1), equals(0.0));
      expect(sheet.getRowHeight(2), equals(0.0));
      expect(sheet.getRowHeight(3), greaterThan(0.0));

      // Expand group
      outline.toggleRowGroup(0);
      expect(outline.rowGroups[0].isCollapsed, isFalse);
      expect(sheet.isRowHidden(1), isFalse);
    });

    test('WorksheetOutline column grouping and hiding', () {
      final outline = sheet.outline;
      outline.groupCols(1, 2);

      expect(sheet.isColHidden(1), isFalse);
      expect(sheet.isColHidden(2), isFalse);

      outline.toggleColGroup(0);
      expect(sheet.isColHidden(1), isTrue);
      expect(sheet.isColHidden(2), isTrue);
      expect(sheet.isColHidden(0), isFalse);
      expect(sheet.getColumnWidth(1), equals(0.0));
    });

    test('FormulaEngine evaluates SUBTOTAL with different operation codes', () {
      final engine = FormulaEngine();
      final context = WorksheetEvaluationContext(
        activeWorksheet: sheet,
        workbook: workbook,
      );

      // Test SUM (op code 9)
      final sumVal = engine.evaluateFormula('SUBTOTAL(9, C2:C5)', context);
      expect(sumVal, equals(const NumberCellValue(1000.0)));

      // Test AVERAGE (op code 1)
      final avgVal = engine.evaluateFormula('SUBTOTAL(1, C2:C5)', context);
      expect(avgVal, equals(const NumberCellValue(250.0)));

      // Test MAX (op code 4)
      final maxVal = engine.evaluateFormula('SUBTOTAL(4, C2:C5)', context);
      expect(maxVal, equals(const NumberCellValue(400.0)));

      // Test MIN (op code 5)
      final minVal = engine.evaluateFormula('SUBTOTAL(5, C2:C5)', context);
      expect(minVal, equals(const NumberCellValue(100.0)));

      // Test COUNT (op code 2)
      final cntVal = engine.evaluateFormula('SUBTOTAL(2, C2:C5)', context);
      expect(cntVal, equals(const NumberCellValue(4.0)));
    });

    test('SUBTOTAL ignores nested SUBTOTAL formulas to prevent double counting in Grand Total', () {
      final engine = FormulaEngine();
      final context = WorksheetEvaluationContext(
        activeWorksheet: sheet,
        workbook: workbook,
      );

      // Put intermediate subtotal at C6
      sheet.setCell(
        Cell.fromInput(const CellCoordinate(5, 2), '=SUBTOTAL(9, C2:C3)'),
      ); // 300
      engine.recalculateAll(sheet);

      // Now evaluate a Grand Total range including C2 through C6
      // It should calculate 100+200+300+400 = 1000, NOT 1300!
      final gtVal = engine.evaluateFormula('SUBTOTAL(9, C2:C6)', context);
      expect(gtVal, equals(const NumberCellValue(1000.0)));
    });

    test(
      'SubtotalService generates category subtotals, grand total and outlines',
      () {
        final range = CellRange(
          const CellCoordinate(0, 0),
          const CellCoordinate(4, 2),
        );
        final params = SubtotalParams(
          range: range,
          groupByCol: 0, // Department
          function: SubtotalFunction.sum,
          targetCols: [2], // Sales
        );

        final result = SubtotalService.apply(sheet, params);

        // Should have inserted 2 category subtotals + 1 grand total = 3 rows
        expect(result.insertedRowIndices.length, equals(3));

        // Engineering Total
        final engTotalCell = sheet.getCell(
          CellCoordinate(result.insertedRowIndices[0], 0),
        );
        expect(engTotalCell?.displayValue, equals('Engineering Total'));
        final engFormulaCell = sheet.getCell(
          CellCoordinate(result.insertedRowIndices[0], 2),
        );
        expect(engFormulaCell?.rawInput, contains('SUBTOTAL(9, C2:C3)'));

        // Marketing Total
        final mktTotalCell = sheet.getCell(
          CellCoordinate(result.insertedRowIndices[1], 0),
        );
        expect(mktTotalCell?.displayValue, equals('Marketing Total'));

        // Grand Total
        final gtCell = sheet.getCell(
          CellCoordinate(result.insertedRowIndices[2], 0),
        );
        expect(gtCell?.displayValue, equals('Grand Total'));

        // Outline groups applied
        expect(sheet.outline.rowGroups.length, greaterThanOrEqualTo(2));
      },
    );

    test('ApplySubtotalsCommand executes and undos cleanly', () {
      final range = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(4, 2),
      );
      final params = SubtotalParams(
        range: range,
        groupByCol: 0,
        function: SubtotalFunction.sum,
        targetCols: [2],
      );

      final cmd = ApplySubtotalsCommand(worksheet: sheet, params: params);
      cmd.execute();

      expect(sheet.outline.rowGroups.isNotEmpty, isTrue);

      // Undo
      cmd.undo();
      expect(sheet.outline.rowGroups.isEmpty, isTrue);
      expect(sheet.getCell(const CellCoordinate(5, 0)), isNull);
    });
  });
}
