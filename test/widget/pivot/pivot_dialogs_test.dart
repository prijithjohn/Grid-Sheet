import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/pivot/dialogs/create_pivot_dialog.dart';
import 'package:grid_sheet/features/pivot/dialogs/pivot_field_list_dialog.dart';

void main() {
  group('Pivot Dialogs Widget Tests', () {
    late Workbook workbook;
    late Worksheet sheet;
    late WorkbookState state;

    setUp(() {
      sheet = Worksheet(id: 's1', name: 'SalesData');
      workbook = Workbook(
        id: 'wb1',
        title: 'Test.xlsx',
        initialSheets: [sheet],
      );
      state = WorkbookState(initialWorkbook: workbook);

      // Populate headers & sample data
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(0, 0),
          rawInput: 'Category',
          computedValue: TextCellValue('Category'),
        ),
      );
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(0, 1),
          rawInput: 'Amount',
          computedValue: TextCellValue('Amount'),
        ),
      );

      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(1, 0),
          rawInput: 'Tech',
          computedValue: TextCellValue('Tech'),
        ),
      );
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(1, 1),
          rawInput: '500',
          computedValue: NumberCellValue(500),
        ),
      );
    });

    testWidgets('CreatePivotDialog renders properly with options', (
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
                onPressed: () => CreatePivotDialog.show(context, state),
                child: const Text('Open Pivot'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Pivot'));
      await tester.pumpAndSettle();

      expect(find.text('Create PivotTable'), findsOneWidget);
      expect(find.text('Table / Range'), findsOneWidget);
      expect(find.text('New Worksheet'), findsOneWidget);
      expect(find.text('Existing Worksheet'), findsOneWidget);
      expect(find.text('Include linked PivotChart'), findsOneWidget);

      // Ensure visible and tap OK
      await tester.ensureVisible(find.text('OK'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      // Should have created a new Pivot sheet and opened PivotFieldListDialog
      expect(state.workbook.sheetCount, equals(2));
      expect(find.text('PivotTable Fields'), findsOneWidget);
    });

    testWidgets('PivotFieldListDialog displays 4 quadrants and fields', (
      tester,
    ) async {
      final range = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(1, 1),
      );
      final def = PivotEngine.createDefaultDefinition(
        id: 'p_test',
        name: 'TestPivot',
        sourceSheetId: sheet.id,
        range: range,
        sourceSheet: sheet,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () =>
                    PivotFieldListDialog.show(context, state, definition: def),
                child: const Text('Open Fields'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Fields'));
      await tester.pumpAndSettle();

      expect(find.text('PivotTable Fields'), findsOneWidget);
      expect(find.text('FILTERS'), findsOneWidget);
      expect(find.text('COLUMNS'), findsOneWidget);
      expect(find.text('ROWS'), findsOneWidget);
      expect(find.text('VALUES'), findsOneWidget);

      // Verify action button
      expect(find.text('Update PivotTable'), findsOneWidget);
      await tester.tap(find.text('Update PivotTable'));
      await tester.pumpAndSettle();

      expect(find.text('PivotTable Fields'), findsNothing);
    });
  });
}
