import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/core/keyboard/desktop_shortcuts.dart';
import 'package:grid_sheet/data/persistence/file_persistence_service.dart';
import 'package:grid_sheet/data/persistence/recent_files_service.dart';
import 'package:grid_sheet/data/persistence/recovery_service.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/file_management/controllers/file_workflow_controller.dart';
import 'package:grid_sheet/features/file_management/widgets/backstage_screen.dart';
import 'package:grid_sheet/features/grid/widgets/grid_viewport.dart';

void main() {
  group('Grid Scrolling and Virtualization Acceptance Tests (Bug 1)', () {
    testWidgets(
      'Grid supports 1,000 rows x 1,000 cols, virtual scrolling, and ALL1000 editing',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final wb = Workbook.createDefault(title: 'ScrollTest.gsheet');
        final state = WorkbookState(initialWorkbook: wb);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: DesktopShortcuts(
                state: state,
                child: GridViewport(state: state),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Verify virtual dimensions accommodate at least 1,000 rows and 1,000 columns
        final sheet = state.activeWorksheet;
        final totalWidth = sheet.getColumnOffset(1000);
        final totalHeight = sheet.getRowOffset(1000);
        expect(totalWidth, greaterThanOrEqualTo(80000));
        expect(totalHeight, greaterThanOrEqualTo(20000));

        // 2. Select cell near row 1,000 and column 1,000 (Index 999, 999 -> "ALL1000")
        final targetCoord = const CellCoordinate(999, 999);
        expect(targetCoord.a1, equals('ALL1000'));
        expect(CellCoordinate.columnToLetters(999), equals('ALL'));

        state.selectCell(targetCoord);
        state.editActiveCell('DeepGridValue_999_999');
        await tester.pumpAndSettle();

        // 3. Verify cell contains the value
        final targetCell = sheet.getCell(targetCoord);
        expect(targetCell?.rawInput, equals('DeepGridValue_999_999'));

        // 4. Scroll away to Row 0, Col 0 (Cell A1)
        state.selectCell(const CellCoordinate(0, 0));
        await tester.pumpAndSettle();
        expect(state.selection.primaryCell.a1, equals('A1'));

        // 5. Return to ALL1000 and verify value remains completely intact
        state.selectCell(targetCoord);
        await tester.pumpAndSettle();
        final targetCellAfterReturn = sheet.getCell(targetCoord);
        expect(
          targetCellAfterReturn?.rawInput,
          equals('DeepGridValue_999_999'),
        );

        // 6. Test PageDown, PageUp, Home keyboard navigation
        state.selectCell(const CellCoordinate(0, 5));
        await tester.pumpAndSettle();

        // Home moves to col 0 of current row
        await tester.sendKeyEvent(LogicalKeyboardKey.home);
        await tester.pumpAndSettle();
        expect(state.selection.primaryCell.col, equals(0));

        // PageDown advances 25 rows down
        await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
        await tester.pumpAndSettle();
        expect(state.selection.primaryCell.row, equals(25));

        // PageUp advances 25 rows up
        await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
        await tester.pumpAndSettle();
        expect(state.selection.primaryCell.row, equals(0));

        // 7. Test Mouse Wheel PointerScrollEvent dispatching
        final gridCenter = tester.getCenter(find.byType(GridViewport));
        final pointer = TestPointer(1, PointerDeviceKind.mouse);
        pointer.hover(gridCenter);
        await tester.pump();

        // Send vertical wheel scroll signal down
        await tester.sendEventToBinding(pointer.scroll(const Offset(0, 200)));
        await tester.pumpAndSettle();

        // Send horizontal wheel scroll signal (Shift + wheel)
        await tester.sendEventToBinding(pointer.scroll(const Offset(150, 0)));
        await tester.pumpAndSettle();

        // Verify scrollbar widgets are rendered and visible
        expect(find.byType(Scrollbar), findsNWidgets(2));
      },
    );
  });

  group('File Opening and Workbook Selection Tests (Bug 2)', () {
    late Directory tempDir;
    late String pathA;
    late String pathB;
    late String pathC;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('distinct_wb_test_');
      pathA = p.join(tempDir.path, 'Workbook_A.gsheet');
      pathB = p.join(tempDir.path, 'Workbook_B.gsheet');
      pathC = p.join(tempDir.path, 'Workbook_C.gsheet');

      final persistence = FilePersistenceService();
      final wbA = Workbook(id: 'wb_a', title: 'Workbook_A.gsheet');
      wbA.activeSheet.setCell(
        const Cell(
          coordinate: CellCoordinate(0, 0),
          rawInput: 'Workbook A',
          computedValue: TextCellValue('Workbook A'),
        ),
      );
      await persistence.saveWorkbook(wbA, pathA);

      final wbB = Workbook(id: 'wb_b', title: 'Workbook_B.gsheet');
      wbB.activeSheet.setCell(
        const Cell(
          coordinate: CellCoordinate(0, 0),
          rawInput: 'Workbook B',
          computedValue: TextCellValue('Workbook B'),
        ),
      );
      await persistence.saveWorkbook(wbB, pathB);

      final wbC = Workbook(id: 'wb_c', title: 'Workbook_C.gsheet');
      wbC.activeSheet.setCell(
        const Cell(
          coordinate: CellCoordinate(0, 0),
          rawInput: 'Workbook C',
          computedValue: TextCellValue('Workbook C'),
        ),
      );
      await persistence.saveWorkbook(wbC, pathC);
    });

    tearDown(() async {
      RecentFilesService.clearForTesting();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('Opening 3 distinct files (Workbook A, B, C) restores the correct workbook', () async {
      final recentService = RecentFilesService(
        customStoragePath: p.join(tempDir.path, 'recent_test2.json'),
      );
      final persistence = FilePersistenceService();

      // Start with Workbook A
      final wbA = await persistence.loadWorkbook(pathA);
      final state = WorkbookState(initialWorkbook: wbA, filePath: pathA);
      await recentService.addRecentFile(pathA);
      final recoveryService = RecoveryService(customRecoveryDir: tempDir.path);
      final controller = FileWorkflowController(
        state: state,
        recentFilesService: recentService,
        persistenceService: persistence,
        recoveryService: recoveryService,
        enableAutoSave: false,
      );

      // 1. Initial workbook is Workbook A -> verify cell A1 contains 'Workbook A'
      expect(state.title, contains('Workbook_A'));
      expect(
        state.activeWorksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        equals('Workbook A'),
      );

      // 2. Open Workbook B via controller.openFromPath
      final okB = await controller.openFromPath(pathB);
      expect(okB, isTrue);

      // 3. Verify A1 contains 'Workbook B', NOT 'Workbook A'
      expect(state.title, contains('Workbook_B'));
      expect(
        state.activeWorksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        equals('Workbook B'),
      );

      // 4. Open Workbook C via controller.openFromPath
      final okC = await controller.openFromPath(pathC);
      expect(okC, isTrue);

      // 5. Verify A1 contains 'Workbook C'
      expect(state.title, contains('Workbook_C'));
      expect(
        state.activeWorksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        equals('Workbook C'),
      );

      // 6. Reopen Workbook A from recent files
      final recentList = await recentService.getRecentFiles();
      expect(recentList, contains(pathA));

      final okA = await controller.openFromPath(pathA);
      expect(okA, isTrue);

      // Verify Workbook A is correctly restored
      expect(state.title, contains('Workbook_A'));
      expect(
        state.activeWorksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        equals('Workbook A'),
      );

      // 7. Modify Workbook B, save it, and reopen it
      await controller.openFromPath(pathB);
      state.editCellAt(const CellCoordinate(0, 0), 'Workbook B Modified');
      expect(state.isDirty, isTrue);

      final saveOk = await controller.save();
      expect(saveOk, isTrue);
      expect(state.isDirty, isFalse);

      // Open Workbook C first
      await controller.openFromPath(pathC);
      expect(
        state.activeWorksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        equals('Workbook C'),
      );

      // Reopen Workbook B and verify modified content was restored from disk
      await controller.openFromPath(pathB);
      expect(
        state.activeWorksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        equals('Workbook B Modified'),
      );

      // 8. Test failed loading does not replace the current workbook
      final failedOk = await controller.openFromPath(
        p.join(tempDir.path, 'non_existent.gsheet'),
      );
      expect(failedOk, isFalse);
      // Current workbook remains Workbook B!
      expect(
        state.activeWorksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        equals('Workbook B Modified'),
      );
    });

    testWidgets(
      'Home screen Backstage clicking sample cards opens their specific workbooks',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final state = WorkbookState(
          initialWorkbook: Workbook.createDefault(title: 'Original.gsheet'),
        );
        final recentService = _InMemoryRecentFilesService();
        final recoveryService = RecoveryService(
          customRecoveryDir: tempDir.path,
        );
        final controller = FileWorkflowController(
          state: state,
          recentFilesService: recentService,
          recoveryService: recoveryService,
          enableAutoSave: false,
        );
        addTearDown(controller.dispose);
        final openCompleted = Completer<void>();

        bool backstageOpen = true;

        await tester.pumpWidget(
          MaterialApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                if (backstageOpen) {
                  return Scaffold(
                    body: BackstageScreen(
                      state: state,
                      onBack: () => setState(() => backstageOpen = false),
                      onNew: () => setState(() => backstageOpen = false),
                      onOpen: () {},
                      onSave: () {},
                      onSaveAs: () {},
                      onExportXlsx: () {},
                      onExportCsv: () {},
                      onExportTsv: () {},
                      onClose: () {},
                      onOpenPath: (path) async {
                        try {
                          await controller.openFromPath(path);
                          setState(() => backstageOpen = false);
                        } finally {
                          if (!openCompleted.isCompleted) {
                            openCompleted.complete();
                          }
                        }
                      },
                    ),
                  );
                }
                return Scaffold(body: Text('Current Title: ${state.title}'));
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Click the "Expenses 2026.gsheet" sample file row in Backstage
        final expensesRow = find.text('Expenses 2026.gsheet');
        expect(expensesRow, findsOneWidget);

        await tester.ensureVisible(expensesRow);
        await tester.tap(expensesRow);
        await openCompleted.future;
        await tester.pumpAndSettle();

        // Verify that the workbook was replaced with Expenses 2026, NOT the original workbook
        expect(backstageOpen, isFalse);
        expect(state.title, contains('Expenses 2026'));
        expect(
          state.activeWorksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
          equals('Expenses 2026'),
        );
        expect(state.activeWorksheet.name, equals('Expenses'));
      },
    );
  });
}

class _InMemoryRecentFilesService extends RecentFilesService {
  @override
  Future<List<String>> getRecentFiles() async => const [];

  @override
  Future<void> addRecentFile(
    String filePath, {
    String? content,
    Uint8List? bytes,
  }) async {}
}
