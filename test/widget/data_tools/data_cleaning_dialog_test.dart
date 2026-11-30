import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/data_tools/dialogs/data_cleaning_dialog.dart';

void main() {
  testWidgets('trims text and converts numeric text with undo support', (
    tester,
  ) async {
    final workbook = Workbook.createDefault();
    final sheet = workbook.sheets[0];
    sheet.setCell(
      const Cell(
        coordinate: CellCoordinate(0, 0),
        rawInput: '  hello\t ',
        computedValue: TextCellValue('  hello\t '),
      ),
    );
    sheet.setCell(
      const Cell(
        coordinate: CellCoordinate(0, 1),
        rawInput: '0012',
        computedValue: TextCellValue('0012'),
      ),
    );
    final state = WorkbookState(initialWorkbook: workbook);
    state.selectRange(
      CellRange(const CellCoordinate(0, 0), const CellCoordinate(0, 1)),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => DataCleaningDialog.show(context, state: state),
              child: const Text('Open Cleaning'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Cleaning'));
    await tester.pumpAndSettle();
    expect(
      find.text('1 selected cells will change. Undo is available.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('apply_data_cleaning')));
    await tester.pumpAndSettle();
    expect(sheet.getCell(const CellCoordinate(0, 0))?.rawInput, 'hello');
    expect(state.undo(), isTrue);
    expect(sheet.getCell(const CellCoordinate(0, 0))?.rawInput, '  hello\t ');

    await tester.tap(find.text('Open Cleaning'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('data_cleaning_operation')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Convert Text Numbers').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('apply_data_cleaning')));
    await tester.pumpAndSettle();
    expect(sheet.getCell(const CellCoordinate(0, 1))?.rawInput, '12');
    expect(
      sheet.getCell(const CellCoordinate(0, 1))?.computedValue,
      const NumberCellValue(12),
    );
  });
}
