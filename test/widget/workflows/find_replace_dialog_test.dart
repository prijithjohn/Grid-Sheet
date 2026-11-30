import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/find_replace/dialogs/find_replace_dialog.dart';

void main() {
  group('Phase 08: Find and Replace Dialog Widget Tests', () {
    testWidgets('mounts and renders Find and Replace tabs and fields', (
      tester,
    ) async {
      final workbook = Workbook.createDefault();
      final sheet = workbook.sheets[0];
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Apple Pie'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'Banana Split'));
      final state = WorkbookState(initialWorkbook: workbook);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () {
                    FindReplaceDialog.show(context, state: state);
                  },
                  child: const Text('Open Dialog'),
                );
              },
            ),
          ),
        ),
      );

      // Tap to open dialog
      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsOneWidget);
      expect(find.text('Find'), findsWidgets);
      expect(find.text('Replace'), findsWidgets);
      expect(find.text('Match case'), findsOneWidget);
      expect(find.text('Find Next'), findsOneWidget);

      // Enter search term
      await tester.enterText(find.byType(TextField).first, 'Apple');
      await tester.pumpAndSettle();

      // Find next match
      await tester.tap(find.text('Find Next'));
      await tester.pumpAndSettle();

      expect(find.text('Match 1 of 1'), findsOneWidget);
    });

    testWidgets('Replace tab allows replacing matches', (tester) async {
      final workbook = Workbook.createDefault();
      final sheet = workbook.sheets[0];
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Fox'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'Fox'));
      final state = WorkbookState(initialWorkbook: workbook);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () {
                    FindReplaceDialog.show(
                      context,
                      state: state,
                      initialTab: 1,
                    );
                  },
                  child: const Text('Open Replace Dialog'),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Replace Dialog'));
      await tester.pumpAndSettle();

      // Enter Find and Replace texts
      final textFields = find.byType(TextField);
      expect(textFields, findsNWidgets(2));
      await tester.enterText(textFields.at(0), 'Fox');
      await tester.enterText(textFields.at(1), 'Wolf');
      await tester.pumpAndSettle();

      // Tap Replace All
      await tester.tap(find.text('Replace All'));
      await tester.pumpAndSettle();

      // Verify cells updated
      expect(sheet.getCell(const CellCoordinate(0, 0))?.rawInput, 'Wolf');
      expect(sheet.getCell(const CellCoordinate(1, 0))?.rawInput, 'Wolf');
    });

    testWidgets(
      'Find Next and Find Previous navigate through multiple matches',
      (tester) async {
        final workbook = Workbook.createDefault();
        final sheet = workbook.sheets[0];
        sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'GridAlpha'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(1, 1), 'GridBeta'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(2, 2), 'GridGamma'));
        final state = WorkbookState(initialWorkbook: workbook);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  return ElevatedButton(
                    onPressed: () =>
                        FindReplaceDialog.show(context, state: state),
                    child: const Text('Open Dialog'),
                  );
                },
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Dialog'));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField).first, 'Grid');
        await tester.pumpAndSettle();

        // Find first
        await tester.tap(find.text('Find Next'));
        await tester.pumpAndSettle();
        expect(find.text('Match 1 of 3'), findsOneWidget);
        expect(state.selection.primaryCell, const CellCoordinate(0, 0));

        // Find next -> match 2
        await tester.tap(find.text('Find Next'));
        await tester.pumpAndSettle();
        expect(find.text('Match 2 of 3'), findsOneWidget);
        expect(state.selection.primaryCell, const CellCoordinate(1, 1));

        // Find previous -> match 1
        await tester.tap(find.text('Find Prev'));
        await tester.pumpAndSettle();
        expect(find.text('Match 1 of 3'), findsOneWidget);
        expect(state.selection.primaryCell, const CellCoordinate(0, 0));
      },
    );

    testWidgets('Replace single match replaces one occurrence and advances', (
      tester,
    ) async {
      final workbook = Workbook.createDefault();
      final sheet = workbook.sheets[0];
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Item Alpha'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'Item Beta'));
      final state = WorkbookState(initialWorkbook: workbook);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () => FindReplaceDialog.show(
                    context,
                    state: state,
                    initialTab: 1,
                  ),
                  child: const Text('Open Replace Dialog'),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Replace Dialog'));
      await tester.pumpAndSettle();

      final textFields = find.byType(TextField);
      await tester.enterText(textFields.at(0), 'Item');
      await tester.enterText(textFields.at(1), 'Product');
      await tester.pumpAndSettle();

      // Single Replace button (OutlinedButton)
      await tester.tap(find.widgetWithText(OutlinedButton, 'Replace'));
      await tester.pumpAndSettle();

      // First cell replaced, second cell untouched
      expect(
        sheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        'Product Alpha',
      );
      expect(sheet.getCell(const CellCoordinate(1, 0))?.rawInput, 'Item Beta');

      // Undo reverts the single replace
      state.undo();
      expect(sheet.getCell(const CellCoordinate(0, 0))?.rawInput, 'Item Alpha');
    });

    testWidgets(
      'Find All renders results table and clicking row navigates to cell',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1000, 700));

        final workbook = Workbook.createDefault();
        final sheet = workbook.sheets[0];
        sheet.setCell(
          Cell.fromInput(const CellCoordinate(0, 0), 'Report 2024'),
        );
        sheet.setCell(
          Cell.fromInput(const CellCoordinate(2, 3), 'Report 2025'),
        );
        final state = WorkbookState(initialWorkbook: workbook);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () =>
                      FindReplaceDialog.show(context, state: state),
                  child: const Text('Open Dialog'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Dialog'));
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField).first, 'Report');
        await tester.pumpAndSettle();

        // Tap Find All
        await tester.tap(find.text('Find All'));
        await tester.pumpAndSettle();

        expect(find.text('2 cell(s) found.'), findsOneWidget);
        expect(find.text('A1'), findsOneWidget);
        expect(find.text('D3'), findsOneWidget);

        // Tap second match row
        await tester.tap(find.text('D3'));
        await tester.pumpAndSettle();

        expect(state.selection.primaryCell, const CellCoordinate(2, 3));
      },
    );
  });
}
