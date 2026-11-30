import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/data_tools/dialogs/goal_seek_dialog.dart';

void main() {
  group('GoalSeekDialog Widget Tests', () {
    testWidgets(
      'renders input form, solves equation, and commits solution on OK',
      (tester) async {
        final workbook = Workbook.createDefault();
        final state = WorkbookState(initialWorkbook: workbook);
        final sheet = state.activeWorksheet;

        // A1 = 5 (Changing cell)
        sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), '5'));
        // B1 = A1 * 10 = 50 (Set cell)
        state.formulaEngine.setCellInput(
          sheet,
          const CellCoordinate(0, 1),
          '=A1*10',
          workbook: workbook,
        );

        // Select B1
        state.selectCell(const CellCoordinate(0, 1));

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => GoalSeekDialog.show(context, state),
                  child: const Text('Open Goal Seek'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Goal Seek'));
        await tester.pumpAndSettle();

        expect(find.text('Goal Seek'), findsOneWidget);
        expect(find.text('Set cell:'), findsOneWidget);
        expect(find.text('To value:'), findsOneWidget);
        expect(find.text('By changing cell:'), findsOneWidget);

        // Verify Set cell is auto-populated with B1
        final textFields = find.byType(TextField);
        expect(textFields, findsNWidgets(3));

        // Enter target value 200 in "To value:" (field 1)
        await tester.enterText(textFields.at(1), '200');
        // Enter changing cell "A1" in "By changing cell:" (field 2)
        await tester.enterText(textFields.at(2), 'A1');
        await tester.pumpAndSettle();

        // Tap OK to solve
        await tester.tap(find.widgetWithText(ElevatedButton, 'OK'));
        await tester.pumpAndSettle();

        // Now in Status View
        expect(find.text('Goal Seek Status'), findsOneWidget);
        expect(find.text('Target value:'), findsOneWidget);
        expect(find.text('200'), findsOneWidget);
        expect(find.text('20.0'), findsOneWidget); // Changing cell solution 20

        // Commit solution with OK button
        await tester.tap(find.widgetWithText(ElevatedButton, 'OK'));
        await tester.pumpAndSettle();

        // Dialog closed and cell A1 updated to solution 20.0
        expect(sheet.getCell(const CellCoordinate(0, 0))?.rawInput, '20.0');
        expect(
          sheet.getCell(const CellCoordinate(0, 1))?.computedValue,
          const NumberCellValue(200),
        );

        // Test undo restores original 5
        state.undo();
        expect(sheet.getCell(const CellCoordinate(0, 0))?.rawInput, '5');
        expect(
          sheet.getCell(const CellCoordinate(0, 1))?.computedValue,
          const NumberCellValue(50),
        );
      },
    );
  });
}
