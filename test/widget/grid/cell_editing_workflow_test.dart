import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/formula_bar/widgets/formula_bar.dart';
import 'package:grid_sheet/features/grid/widgets/grid_viewport.dart';
import 'package:grid_sheet/features/workbook/screens/workbook_screen.dart';

void main() {
  group('Web & Desktop Cell Editing Workflow Tests', () {
    testWidgets(
      'Single-clicking a cell and typing initiates edit mode, synchronizes with formula bar, and Enter commits',
      (tester) async {
        final workbook = Workbook.createDefault();
        final state = WorkbookState(initialWorkbook: workbook);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  FormulaBar(state: state),
                  Expanded(child: GridViewport(state: state)),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Single tap on cell A1
        await tester.tapAt(const Offset(60, 60));
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();

        expect(state.selection.primaryCell, const CellCoordinate(0, 0));

        // 2. Type characters directly
        state.startEditing(initialText: 'Hello');
        await tester.pump();

        expect(state.isEditing, isTrue);
        expect(state.editingText, 'Hello');

        // Formula bar text field reflects the in-flight editing text
        final formulaTextField = find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              w.decoration?.hintText == 'Enter a value or =formula',
        );
        expect(formulaTextField, findsOneWidget);
        final editableText = tester.widget<TextField>(formulaTextField);
        expect(editableText.controller?.text, 'Hello');

        // 3. Commit with Enter
        state.commitEdit(advanceDown: true);
        await tester.pumpAndSettle();

        expect(state.isEditing, isFalse);
        expect(
          state.activeWorksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
          'Hello',
        );
        // Selection moves down to A2
        expect(state.selection.primaryCell, const CellCoordinate(1, 0));
      },
    );

    testWidgets('Tab commits in-flight edit and advances to the right', (
      tester,
    ) async {
      final workbook = Workbook.createDefault();
      final state = WorkbookState(initialWorkbook: workbook);

      state.selectCell(const CellCoordinate(0, 0));
      state.startEditing(initialText: 'Column1');
      expect(state.isEditing, isTrue);

      // Tab commit
      state.commitEdit(advanceRight: true);
      expect(state.isEditing, isFalse);
      expect(
        state.activeWorksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        'Column1',
      );
      expect(state.selection.primaryCell, const CellCoordinate(0, 1));
    });

    testWidgets('Escape cancels in-flight edit and preserves original value', (
      tester,
    ) async {
      final workbook = Workbook.createDefault();
      final sheet = workbook.activeSheet;
      sheet.setCell(
        CellModel.fromInput(const CellCoordinate(0, 0), 'Original'),
      );
      final state = WorkbookState(initialWorkbook: workbook);

      state.selectCell(const CellCoordinate(0, 0));
      state.startEditing(initialText: 'Modified');
      expect(state.isEditing, isTrue);
      expect(state.editingText, 'Modified');

      state.cancelEdit();
      expect(state.isEditing, isFalse);
      expect(
        state.activeWorksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        'Original',
      );
    });

    testWidgets(
      'Minimum Acceptance Test: A1=10, A2=20, A3==SUM(A1:A2) -> 30, update A2 to 50 -> 60, undo and redo',
      (tester) async {
        final workbook = Workbook.createDefault();
        final state = WorkbookState(initialWorkbook: workbook);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: WorkbookScreen(state: state)),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Enter 10 in A1
        state.selectCell(const CellCoordinate(0, 0));
        state.startEditing(initialText: '10');
        state.commitEdit(advanceDown: true);
        await tester.pumpAndSettle();

        expect(
          state.activeWorksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
          '10',
        );

        // 2. Enter 20 in A2
        state.selectCell(const CellCoordinate(1, 0));
        state.startEditing(initialText: '20');
        state.commitEdit(advanceDown: true);
        await tester.pumpAndSettle();

        expect(
          state.activeWorksheet.getCell(const CellCoordinate(1, 0))?.rawInput,
          '20',
        );

        // 3. Enter =SUM(A1:A2) in A3
        state.selectCell(const CellCoordinate(2, 0));
        state.startEditing(initialText: '=SUM(A1:A2)');
        state.commitEdit();
        await tester.pumpAndSettle();

        // 4. Verify A3 displays 30
        final a3Cell = state.activeWorksheet.getCell(
          const CellCoordinate(2, 0),
        );
        expect(a3Cell?.rawInput, '=SUM(A1:A2)');
        expect((a3Cell?.value as NumberCellValue).value, 30.0);
        expect(a3Cell?.formattedText, '30');

        // 5. Change A2 to 50
        state.selectCell(const CellCoordinate(1, 0));
        state.startEditing(initialText: '50');
        state.commitEdit();
        await tester.pumpAndSettle();

        // 6. Verify A3 updates to 60
        final a3Updated = state.activeWorksheet.getCell(
          const CellCoordinate(2, 0),
        );
        expect((a3Updated?.value as NumberCellValue).value, 60.0);
        expect(a3Updated?.formattedText, '60');

        // 7. Undo the edit
        state.undo();
        await tester.pumpAndSettle();

        final a2Undo = state.activeWorksheet.getCell(
          const CellCoordinate(1, 0),
        );
        expect(a2Undo?.rawInput, '20');
        final a3Undo = state.activeWorksheet.getCell(
          const CellCoordinate(2, 0),
        );
        expect((a3Undo?.value as NumberCellValue).value, 30.0);
        expect(a3Undo?.formattedText, '30');

        // 8. Redo the edit
        state.redo();
        await tester.pumpAndSettle();

        final a2Redo = state.activeWorksheet.getCell(
          const CellCoordinate(1, 0),
        );
        expect(a2Redo?.rawInput, '50');
        final a3Redo = state.activeWorksheet.getCell(
          const CellCoordinate(2, 0),
        );
        expect((a3Redo?.value as NumberCellValue).value, 60.0);
        expect(a3Redo?.formattedText, '60');
      },
    );

    testWidgets(
      'UI-driven Formula Bar editing: enter 10 into A1 via Formula Bar',
      (tester) async {
        final workbook = Workbook.createDefault();
        final state = WorkbookState(initialWorkbook: workbook);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: WorkbookScreen(state: state)),
          ),
        );
        await tester.pumpAndSettle();

        // Find formula bar input field
        final formulaTextField = find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              w.decoration?.hintText == 'Enter a value or =formula',
        );
        expect(formulaTextField, findsOneWidget);

        // Enter '10' into formula bar and submit
        await tester.enterText(formulaTextField, '10');
        await tester.pump();
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();

        // Check cell A1
        final a1Cell = state.activeWorksheet.getCell(
          const CellCoordinate(0, 0),
        );
        expect(a1Cell?.rawInput, '10');
        expect(a1Cell?.formattedText, '10');
      },
    );

    testWidgets('UI-driven Grid typing: tap A1, type 10, press Enter', (
      tester,
    ) async {
      final workbook = Workbook.createDefault();
      final state = WorkbookState(initialWorkbook: workbook);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: WorkbookScreen(state: state)),
        ),
      );
      await tester.pumpAndSettle();

      // Find the GridViewport widget
      final gridFinder = find.byType(GridViewport);
      expect(gridFinder, findsOneWidget);

      // Tap on cell A1 in the grid.
      // The grid body starts after row header (40px) and col header (24px).
      // In the whole screen, title bar (36), ribbon (88), formula bar (28) are above.
      // Let's find the GridViewport top-left:
      final gridRect = tester.getRect(gridFinder);
      // Row header is 40 wide, col header is 24 high.
      // Cell A1 is at gridRect.left + 40 + 10, gridRect.top + 24 + 10
      final a1Center = Offset(gridRect.left + 50, gridRect.top + 35);
      await tester.tapAt(a1Center);
      await tester.pumpAndSettle();

      expect(state.selection.primaryCell, const CellCoordinate(0, 0));

      // 1. Enter 10 into A1 purely through keyboard
      await tester.sendKeyEvent(LogicalKeyboardKey.digit1, character: '1');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.digit0, character: '0');
      await tester.pump();
      expect(state.isEditing, isTrue);
      expect(state.editingText, '10');

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      // Check cell A1
      final a1Cell = state.activeWorksheet.getCell(const CellCoordinate(0, 0));
      expect(a1Cell?.rawInput, '10');
      expect(a1Cell?.formattedText, '10');
      expect(state.selection.primaryCell, const CellCoordinate(1, 0));

      // 2. Enter 20 into A2 purely through keyboard
      await tester.sendKeyEvent(LogicalKeyboardKey.digit2, character: '2');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.digit0, character: '0');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      final a2Cell = state.activeWorksheet.getCell(const CellCoordinate(1, 0));
      expect(a2Cell?.rawInput, '20');
      expect(a2Cell?.formattedText, '20');
      expect(state.selection.primaryCell, const CellCoordinate(2, 0));

      // 3. Enter =SUM(A1:A2) into A3
      await tester.sendKeyEvent(LogicalKeyboardKey.equal, character: '=');
      await tester.pump();
      for (final char in 'SUM(A1:A2)'.split('')) {
        await tester.sendKeyEvent(LogicalKeyboardKey.space, character: char);
        await tester.pump();
      }
      expect(state.editingText, '=SUM(A1:A2)');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      final a3Cell = state.activeWorksheet.getCell(const CellCoordinate(2, 0));
      expect(a3Cell?.rawInput, '=SUM(A1:A2)');
      expect((a3Cell?.value as NumberCellValue).value, 30.0);
      expect(a3Cell?.formattedText, '30');

      // 4. Tap A2 and change it to 50
      final a2Center = Offset(gridRect.left + 50, gridRect.top + 35 + 24);
      await tester.tapAt(a2Center);
      await tester.pumpAndSettle();
      expect(state.selection.primaryCell, const CellCoordinate(1, 0));

      await tester.sendKeyEvent(LogicalKeyboardKey.digit5, character: '5');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.digit0, character: '0');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      final a2Updated = state.activeWorksheet.getCell(
        const CellCoordinate(1, 0),
      );
      expect(a2Updated?.rawInput, '50');
      final a3Updated = state.activeWorksheet.getCell(
        const CellCoordinate(2, 0),
      );
      expect((a3Updated?.value as NumberCellValue).value, 60.0);
      expect(a3Updated?.formattedText, '60');

      // 5. Undo change
      state.undo();
      await tester.pumpAndSettle();
      final a2Undo = state.activeWorksheet.getCell(const CellCoordinate(1, 0));
      expect(a2Undo?.rawInput, '20');
      final a3Undo = state.activeWorksheet.getCell(const CellCoordinate(2, 0));
      expect((a3Undo?.value as NumberCellValue).value, 30.0);
      expect(a3Undo?.formattedText, '30');

      // 6. Redo change
      state.redo();
      await tester.pumpAndSettle();
      final a2Redo = state.activeWorksheet.getCell(const CellCoordinate(1, 0));
      expect(a2Redo?.rawInput, '50');
      final a3Redo = state.activeWorksheet.getCell(const CellCoordinate(2, 0));
      expect((a3Redo?.value as NumberCellValue).value, 60.0);
      expect(a3Redo?.formattedText, '60');

      // 7. Selecting A1 again shows '10' in formula bar
      await tester.tapAt(a1Center);
      await tester.pumpAndSettle();
      expect(state.selection.primaryCell, const CellCoordinate(0, 0));
      expect(state.activeCellInput, '10');

      final formulaBarFinder = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.decoration?.hintText == 'Enter a value or =formula',
      );
      final formulaField = tester.widget<TextField>(formulaBarFinder);
      expect(formulaField.controller?.text, '10');
    });
  });
}
