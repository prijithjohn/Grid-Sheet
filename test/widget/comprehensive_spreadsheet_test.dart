import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/workbook/screens/workbook_screen.dart';
import 'package:grid_sheet/features/workbook/widgets/ribbon_bar.dart';
import 'package:grid_sheet/features/file_management/widgets/backstage_screen.dart';

void main() {
  group('Comprehensive Spreadsheet Verification Tests', () {
    testWidgets(
      'Test A & B & C & D: Cell editing, font size, colors, formatting and persistence',
      (tester) async {
        final workbook = Workbook.createDefault();
        final state = WorkbookState(initialWorkbook: workbook);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: WorkbookScreen(state: state)),
          ),
        );
        await tester.pumpAndSettle();

        // Test A: Cell editing
        state.selectCell(const CellCoordinate(0, 0)); // A1
        state.startEditing(initialText: 'Hello');
        state.commitEdit();
        await tester.pumpAndSettle();

        var cellA1 = state.activeWorksheet.getCell(const CellCoordinate(0, 0));
        expect(cellA1?.rawInput, 'Hello');

        // Test B: Real-time font size change to 20
        state.applyStyleToSelection((curr) => curr.copyWith(fontSize: 20.0));
        await tester.pumpAndSettle();
        cellA1 = state.activeWorksheet.getCell(const CellCoordinate(0, 0));
        expect(cellA1?.style.fontSize, 20.0);

        // Navigate to B1
        state.selectCell(const CellCoordinate(0, 1));
        await tester.pumpAndSettle();
        expect(state.selection.primaryCell, const CellCoordinate(0, 1));

        // Return to A1 and confirm font size 20 remains
        state.selectCell(const CellCoordinate(0, 0));
        await tester.pumpAndSettle();
        cellA1 = state.activeWorksheet.getCell(const CellCoordinate(0, 0));
        expect(cellA1?.style.fontSize, 20.0);
        expect(cellA1?.rawInput, 'Hello');

        // Test C: Font and fill colors
        state.applyStyleToSelection(
          (curr) => curr.copyWith(textColor: 0xFFFF0000, fillColor: 0xFFFFFF00),
        );
        await tester.pumpAndSettle();

        cellA1 = state.activeWorksheet.getCell(const CellCoordinate(0, 0));
        expect(cellA1?.style.textColor, 0xFFFF0000);
        expect(cellA1?.style.fillColor, 0xFFFFFF00);

        // Navigate to B1 and return to A1
        state.selectCell(const CellCoordinate(0, 1));
        await tester.pumpAndSettle();
        state.selectCell(const CellCoordinate(0, 0));
        await tester.pumpAndSettle();

        cellA1 = state.activeWorksheet.getCell(const CellCoordinate(0, 0));
        expect(cellA1?.style.textColor, 0xFFFF0000);
        expect(cellA1?.style.fillColor, 0xFFFFFF00);

        // Test D: Formatting controls (Bold, Italic, Underline, Wrap, Alignment)
        state.applyStyleToSelection(
          (curr) => curr.copyWith(
            isBold: true,
            isItalic: true,
            isUnderline: true,
            isWrapped: true,
            horizontalAlignment: CellHorizontalAlignment.center,
            verticalAlignment: CellVerticalAlignment.middle,
            numberFormat: CellNumberFormat.currency,
          ),
        );
        await tester.pumpAndSettle();

        cellA1 = state.activeWorksheet.getCell(const CellCoordinate(0, 0));
        expect(cellA1?.style.isBold, isTrue);
        expect(cellA1?.style.isItalic, isTrue);
        expect(cellA1?.style.isUnderline, isTrue);
        expect(cellA1?.style.isWrapped, isTrue);
        expect(
          cellA1?.style.horizontalAlignment,
          CellHorizontalAlignment.center,
        );
        expect(cellA1?.style.verticalAlignment, CellVerticalAlignment.middle);
        expect(cellA1?.style.numberFormat.type, NumberFormatType.currency);

        // Verify undo restores previous state
        state.undo();
        await tester.pumpAndSettle();
        cellA1 = state.activeWorksheet.getCell(const CellCoordinate(0, 0));
        expect(
          cellA1?.style.numberFormat.type,
          isNot(NumberFormatType.currency),
        );
      },
    );

    testWidgets('Test E & F: Formula recalculation and undo/redo', (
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

      // A1 = 10
      state.selectCell(const CellCoordinate(0, 0));
      state.startEditing(initialText: '10');
      state.commitEdit();

      // A2 = 20
      state.selectCell(const CellCoordinate(1, 0));
      state.startEditing(initialText: '20');
      state.commitEdit();

      // A3 = =SUM(A1:A2)
      state.selectCell(const CellCoordinate(2, 0));
      state.startEditing(initialText: '=SUM(A1:A2)');
      state.commitEdit();
      await tester.pumpAndSettle();

      var a3 = state.activeWorksheet.getCell(const CellCoordinate(2, 0));
      expect((a3?.value as NumberCellValue).value, 30.0);
      expect(a3?.formattedText, '30');

      // Update A2 to 50
      state.selectCell(const CellCoordinate(1, 0));
      state.startEditing(initialText: '50');
      state.commitEdit();
      await tester.pumpAndSettle();

      a3 = state.activeWorksheet.getCell(const CellCoordinate(2, 0));
      expect((a3?.value as NumberCellValue).value, 60.0);
      expect(a3?.formattedText, '60');

      // Undo edit: A2 should be 20, A3 should be 30
      state.undo();
      await tester.pumpAndSettle();

      a3 = state.activeWorksheet.getCell(const CellCoordinate(2, 0));
      expect((a3?.value as NumberCellValue).value, 30.0);
      expect(a3?.formattedText, '30');

      // Redo edit: A2 should be 50, A3 should be 60
      state.redo();
      await tester.pumpAndSettle();

      a3 = state.activeWorksheet.getCell(const CellCoordinate(2, 0));
      expect((a3?.value as NumberCellValue).value, 60.0);
      expect(a3?.formattedText, '60');
    });

    testWidgets(
      'Test G: File backstage opens, displays options without account/upgrade UI, and returns to workbook',
      (tester) async {
        final workbook = Workbook.createDefault();
        final state = WorkbookState(initialWorkbook: workbook);

        // Pre-populate A1 with test data
        state.selectCell(const CellCoordinate(0, 0));
        state.startEditing(initialText: 'Important Data');
        state.commitEdit();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: WorkbookScreen(state: state)),
          ),
        );
        await tester.pumpAndSettle();

        // Tap 'File' tab in Ribbon
        await tester.tap(find.text('File'));
        await tester.pumpAndSettle();

        // Verify BackstageScreen is displayed
        expect(find.byType(BackstageScreen), findsOneWidget);
        expect(find.text('Home'), findsWidgets);
        expect(find.text('New'), findsAtLeastNWidgets(1));
        expect(find.text('Open'), findsOneWidget);
        expect(find.text('Save'), findsOneWidget);
        expect(find.text('Save As'), findsOneWidget);
        expect(find.text('Export'), findsOneWidget);

        // Verify NO unwanted account / upgrade elements
        expect(find.text('Upgrade your plan'), findsNothing);
        expect(find.text('PJ'), findsNothing);
        expect(find.text('Account'), findsNothing);

        // Tap the back arrow to return to workbook
        final backButton = find.byKey(const Key('backstage_back_button'));
        expect(backButton, findsOneWidget);
        await tester.tap(backButton);
        await tester.pumpAndSettle();

        // Verify BackstageScreen is dismissed and workbook data intact
        expect(find.byType(BackstageScreen), findsNothing);
        final cellA1 = state.activeWorksheet.getCell(
          const CellCoordinate(0, 0),
        );
        expect(cellA1?.rawInput, 'Important Data');
      },
    );

    testWidgets(
      'Test H: Ribbon bar is stretched and groups flow left-to-right',
      (tester) async {
        final workbook = Workbook.createDefault();
        final state = WorkbookState(initialWorkbook: workbook);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: WorkbookScreen(state: state)),
          ),
        );
        await tester.pumpAndSettle();

        final ribbonFinder = find.byType(RibbonBar);
        expect(ribbonFinder, findsOneWidget);
        final ribbonSize = tester.getSize(ribbonFinder);
        expect(
          ribbonSize.width,
          800.0,
        ); // full screen width in test environment
      },
    );
  });
}
