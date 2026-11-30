import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/review/dialogs/accessibility_dialog.dart';
import 'package:grid_sheet/features/review/dialogs/protect_sheet_dialog.dart';
import 'package:grid_sheet/features/review/dialogs/protect_workbook_dialog.dart';
import 'package:grid_sheet/features/review/dialogs/spelling_dialog.dart';

void main() {
  group('Review Tab Dialogs', () {
    late WorkbookState state;

    setUp(() {
      state = WorkbookState();
    });

    testWidgets('ProtectSheetDialog protects and unprotects active sheet', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => ProtectSheetDialog.show(context, state),
                child: const Text('Open Protect Sheet'),
              ),
            ),
          ),
        ),
      );

      // Open dialog
      await tester.tap(find.text('Open Protect Sheet'));
      await tester.pumpAndSettle();

      expect(
        find.text('Allow all users of this worksheet to:'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(ElevatedButton, 'Protect Sheet'),
        findsOneWidget,
      );

      // Click Protect Sheet button
      await tester.tap(find.widgetWithText(ElevatedButton, 'Protect Sheet'));
      await tester.pumpAndSettle();

      expect(state.isCurrentSheetProtected, isTrue);

      // Open dialog again to unprotect
      await tester.tap(find.text('Open Protect Sheet'));
      await tester.pumpAndSettle();

      expect(
        find.widgetWithText(ElevatedButton, 'Unprotect Sheet'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(ElevatedButton, 'Unprotect Sheet'));
      await tester.pumpAndSettle();

      expect(state.isCurrentSheetProtected, isFalse);
    });

    testWidgets('ProtectWorkbookDialog protects and unprotects structure', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => ProtectWorkbookDialog.show(context, state),
                child: const Text('Open Protect Workbook'),
              ),
            ),
          ),
        ),
      );

      // Open dialog
      await tester.tap(find.text('Open Protect Workbook'));
      await tester.pumpAndSettle();

      expect(
        find.widgetWithText(ElevatedButton, 'Protect Workbook'),
        findsOneWidget,
      );

      // Click Protect Workbook button
      await tester.tap(find.widgetWithText(ElevatedButton, 'Protect Workbook'));
      await tester.pumpAndSettle();

      expect(state.isWorkbookProtected, isTrue);

      // Open dialog again to unprotect
      await tester.tap(find.text('Open Protect Workbook'));
      await tester.pumpAndSettle();

      expect(
        find.widgetWithText(ElevatedButton, 'Unprotect Workbook'),
        findsOneWidget,
      );
      await tester.tap(
        find.widgetWithText(ElevatedButton, 'Unprotect Workbook'),
      );
      await tester.pumpAndSettle();

      expect(state.isWorkbookProtected, isFalse);
    });

    testWidgets(
      'SpellingDialog scans, flags misspelled words, and replaces text',
      (tester) async {
        // Put a misspelled word in cell A1
        state.editCellAt(const CellCoordinate(0, 0), 'Total Revnue');

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => SpellingDialog.show(context, state),
                  child: const Text('Open Spelling'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Spelling'));
        await tester.pumpAndSettle();

        expect(find.text('Not in Dictionary:'), findsOneWidget);
        expect(find.text('Revnue'), findsOneWidget);

        // Verify suggestions include Revenue in ListTile
        expect(find.widgetWithText(ListTile, 'Revenue'), findsOneWidget);

        // Select 'Revenue' suggestion
        await tester.tap(find.widgetWithText(ListTile, 'Revenue'));
        await tester.pumpAndSettle();

        // Tap Change button
        await tester.tap(find.widgetWithText(ElevatedButton, 'Change'));
        await tester.pumpAndSettle();

        // Check that cell A1 was corrected
        final cell = state.activeWorksheet.getCell(const CellCoordinate(0, 0));
        expect(cell?.formattedText, equals('Total Revenue'));

        // Check completion view
        expect(
          find.text("Spell check complete. You're good to go!"),
          findsOneWidget,
        );

        await tester.tap(find.widgetWithText(ElevatedButton, 'OK'));
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'AccessibilityDialog audits sheet and reports recommendations',
      (tester) async {
        // Create a contrast issue: light text on default white fill
        state.editCellAt(const CellCoordinate(0, 0), 'Unreadable');
        state.applyStyleToSelection(
          (s) => s.copyWith(textColor: 0xFFE0E0E0), // very light gray on white
        );

        // Merge cells A2:C2 to produce a merged cell warning
        state.selectRange(
          CellRange(const CellCoordinate(1, 0), const CellCoordinate(1, 2)),
        );
        state.mergeAndCenterSelection();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => AccessibilityDialog.show(context, state),
                  child: const Text('Open Accessibility'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Accessibility'));
        await tester.pumpAndSettle();

        expect(find.text('Accessibility Checker'), findsOneWidget);
        // Merged cell warning should be found
        expect(find.textContaining('Merged cells at'), findsOneWidget);
        // Default sheet name tip should be found
        expect(find.textContaining('Default sheet tab name'), findsOneWidget);

        await tester.tap(find.widgetWithText(ElevatedButton, 'Close'));
        await tester.pumpAndSettle();
      },
    );
  });
}
