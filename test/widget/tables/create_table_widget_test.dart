import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:grid_sheet/app/state/selection_state.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/tables/dialogs/create_table_dialog.dart';
import 'package:grid_sheet/features/workbook/widgets/ribbon_bar.dart';

void main() {
  group('CreateTableDialog & Insert -> Table Workflow', () {
    late WorkbookState state;

    setUp(() {
      final sheet = Worksheet(id: 'sheet1', name: 'Sheet1');
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Item'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'Qty'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'Widget'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 1), '42'));

      final workbook = Workbook(
        id: 'wb1',
        title: 'TableTest',
        initialSheets: [sheet],
      );
      state = WorkbookState(
        initialWorkbook: workbook,
        initialSelection: SelectionState(
          primaryCell: const CellCoordinate(0, 0),
          activeRange: CellRange.fromBounds(
            topRow: 0,
            bottomRow: 1,
            leftCol: 0,
            rightCol: 1,
          ),
        ),
      );
    });

    testWidgets('CreateTableDialog shows initial range and cancels cleanly', (
      tester,
    ) async {
      CreateTableConfig? result;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  result = await CreateTableDialog.show(
                    context,
                    state: state,
                    initialRange: state.selection.activeRange,
                    initialHasHeaders: true,
                  );
                },
                child: const Text('Launch Dialog'),
              ),
            ),
          ),
        ),
      );

      // Launch dialog
      await tester.tap(find.text('Launch Dialog'));
      await tester.pumpAndSettle();

      expect(find.text('Create Table'), findsOneWidget);
      expect(find.text('Where is the data for your table?'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('create_table_range_input')),
        findsOneWidget,
      );
      expect(find.text('A1:B2'), findsOneWidget);

      // Tap Cancel button
      await tester.tap(
        find.byKey(const ValueKey('create_table_cancel_button')),
      );
      await tester.pumpAndSettle();

      // Dialog closed and result is null
      expect(find.text('Create Table'), findsNothing);
      expect(result, isNull);
      expect(state.activeWorksheet.tables.isEmpty, isTrue);
    });

    testWidgets('CreateTableDialog validates invalid range input', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => CreateTableDialog.show(
                  context,
                  state: state,
                  initialRange: state.selection.activeRange,
                ),
                child: const Text('Launch Dialog'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Launch Dialog'));
      await tester.pumpAndSettle();

      // Clear input text to simulate empty range
      final inputFinder = find.byKey(
        const ValueKey('create_table_range_input'),
      );
      await tester.enterText(inputFinder, '');
      await tester.tap(find.byKey(const ValueKey('create_table_ok_button')));
      await tester.pumpAndSettle();

      // Error prompt appears
      expect(
        find.text('Please specify a cell range (e.g. A1:D10).'),
        findsOneWidget,
      );

      // Enter invalid format
      await tester.enterText(inputFinder, 'InvalidSyntax!!');
      await tester.tap(find.byKey(const ValueKey('create_table_ok_button')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Invalid range'), findsOneWidget);
    });

    testWidgets('CreateTableDialog prevents overlapping table range', (
      tester,
    ) async {
      // Pre-create Table1 in A1:B2
      state.createTable(
        range: CellRange.fromBounds(
          topRow: 0,
          bottomRow: 1,
          leftCol: 0,
          rightCol: 1,
        ),
      );
      expect(state.activeWorksheet.tables.length, 1);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => CreateTableDialog.show(
                  context,
                  state: state,
                  initialRange: CellRange.fromBounds(
                    topRow: 1,
                    bottomRow: 3,
                    leftCol: 0,
                    rightCol: 2,
                  ),
                ),
                child: const Text('Launch Dialog'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Launch Dialog'));
      await tester.pumpAndSettle();

      // Try confirming overlapping range
      await tester.tap(find.byKey(const ValueKey('create_table_ok_button')));
      await tester.pumpAndSettle();

      // Overlap error displayed
      expect(
        find.textContaining('overlaps with an existing table'),
        findsOneWidget,
      );
      expect(state.activeWorksheet.tables.length, 1);
    });

    testWidgets('RibbonBar Insert tab -> Table button workflow creates table', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: RibbonBar(state: state)),
        ),
      );

      // 1. Switch to Insert tab
      final insertTabFinder = find.text('Insert');
      expect(insertTabFinder, findsOneWidget);
      await tester.tap(insertTabFinder);
      await tester.pumpAndSettle();

      // 2. Tap Table button in Ribbon
      final tableButtonFinder = find.text('Table');
      expect(tableButtonFinder, findsOneWidget);
      await tester.tap(tableButtonFinder);
      await tester.pumpAndSettle();

      // 3. Dialog is displayed with pre-filled range
      expect(find.text('Create Table'), findsOneWidget);
      expect(find.text('A1:B2'), findsOneWidget);

      // 4. Confirm with OK
      await tester.tap(find.byKey(const ValueKey('create_table_ok_button')));
      await tester.pumpAndSettle();

      // 5. Table created on worksheet
      expect(state.activeWorksheet.tables.length, 1);
      final created = state.activeWorksheet.tables.first;
      expect(created.range.a1, 'A1:B2');
      expect(created.columnNames, ['Item', 'Qty']);
      expect(state.activeWorksheet.filter, isNotNull);
    });

    testWidgets(
      'RibbonBar Insert Table with headers unchecked inserts row without overwriting data',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: RibbonBar(state: state)),
          ),
        );

        // Switch to Insert tab
        await tester.tap(find.text('Insert'));
        await tester.pumpAndSettle();

        // Tap Table button
        await tester.tap(find.text('Table'));
        await tester.pumpAndSettle();

        // Uncheck "My table has headers" checkbox
        final checkboxFinder = find.byKey(
          const ValueKey('create_table_headers_checkbox'),
        );
        expect(checkboxFinder, findsOneWidget);
        await tester.tap(checkboxFinder);
        await tester.pumpAndSettle();

        // Confirm
        await tester.tap(find.byKey(const ValueKey('create_table_ok_button')));
        await tester.pumpAndSettle();

        // Verify table created with generated headers
        expect(state.activeWorksheet.tables.length, 1);
        final table = state.activeWorksheet.tables.first;
        expect(table.columnNames, ['Column1', 'Column2']);

        // Generated headers in Row 0
        expect(
          state.activeWorksheet
              .getCell(const CellCoordinate(0, 0))
              ?.formattedText,
          'Column1',
        );
        expect(
          state.activeWorksheet
              .getCell(const CellCoordinate(0, 1))
              ?.formattedText,
          'Column2',
        );

        // Original data safely shifted down into Row 1 & Row 2 with zero data loss
        expect(
          state.activeWorksheet
              .getCell(const CellCoordinate(1, 0))
              ?.formattedText,
          'Item',
        );
        expect(
          state.activeWorksheet
              .getCell(const CellCoordinate(1, 1))
              ?.formattedText,
          'Qty',
        );
        expect(
          state.activeWorksheet
              .getCell(const CellCoordinate(2, 0))
              ?.formattedText,
          'Widget',
        );
        expect(
          state.activeWorksheet
              .getCell(const CellCoordinate(2, 1))
              ?.formattedText,
          '42',
        );
      },
    );

    testWidgets(
      'RibbonBar Undo and Redo buttons revert and restore Table creation',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: RibbonBar(state: state)),
          ),
        );

        // Create table
        await tester.tap(find.text('Insert'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Table'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('create_table_ok_button')));
        await tester.pumpAndSettle();

        expect(state.activeWorksheet.tables.length, 1);
        expect(state.canUndo, isTrue);

        // Switch to Home tab to access Undo/Redo buttons
        await tester.tap(find.text('Home'));
        await tester.pumpAndSettle();

        // Tap Undo button
        final undoButtonFinder = find.widgetWithText(InkWell, 'Undo');
        expect(undoButtonFinder, findsOneWidget);
        await tester.tap(undoButtonFinder);
        await tester.pumpAndSettle();

        // Table should be removed and styles restored
        expect(state.activeWorksheet.tables.isEmpty, isTrue);
        expect(state.activeWorksheet.filter, isNull);
        expect(state.canRedo, isTrue);

        // Tap Redo button
        final redoButtonFinder = find.widgetWithText(InkWell, 'Redo');
        expect(redoButtonFinder, findsOneWidget);
        await tester.tap(redoButtonFinder);
        await tester.pumpAndSettle();

        // Table should be restored
        expect(state.activeWorksheet.tables.length, 1);
        expect(state.activeWorksheet.filter, isNotNull);
      },
    );
  });
}
