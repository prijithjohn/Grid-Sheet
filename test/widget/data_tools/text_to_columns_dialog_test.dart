import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/data_tools/dialogs/text_to_columns_dialog.dart';

void main() {
  testWidgets('previews, confirms overwrite, applies and undoes split', (
    tester,
  ) async {
    final workbook = Workbook.createDefault();
    final sheet = workbook.sheets[0];
    sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'red,1'));
    sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'blue,2'));
    sheet.setCell(Cell.fromInput(const CellCoordinate(0, 2), 'existing'));
    final state = WorkbookState(initialWorkbook: workbook);
    state.selectRange(
      CellRange(const CellCoordinate(0, 0), const CellCoordinate(1, 0)),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => TextToColumnsDialog.show(context, state: state),
              child: const Text('Open Split'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Split'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('text_to_columns_destination')),
      'C1',
    );
    await tester.pumpAndSettle();

    expect(find.text('[red]  [1]'), findsOneWidget);
    expect(
      tester
          .widget<ElevatedButton>(
            find.byKey(const Key('apply_text_to_columns')),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Overwrite non-empty destination cells'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('apply_text_to_columns')));
    await tester.pumpAndSettle();

    expect(sheet.getCell(const CellCoordinate(0, 2))?.rawInput, 'red');
    expect(sheet.getCell(const CellCoordinate(0, 3))?.rawInput, '1');
    expect(sheet.getCell(const CellCoordinate(1, 2))?.rawInput, 'blue');
    expect(sheet.getCell(const CellCoordinate(1, 3))?.rawInput, '2');
    expect(state.undo(), isTrue);
    expect(sheet.getCell(const CellCoordinate(0, 2))?.rawInput, 'existing');
    expect(sheet.getCell(const CellCoordinate(0, 3)), isNull);
    expect(state.redo(), isTrue);
    expect(sheet.getCell(const CellCoordinate(0, 2))?.rawInput, 'red');
  });
}
