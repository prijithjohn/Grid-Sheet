import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/data_tools/dialogs/column_profiling_dialog.dart';

void main() {
  group('ColumnProfilingDialog Widget Tests', () {
    late Workbook workbook;
    late Worksheet sheet;
    late WorkbookState state;

    setUp(() {
      sheet = Worksheet(id: 's1', name: 'ProfileSheet');
      workbook = Workbook(
        id: 'wb1',
        title: 'Test.xlsx',
        initialSheets: [sheet],
      );
      state = WorkbookState(initialWorkbook: workbook);

      // Col 0: Sales (Numeric)
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(0, 0),
          rawInput: 'Sales',
          computedValue: TextCellValue('Sales'),
        ),
      );
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(1, 0),
          rawInput: '100',
          computedValue: NumberCellValue(100),
        ),
      );
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(2, 0),
          rawInput: '200',
          computedValue: NumberCellValue(200),
        ),
      );

      // Col 1: Region (Text)
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(0, 1),
          rawInput: 'Region',
          computedValue: TextCellValue('Region'),
        ),
      );
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(1, 1),
          rawInput: 'North',
          computedValue: TextCellValue('North'),
        ),
      );
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(2, 1),
          rawInput: 'South',
          computedValue: TextCellValue('South'),
        ),
      );
    });

    testWidgets(
      'ColumnProfilingDialog renders metrics and handles column selection',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => ColumnProfilingDialog.show(
                    context,
                    state,
                    initialRange: CellRange(
                      const CellCoordinate(0, 0),
                      const CellCoordinate(2, 1),
                    ),
                  ),
                  child: const Text('Open Profiling'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Profiling'));
        await tester.pumpAndSettle();

        expect(find.text('Data Profiling & Column Statistics'), findsOneWidget);
        expect(find.text('Select Column: '), findsOneWidget);
        expect(find.text('Numeric'), findsOneWidget); // Badge
        expect(find.text('NUMERICAL METRICS'), findsOneWidget);
        expect(find.text('Sum'), findsOneWidget);
        expect(find.text('Average'), findsOneWidget);

        // Tap Done
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();

        expect(find.text('Data Profiling & Column Statistics'), findsNothing);
      },
    );
  });
}
