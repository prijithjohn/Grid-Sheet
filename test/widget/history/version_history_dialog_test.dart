import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/history/dialogs/version_history_dialog.dart';
import 'package:grid_sheet/features/history/services/version_history_service.dart';

void main() {
  group('Feature 13: VersionHistoryDialog Widget Tests', () {
    late Workbook workbook;
    late Worksheet sheet;
    late WorkbookState state;
    late VersionHistoryService service;

    setUp(() {
      sheet = Worksheet(id: 's1', name: 'Sheet1');
      workbook = Workbook(
        id: 'wb1',
        title: 'Report.xlsx',
        initialSheets: [sheet],
      );
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(0, 0),
          rawInput: 'Quarterly',
          computedValue: TextCellValue('Quarterly'),
        ),
      );
      state = WorkbookState(initialWorkbook: workbook);
      service = VersionHistoryService();
    });

    testWidgets('renders dialog with empty state and captures snapshot', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VersionHistoryDialog(state: state, service: service),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Version History & Auto-Recovery'), findsOneWidget);
      expect(find.text('No Versions Saved Yet'), findsOneWidget);

      // Click "Save Current Version"
      await tester.tap(find.text('Save Current Version'));
      await tester.pumpAndSettle();

      // Enter label in sub-dialog
      expect(
        find.text('Save Current Version'),
        findsNWidgets(2),
      ); // main button + dialog title
      await tester.enterText(find.byType(TextField), 'Q1 Baseline');
      await tester.tap(find.text('Save Snapshot'));
      await tester.pumpAndSettle();

      // The new snapshot appears in the list and is selected
      expect(find.text('Q1 Baseline'), findsWidgets);
      expect(find.text('Restore This Version'), findsOneWidget);
      expect(find.text('Differences vs Current Workbook'), findsOneWidget);
    });

    testWidgets('restores snapshot into WorkbookState', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      // Pre-capture snapshot with initial data
      service.captureSnapshot(workbook, label: 'Saved Checkpoint');

      // Now mutate active workbook state
      state.activeWorksheet.setCell(
        const Cell(
          coordinate: CellCoordinate(0, 0),
          rawInput: 'Changed Value',
          computedValue: TextCellValue('Changed Value'),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VersionHistoryDialog(state: state, service: service),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Saved Checkpoint'), findsWidgets);

      // Tap "Restore This Version"
      final restoreBtn = find.text('Restore This Version');
      await tester.ensureVisible(restoreBtn);
      await tester.tap(restoreBtn);
      await tester.pumpAndSettle();

      // Confirmation dialog
      expect(find.text('Restore Version?'), findsOneWidget);
      await tester.tap(find.text('Confirm Restore'));
      await tester.pumpAndSettle();

      // State is restored back to 'Quarterly'
      expect(
        state.activeWorksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        equals('Quarterly'),
      );
    });
  });
}
