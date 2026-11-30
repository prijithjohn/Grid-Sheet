import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/data_tools/dialogs/remove_duplicates_dialog.dart';

void main() {
  testWidgets('removes duplicates by chosen columns and supports undo/redo', (
    tester,
  ) async {
    final workbook = Workbook.createDefault();
    final sheet = workbook.sheets[0];
    final rows = [
      ['Name', 'Department', 'Score'],
      ['Maya', 'Sales', '10'],
      ['Maya', 'Sales', '20'],
      ['Lee', 'HR', '30'],
    ];
    for (var row = 0; row < rows.length; row++) {
      for (var column = 0; column < rows[row].length; column++) {
        sheet.setCell(
          Cell.fromInput(CellCoordinate(row, column), rows[row][column]),
        );
      }
    }
    sheet.setNote(
      const CellNote(coordinate: CellCoordinate(3, 0), text: 'Keep with Lee'),
    );
    sheet.setNote(
      const CellNote(coordinate: CellCoordinate(2, 0), text: 'Duplicate note'),
    );
    sheet.setCell(Cell.fromInput(const CellCoordinate(0, 4), 'outside'));

    final state = WorkbookState(initialWorkbook: workbook);
    state.selectRange(
      CellRange(const CellCoordinate(0, 0), const CellCoordinate(3, 2)),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () =>
                  RemoveDuplicatesDialog.show(context, state: state),
              child: const Text('Open Remove Duplicates'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Remove Duplicates'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My data has headers'));
    await tester.tap(find.byKey(const Key('duplicate_column_2')));
    await tester.pumpAndSettle();

    expect(
      find.text('1 duplicate rows; 2 unique data rows will remain.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('apply_remove_duplicates')));
    await tester.pumpAndSettle();

    expect(sheet.getCell(const CellCoordinate(0, 0))?.rawInput, 'Name');
    expect(sheet.getCell(const CellCoordinate(1, 0))?.rawInput, 'Maya');
    expect(sheet.getCell(const CellCoordinate(1, 2))?.rawInput, '10');
    expect(sheet.getCell(const CellCoordinate(2, 0))?.rawInput, 'Lee');
    expect(sheet.getCell(const CellCoordinate(2, 2))?.rawInput, '30');
    expect(sheet.getCell(const CellCoordinate(3, 0)), isNull);
    expect(sheet.getCell(const CellCoordinate(0, 4))?.rawInput, 'outside');
    expect(sheet.getNote(const CellCoordinate(2, 0))?.text, 'Keep with Lee');
    expect(sheet.getNote(const CellCoordinate(1, 0)), isNull);

    expect(state.undo(), isTrue);
    expect(sheet.getCell(const CellCoordinate(2, 0))?.rawInput, 'Maya');
    expect(sheet.getNote(const CellCoordinate(2, 0))?.text, 'Duplicate note');
    expect(sheet.getNote(const CellCoordinate(3, 0))?.text, 'Keep with Lee');
    expect(state.redo(), isTrue);
    expect(sheet.getCell(const CellCoordinate(2, 0))?.rawInput, 'Lee');
  });
}
