import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/workbook/widgets/ribbon_bar.dart';

void main() {
  group('Priority 1: AutoSum Tests', () {
    late Workbook workbook;
    late Worksheet sheet;
    late WorkbookState state;

    setUp(() {
      sheet = Worksheet(id: 'sheet1', name: 'Sheet1');
      workbook = Workbook(
        id: 'wb1',
        title: 'Test Workbook',
        initialSheets: [sheet],
      );
      state = WorkbookState(initialWorkbook: workbook);
    });

    test('Scenario A: Sum a column above', () {
      // B1 = 10, B2 = 20, B3 = 30, B4 selected
      state.editCellAt(const CellCoordinate(0, 1), '10');
      state.editCellAt(const CellCoordinate(1, 1), '20');
      state.editCellAt(const CellCoordinate(2, 1), '30');

      state.selectCell(const CellCoordinate(3, 1)); // B4
      state.triggerAutoSum();

      expect(state.isEditing, isTrue);
      expect(state.editingText, equals('=SUM(B1:B3)'));

      // User commits edit
      state.commitEdit();
      expect(state.isEditing, isFalse);

      final cellB4 = state.activeWorksheet.getCell(const CellCoordinate(3, 1));
      expect(cellB4?.formattedText, equals('60'));

      // Undo reverts formula
      state.undo();
      expect(state.activeWorksheet.getCell(const CellCoordinate(3, 1)), isNull);

      // Redo restores formula and calculated value
      state.redo();
      final cellB4Redo = state.activeWorksheet.getCell(
        const CellCoordinate(3, 1),
      );
      expect(cellB4Redo?.formattedText, equals('60'));
    });

    test('Scenario B: Sum a row to the left', () {
      // A5 = 10, B5 = 20, C5 = 30, D5 selected (Row index 4)
      state.editCellAt(const CellCoordinate(4, 0), '10');
      state.editCellAt(const CellCoordinate(4, 1), '20');
      state.editCellAt(const CellCoordinate(4, 2), '30');

      state.selectCell(const CellCoordinate(4, 3)); // D5
      state.triggerAutoSum();

      expect(state.isEditing, isTrue);
      expect(state.editingText, equals('=SUM(A5:C5)'));

      state.commitEdit();
      final cellD5 = state.activeWorksheet.getCell(const CellCoordinate(4, 3));
      expect(cellD5?.formattedText, equals('60'));
    });

    test('Scenario C: Sum a column below existing data B1:B9 into B10', () {
      for (int r = 0; r < 9; r++) {
        state.editCellAt(CellCoordinate(r, 1), '${(r + 1) * 10}');
      }
      state.selectCell(const CellCoordinate(9, 1)); // B10
      state.triggerAutoSum();

      expect(state.isEditing, isTrue);
      expect(state.editingText, equals('=SUM(B1:B9)'));

      state.commitEdit();
      final cellB10 = state.activeWorksheet.getCell(const CellCoordinate(9, 1));
      expect(cellB10?.formattedText, equals('450'));
    });

    test(
      'Scenario D: Deterministic priority when data is in multiple directions',
      () {
        // Numeric above and numeric to left -> prefers column above
        state.editCellAt(const CellCoordinate(1, 2), '100'); // C2 (above C3)
        state.editCellAt(const CellCoordinate(2, 1), '50'); // B3 (left of C3)

        state.selectCell(const CellCoordinate(2, 2)); // C3
        state.triggerAutoSum();

        expect(state.editingText, equals('=SUM(C2)'));
      },
    );

    test(
      'Scenario E: Empty worksheet produces =SUM() and can be cancelled',
      () {
        state.selectCell(const CellCoordinate(0, 0)); // A1
        state.triggerAutoSum();

        expect(state.isEditing, isTrue);
        expect(state.editingText, equals('=SUM()'));

        // User presses Escape to cancel
        state.cancelEdit();
        expect(state.isEditing, isFalse);
        expect(
          state.activeWorksheet.getCell(const CellCoordinate(0, 0)),
          isNull,
        );
      },
    );

    test('AutoSum formula editing before commit and dynamic recalculation on source changes', () {
      state.editCellAt(const CellCoordinate(0, 0), '10');
      state.editCellAt(const CellCoordinate(1, 0), '20');
      state.selectCell(const CellCoordinate(2, 0));

      state.triggerAutoSum();
      expect(state.editingText, equals('=SUM(A1:A2)'));

      // User modifies proposed formula before pressing Enter
      state.updateEditingText('=SUM(A1:A2)*2');
      state.commitEdit();

      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(2, 0))
            ?.formattedText,
        equals('60'),
      );

      // Changing source A1 updates calculated sum
      state.editCellAt(const CellCoordinate(0, 0), '30');
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(2, 0))
            ?.formattedText,
        equals('100'),
      );
    });
  });

  group('Priority 2: Fill Down & Pattern Detection Tests', () {
    late Workbook workbook;
    late Worksheet sheet;
    late WorkbookState state;

    setUp(() {
      sheet = Worksheet(id: 'sheet1', name: 'Sheet1');
      workbook = Workbook(
        id: 'wb1',
        title: 'Test Workbook',
        initialSheets: [sheet],
      );
      state = WorkbookState(initialWorkbook: workbook);
    });

    test('Scenario A: Copy single value downwards', () {
      // A1 contains 10, A1:A5 selected
      state.editCellAt(const CellCoordinate(0, 0), '10');
      state.selectRange(
        CellRange(const CellCoordinate(0, 0), const CellCoordinate(4, 0)),
      );

      state.fillDownSelection();

      for (int r = 0; r <= 4; r++) {
        expect(
          state.activeWorksheet.getCell(CellCoordinate(r, 0))?.formattedText,
          equals('10'),
        );
      }

      // Undo restores previous empty cells
      state.undo();
      for (int r = 1; r <= 4; r++) {
        expect(state.activeWorksheet.getCell(CellCoordinate(r, 0)), isNull);
      }
    });

    test('Scenario B: Copy formula adjusting relative references while preserving absolute references', () {
      // B1..B5 have numbers
      for (int r = 0; r < 5; r++) {
        state.editCellAt(CellCoordinate(r, 1), '${(r + 1) * 5}');
      }
      // C1 has constant 2
      state.editCellAt(const CellCoordinate(0, 2), '2');

      // A1 contains relative B1 and absolute $C$1: =B1*$C$1
      state.editCellAt(const CellCoordinate(0, 0), '=B1*\$C\$1');

      // Fill Down A1:A5
      state.selectRange(
        CellRange(const CellCoordinate(0, 0), const CellCoordinate(4, 0)),
      );
      state.fillDownSelection();

      expect(
        state.activeWorksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        equals('=B1*\$C\$1'),
      );
      expect(
        state.activeWorksheet.getCell(const CellCoordinate(1, 0))?.rawInput,
        equals('=B2*\$C\$1'),
      );
      expect(
        state.activeWorksheet.getCell(const CellCoordinate(2, 0))?.rawInput,
        equals('=B3*\$C\$1'),
      );
      expect(
        state.activeWorksheet.getCell(const CellCoordinate(3, 0))?.rawInput,
        equals('=B4*\$C\$1'),
      );
      expect(
        state.activeWorksheet.getCell(const CellCoordinate(4, 0))?.rawInput,
        equals('=B5*\$C\$1'),
      );

      // Calculated values verify relative adjustment
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(0, 0))
            ?.formattedText,
        equals('10'),
      );
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(1, 0))
            ?.formattedText,
        equals('20'),
      );
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(2, 0))
            ?.formattedText,
        equals('30'),
      );
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(3, 0))
            ?.formattedText,
        equals('40'),
      );
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(4, 0))
            ?.formattedText,
        equals('50'),
      );
    });

    test('Scenario C: Numeric series 1, 2 fills down 3, 4, 5, 6', () {
      state.editCellAt(const CellCoordinate(0, 0), '1');
      state.editCellAt(const CellCoordinate(1, 0), '2');

      state.selectRange(
        CellRange(const CellCoordinate(0, 0), const CellCoordinate(5, 0)),
      );
      state.fillDownSelection();

      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(0, 0))
            ?.formattedText,
        equals('1'),
      );
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(1, 0))
            ?.formattedText,
        equals('2'),
      );
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(2, 0))
            ?.formattedText,
        equals('3'),
      );
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(3, 0))
            ?.formattedText,
        equals('4'),
      );
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(4, 0))
            ?.formattedText,
        equals('5'),
      );
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(5, 0))
            ?.formattedText,
        equals('6'),
      );
    });

    test(
      'Scenario D: Arithmetic progression 10, 20 fills down 30, 40, 50, 60',
      () {
        state.editCellAt(const CellCoordinate(0, 0), '10');
        state.editCellAt(const CellCoordinate(1, 0), '20');

        state.selectRange(
          CellRange(const CellCoordinate(0, 0), const CellCoordinate(5, 0)),
        );
        state.fillDownSelection();

        expect(
          state.activeWorksheet
              .getCell(const CellCoordinate(2, 0))
              ?.formattedText,
          equals('30'),
        );
        expect(
          state.activeWorksheet
              .getCell(const CellCoordinate(3, 0))
              ?.formattedText,
          equals('40'),
        );
        expect(
          state.activeWorksheet
              .getCell(const CellCoordinate(4, 0))
              ?.formattedText,
          equals('50'),
        );
        expect(
          state.activeWorksheet
              .getCell(const CellCoordinate(5, 0))
              ?.formattedText,
          equals('60'),
        );
      },
    );

    test('Scenario E: Date series progression', () {
      state.editCellAt(const CellCoordinate(0, 0), '2024-01-01');
      state.editCellAt(const CellCoordinate(1, 0), '2024-01-02');

      state.selectRange(
        CellRange(const CellCoordinate(0, 0), const CellCoordinate(3, 0)),
      );
      state.fillDownSelection();

      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(2, 0))
            ?.formattedText,
        equals('2024-01-03'),
      );
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(3, 0))
            ?.formattedText,
        equals('2024-01-04'),
      );
    });

    test('Scenario F: Alphanumeric pattern progression', () {
      state.editCellAt(const CellCoordinate(0, 0), 'Item 1');
      state.editCellAt(const CellCoordinate(1, 0), 'Item 2');

      state.selectRange(
        CellRange(const CellCoordinate(0, 0), const CellCoordinate(4, 0)),
      );
      state.fillDownSelection();

      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(2, 0))
            ?.formattedText,
        equals('Item 3'),
      );
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(3, 0))
            ?.formattedText,
        equals('Item 4'),
      );
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(4, 0))
            ?.formattedText,
        equals('Item 5'),
      );
    });
  });

  group('Priority 3: Merge & Center Tests', () {
    late Workbook workbook;
    late Worksheet sheet;
    late WorkbookState state;

    setUp(() {
      sheet = Worksheet(id: 'sheet1', name: 'Sheet1');
      workbook = Workbook(
        id: 'wb1',
        title: 'Test Workbook',
        initialSheets: [sheet],
      );
      state = WorkbookState(initialWorkbook: workbook);
    });

    test('Merge & Center unifies range, centers anchor content, and preserves data for undo', () {
      // A1:C1
      state.editCellAt(const CellCoordinate(0, 0), 'Header Text');
      state.editCellAt(const CellCoordinate(0, 1), 'Sub1');
      state.editCellAt(const CellCoordinate(0, 2), 'Sub2');

      final mergeRange = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(0, 2),
      );
      state.selectRange(mergeRange);

      expect(state.isSelectionMerged, isFalse);

      state.mergeAndCenterSelection();

      expect(state.isSelectionMerged, isTrue);
      expect(state.activeWorksheet.mergedRanges.length, equals(1));
      expect(state.activeWorksheet.mergedRanges.first.a1, equals('A1:C1'));

      // Anchor cell has text and center alignment
      final anchor = state.activeWorksheet.getCell(const CellCoordinate(0, 0));
      expect(anchor?.formattedText, equals('Header Text'));
      expect(
        anchor?.style.horizontalAlignment,
        equals(CellHorizontalAlignment.center),
      );

      // Non-anchor cells are cleared from active view
      expect(state.activeWorksheet.getCell(const CellCoordinate(0, 1)), isNull);
      expect(state.activeWorksheet.getCell(const CellCoordinate(0, 2)), isNull);

      // Hit testing & anchor resolution
      expect(
        state.activeWorksheet.resolveAnchor(const CellCoordinate(0, 1)),
        equals(const CellCoordinate(0, 0)),
      );
      expect(
        state.activeWorksheet.resolveAnchor(const CellCoordinate(0, 2)),
        equals(const CellCoordinate(0, 0)),
      );
      expect(
        state.activeWorksheet.isMergedAnchor(const CellCoordinate(0, 0)),
        isTrue,
      );
      expect(
        state.activeWorksheet.isMergedNonAnchor(const CellCoordinate(0, 1)),
        isTrue,
      );

      // Undo restores non-anchor cells and removes merge
      state.undo();
      expect(state.isSelectionMerged, isFalse);
      expect(state.activeWorksheet.mergedRanges, isEmpty);
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(0, 1))
            ?.formattedText,
        equals('Sub1'),
      );
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(0, 2))
            ?.formattedText,
        equals('Sub2'),
      );

      // Redo re-applies merge
      state.redo();
      expect(state.isSelectionMerged, isTrue);
      expect(state.activeWorksheet.mergedRanges.length, equals(1));
    });

    test('Merge variants: Merge Across and Unmerge', () {
      // A1:B2 (2x2)
      final range = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(1, 1),
      );
      state.selectRange(range);

      state.mergeAcrossSelection();

      // Merges each row separately: Row 0 is A1:B1, Row 1 is A2:B2
      expect(state.activeWorksheet.mergedRanges.length, equals(2));
      expect(state.activeWorksheet.mergedRanges[0].a1, equals('A1:B1'));
      expect(state.activeWorksheet.mergedRanges[1].a1, equals('A2:B2'));

      // Unmerge removes both
      state.selectRange(range);
      state.unmergeSelection();
      expect(state.activeWorksheet.mergedRanges, isEmpty);
    });
  });

  group('Priority 4: Conditional Formatting & Dynamic Updates Tests', () {
    late Workbook workbook;
    late Worksheet sheet;
    late WorkbookState state;

    setUp(() {
      sheet = Worksheet(id: 'sheet1', name: 'Sheet1');
      workbook = Workbook(
        id: 'wb1',
        title: 'Test Workbook',
        initialSheets: [sheet],
      );
      state = WorkbookState(initialWorkbook: workbook);
    });

    test('Conditional formatting test with distinct rules, colors, and dynamic edit update', () {
      // A1:A5 containing 10, 20, 30, 40, 50
      for (int i = 0; i < 5; i++) {
        state.editCellAt(CellCoordinate(i, 0), '${(i + 1) * 10}');
      }

      final range = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(4, 0),
      );

      // Rule 1: Greater than 30 -> Red
      state.addConditionalRule(
        ConditionalFormatRule(
          id: 'rule_gt',
          range: range,
          type: ConditionalRuleType.greaterThan,
          value1: '30',
          style: ConditionalStyle.lightRed,
        ),
      );

      // Rule 2: Less than 30 -> Green
      state.addConditionalRule(
        ConditionalFormatRule(
          id: 'rule_lt',
          range: range,
          type: ConditionalRuleType.lessThan,
          value1: '30',
          style: ConditionalStyle.lightGreen,
        ),
      );

      // A1 (10) < 30 -> Green fill
      expect(
        state.getEffectiveCellStyle(const CellCoordinate(0, 0)).fillColor,
        equals(ConditionalStyle.lightGreen.fillColor),
      );
      // A2 (20) < 30 -> Green fill
      expect(
        state.getEffectiveCellStyle(const CellCoordinate(1, 0)).fillColor,
        equals(ConditionalStyle.lightGreen.fillColor),
      );
      // A3 (30) unchanged
      expect(
        state.getEffectiveCellStyle(const CellCoordinate(2, 0)).fillColor,
        isNull,
      );
      // A4 (40) > 30 -> Red fill
      expect(
        state.getEffectiveCellStyle(const CellCoordinate(3, 0)).fillColor,
        equals(ConditionalStyle.lightRed.fillColor),
      );
      // A5 (50) > 30 -> Red fill
      expect(
        state.getEffectiveCellStyle(const CellCoordinate(4, 0)).fillColor,
        equals(ConditionalStyle.lightRed.fillColor),
      );

      // Change 20 to 45 -> Updates appearance immediately to Red fill!
      state.editCellAt(const CellCoordinate(1, 0), '45');
      expect(
        state.getEffectiveCellStyle(const CellCoordinate(1, 0)).fillColor,
        equals(ConditionalStyle.lightRed.fillColor),
      );

      // Clear rules restores base style
      state.clearConditionalRules(range);
      for (int i = 0; i < 5; i++) {
        expect(
          state.getEffectiveCellStyle(CellCoordinate(i, 0)).fillColor,
          isNull,
        );
      }
    });
  });

  group('Priority 5: Ribbon Alignment & UI Widget Tests', () {
    testWidgets(
      'Ribbon displays AutoSum, Fill Down, and Merge & Center cleanly',
      (tester) async {
        final workbook = Workbook.createDefault();
        final state = WorkbookState(initialWorkbook: workbook);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: RibbonBar(state: state)),
          ),
        );
        await tester.pumpAndSettle();

        // Verify ribbon buttons exist
        expect(find.text('AutoSum'), findsWidgets);
        expect(find.text('Fill Down'), findsWidgets);
        expect(find.text('Merge & Center'), findsWidgets);
        expect(find.text('Wrap Text'), findsWidgets);
      },
    );
  });
}
