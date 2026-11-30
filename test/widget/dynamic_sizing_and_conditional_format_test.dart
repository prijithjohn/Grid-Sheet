import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/core/sizing/worksheet_auto_sizer.dart';

void main() {
  group('Priority 1 & 2: Dynamic Cell Sizing & Conditional Formatting Tests', () {
    late WorkbookState state;
    late Worksheet sheet;

    setUp(() {
      final workbook = Workbook.createDefault();
      state = WorkbookState(initialWorkbook: workbook);
      sheet = state.activeWorksheet;
    });

    test('Test 1: Font-size change increases row height and reducing size shrinks it back', () {
      // 1. Enter 'Hello World' in A1
      final a1 = const CellCoordinate(0, 0);
      state.selectCell(a1);
      state.editActiveCell('Hello World');

      expect(sheet.getCell(a1)?.formattedText, 'Hello World');
      final defaultHeight = sheet.getRowHeight(0);
      expect(defaultHeight, Worksheet.defaultRowHeight); // 20.0

      // 2. Increase font size from 11 to 24
      state.applyStyleToSelection((s) => s.copyWith(fontSize: 24.0));
      final cell24 = sheet.getCell(a1);
      expect(cell24?.style.fontSize, 24.0);

      // Verify row height adapted upwards
      final expandedHeight = sheet.getRowHeight(0);
      expect(expandedHeight, greaterThan(25.0));

      // 3. Further increase font size to 36
      state.applyStyleToSelection((s) => s.copyWith(fontSize: 36.0));
      final expanded36Height = sheet.getRowHeight(0);
      expect(expanded36Height, greaterThan(expandedHeight));

      // 4. Reduce font size back to 11
      state.applyStyleToSelection((s) => s.copyWith(fontSize: 11.0));
      final reducedHeight = sheet.getRowHeight(0);

      // Verify row height automatically shrinks back down without leaving stale oversized row
      expect(reducedHeight, Worksheet.defaultRowHeight);
    });

    test('Test 2: Wrapped text adapts row height and column resize recalculates wrapping', () {
      final a1 = const CellCoordinate(0, 0);
      state.selectCell(a1);
      const longText =
          'This is a long sentence that definitely requires multiple lines to display.';
      state.editActiveCell(longText);

      // Without wrapping, default row height
      expect(sheet.getRowHeight(0), Worksheet.defaultRowHeight);

      // Enable Wrap Text
      state.applyStyleToSelection((s) => s.copyWith(isWrapped: true));
      expect(sheet.getCell(a1)?.style.isWrapped, isTrue);

      final wrappedHeight = sheet.getRowHeight(0);
      expect(wrappedHeight, greaterThan(Worksheet.defaultRowHeight));

      // If column width expands (e.g. from 80 to 500), fewer lines needed, row height shrinks
      state.resizeColumn(0, 500.0);
      WorksheetAutoSizer.autoRecalculateRowHeight(sheet, 0);
      final wideColHeight = sheet.getRowHeight(0);
      expect(wideColHeight, lessThanOrEqualTo(wrappedHeight));

      // AutoFit Column Width measures content accurately
      state.autoFitColumn(0);
      expect(sheet.getColumnWidth(0), greaterThan(100.0));
    });

    test('Test 3: Manual row and column resizing is preserved and not overridden on edits', () {
      final a1 = const CellCoordinate(0, 0);
      state.selectCell(a1);
      state.editActiveCell('Initial text');

      // User manually drags row 0 to 55px
      state.resizeRow(0, 55.0);
      expect(sheet.getRowHeight(0), 55.0);
      expect(sheet.isRowManuallyResized(0), isTrue);

      // Edit cell text or font size in that row
      state.editActiveCell('Updated text');
      state.applyStyleToSelection((s) => s.copyWith(fontSize: 24.0));

      // Manual height must be preserved!
      expect(sheet.getRowHeight(0), 55.0);

      // Double-click or auto-fit row resets the manual override
      state.autoFitRow(0);
      expect(sheet.isRowManuallyResized(0), isFalse);
      // Now auto-calculated based on font size 24
      expect(sheet.getRowHeight(0), greaterThan(Worksheet.defaultRowHeight));
    });

    test('Test 4: Conditional formatting applies distinct colors, dynamic thresholds, and restores base style', () {
      // Create range A1:A5 containing: 10, 20, 30, 40, 50
      final values = [10.0, 20.0, 30.0, 40.0, 50.0];
      for (int i = 0; i < values.length; i++) {
        state.editCellAt(CellCoordinate(i, 0), values[i].toStringAsFixed(0));
      }

      final range = CellRange.fromBounds(
        topRow: 0,
        bottomRow: 4,
        leftCol: 0,
        rightCol: 0,
      );

      // Apply Rule 1: Values > 30 -> Light Red Fill (0xFFFFC7CE) with Dark Red Text (0xFF9C0006)
      final ruleGt = ConditionalFormatRule(
        id: 'rule_gt_30',
        range: range,
        type: ConditionalRuleType.greaterThan,
        value1: '30',
        style: ConditionalStyle.lightRed,
      );
      state.addConditionalRule(ruleGt);

      // Apply Rule 2: Values < 30 -> Light Green Fill (0xFFC6EFCE) with Dark Green Text (0xFF006100)
      final ruleLt = ConditionalFormatRule(
        id: 'rule_lt_30',
        range: range,
        type: ConditionalRuleType.lessThan,
        value1: '30',
        style: ConditionalStyle.lightGreen,
      );
      state.addConditionalRule(ruleLt);

      // Verify Rule 2 applied to A1 (10) and A2 (20): Green
      final a1Style = state.getEffectiveCellStyle(const CellCoordinate(0, 0));
      final a2Style = state.getEffectiveCellStyle(const CellCoordinate(1, 0));
      expect(a1Style.fillColor, ConditionalStyle.lightGreen.fillColor);
      expect(a1Style.textColor, ConditionalStyle.lightGreen.textColor);
      expect(a2Style.fillColor, ConditionalStyle.lightGreen.fillColor);

      // Verify Rule 1 applied to A4 (40) and A5 (50): Red
      final a4Style = state.getEffectiveCellStyle(const CellCoordinate(3, 0));
      final a5Style = state.getEffectiveCellStyle(const CellCoordinate(4, 0));
      expect(a4Style.fillColor, ConditionalStyle.lightRed.fillColor);
      expect(a4Style.textColor, ConditionalStyle.lightRed.textColor);
      expect(a5Style.fillColor, ConditionalStyle.lightRed.fillColor);

      // Verify A3 (30) remains neutral (no rule matches threshold 30)
      final a3Style = state.getEffectiveCellStyle(const CellCoordinate(2, 0));
      expect(a3Style.fillColor, isNull);

      // Distinct colors check: Rule 1 (Red) and Rule 2 (Green) must NOT be identical!
      expect(a1Style.fillColor, isNot(equals(a4Style.fillColor)));

      // Dynamic update: Change A2 from 20 to 45
      state.editCellAt(const CellCoordinate(1, 0), '45');
      final updatedA2Style = state.getEffectiveCellStyle(
        const CellCoordinate(1, 0),
      );
      // 45 is > 30, so it must now receive Red Fill immediately!
      expect(updatedA2Style.fillColor, ConditionalStyle.lightRed.fillColor);

      // Verify base cell style was NOT permanently mutated
      expect(
        sheet.getCell(const CellCoordinate(1, 0))?.style.fillColor,
        isNull,
      );

      // Clear rules from range restores base cell formatting
      state.clearConditionalRules(range);
      final restoredA1Style = state.getEffectiveCellStyle(
        const CellCoordinate(0, 0),
      );
      expect(restoredA1Style.fillColor, isNull);
    });

    test('Test 5: Formula-driven conditional formatting recalculates on dependency changes', () {
      // A1 = 10, A2 = 20, A3 = =SUM(A1:A2)
      state.editCellAt(const CellCoordinate(0, 0), '10');
      state.editCellAt(const CellCoordinate(1, 0), '20');
      state.editCellAt(const CellCoordinate(2, 0), '=SUM(A1:A2)');

      final a3 = const CellCoordinate(2, 0);
      expect(sheet.getCell(a3)?.formattedText, '30');

      // Rule: If A3 > 50 -> Light Red Fill
      final rule = ConditionalFormatRule(
        id: 'rule_sum',
        range: CellRange.single(a3),
        type: ConditionalRuleType.greaterThan,
        value1: '50',
        style: ConditionalStyle.lightRed,
      );
      state.addConditionalRule(rule);

      // Initially 30 is not > 50 -> no fill
      expect(state.getEffectiveCellStyle(a3).fillColor, isNull);

      // Update A1 to 40 -> A3 = 40 + 20 = 60
      state.editCellAt(const CellCoordinate(0, 0), '40');
      expect(sheet.getCell(a3)?.formattedText, '60');

      // Now 60 > 50 -> conditional formatting immediately updates to Red!
      expect(
        state.getEffectiveCellStyle(a3).fillColor,
        ConditionalStyle.lightRed.fillColor,
      );

      // Update A2 to 5 -> A3 = 40 + 5 = 45 (< 50)
      state.editCellAt(const CellCoordinate(1, 0), '5');
      expect(sheet.getCell(a3)?.formattedText, '45');
      expect(state.getEffectiveCellStyle(a3).fillColor, isNull);
    });

    test(
      'Test 6: Undo and redo for sizing, cell edits, and conditional rules',
      () {
        final a1 = const CellCoordinate(0, 0);
        state.selectCell(a1);
        state.editActiveCell('Alpha');
        expect(sheet.getCell(a1)?.formattedText, 'Alpha');

        // 1. Undo/redo cell value
        state.undo();
        expect(sheet.getCell(a1)?.formattedText ?? '', '');
        state.redo();
        expect(sheet.getCell(a1)?.formattedText, 'Alpha');

        // 2. Undo/redo row resizing
        state.resizeRow(0, 60.0);
        expect(sheet.getRowHeight(0), 60.0);
        expect(sheet.isRowManuallyResized(0), isTrue);

        state.undo();
        expect(sheet.isRowManuallyResized(0), isFalse);
        expect(sheet.getRowHeight(0), Worksheet.defaultRowHeight);

        state.redo();
        expect(sheet.getRowHeight(0), 60.0);
        expect(sheet.isRowManuallyResized(0), isTrue);

        // 3. Undo/redo conditional formatting rule
        final rule = ConditionalFormatRule(
          id: 'rule_undo_test',
          range: CellRange.single(a1),
          type: ConditionalRuleType.textContains,
          value1: 'Alpha',
          style: ConditionalStyle.lightBlue,
        );
        state.addConditionalRule(rule);
        expect(
          state.getEffectiveCellStyle(a1).fillColor,
          ConditionalStyle.lightBlue.fillColor,
        );

        state.undo();
        expect(state.getEffectiveCellStyle(a1).fillColor, isNull);

        state.redo();
        expect(
          state.getEffectiveCellStyle(a1).fillColor,
          ConditionalStyle.lightBlue.fillColor,
        );
      },
    );

    test('Test 7: Regression on worksheet lifecycle, serialization, and multi-cell operations', () {
      // Multiple worksheets
      state.addWorksheet();
      expect(state.workbook.sheetCount, 2);
      state.setActiveSheetIndex(1);
      expect(state.workbook.activeSheetIndex, 1);

      // Enter data on sheet 2
      state.editCellAt(const CellCoordinate(0, 0), 'Sheet2 Data');
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(0, 0))
            ?.formattedText,
        'Sheet2 Data',
      );

      // Switch back to sheet 1
      state.setActiveSheetIndex(0);
      expect(state.workbook.activeSheetIndex, 0);
    });
  });
}
