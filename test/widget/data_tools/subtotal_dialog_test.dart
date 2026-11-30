import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/data_tools/dialogs/subtotal_dialog.dart';

void main() {
  group('SubtotalDialog Widget Tests', () {
    late Workbook workbook;
    late Worksheet sheet;
    late WorkbookState state;

    setUp(() {
      sheet = Worksheet(id: 's1', name: 'Sales');
      workbook = Workbook(
        id: 'wb1',
        title: 'Test.xlsx',
        initialSheets: [sheet],
      );
      state = WorkbookState(initialWorkbook: workbook);

      // Setup table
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
          rawInput: 'Revenue',
          computedValue: TextCellValue('Revenue'),
        ),
      );

      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(1, 0),
          rawInput: 'IT',
          computedValue: TextCellValue('IT'),
        ),
      );
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(1, 1),
          rawInput: '500',
          computedValue: NumberCellValue(500),
        ),
      );

      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(2, 0),
          rawInput: 'IT',
          computedValue: TextCellValue('IT'),
        ),
      );
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(2, 1),
          rawInput: '300',
          computedValue: NumberCellValue(300),
        ),
      );
    });

    testWidgets('SubtotalDialog renders controls and applies subtotal', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => SubtotalDialog.show(context, state),
                child: const Text('Open Subtotal'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Subtotal'));
      await tester.pumpAndSettle();

      expect(find.text('Subtotal'), findsOneWidget);
      expect(find.text('At each change in:'), findsOneWidget);
      expect(find.text('Use function:'), findsOneWidget);
      expect(find.text('Add subtotal to:'), findsOneWidget);
      expect(find.text('Replace current subtotals'), findsOneWidget);

      // Tap OK
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      // Check that subtotal rows were created
      expect(sheet.outline.rowGroups.isNotEmpty, isTrue);
      final itTotalCell = sheet.getCell(const CellCoordinate(3, 0));
      expect(itTotalCell?.displayValue, equals('IT Total'));
    });
  });
}
