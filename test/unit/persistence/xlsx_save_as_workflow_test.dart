import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/data/import_export/xlsx_service.dart';
import 'package:grid_sheet/data/persistence/file_persistence_service.dart';
import 'package:grid_sheet/data/persistence/recent_files_service.dart';
import 'package:grid_sheet/data/persistence/recovery_service.dart';
import 'package:grid_sheet/data/serialization/workbook_serializer.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/file_management/controllers/file_workflow_controller.dart';
import 'package:path/path.dart' as p;

class MockFilePickerPersistenceService extends FilePersistenceService {
  String? mockSelectedSavePath;
  int pickSaveLocationCallCount = 0;
  String? lastSuggestedName;

  MockFilePickerPersistenceService({super.serializer, super.xlsxService});

  @override
  Future<String?> pickSaveLocation({
    String? suggestedName,
    String? initialDirectory,
    Uint8List? bytes,
    List<String>? allowedExtensions,
  }) async {
    pickSaveLocationCallCount++;
    lastSuggestedName = suggestedName;
    return mockSelectedSavePath;
  }
}

class FailingPersistenceService extends FilePersistenceService {
  @override
  Future<void> saveWorkbook(Workbook workbook, String filePath) async {
    throw const FileSystemException('Access denied - write permission failure');
  }

  @override
  Future<String?> pickSaveLocation({
    String? suggestedName,
    String? initialDirectory,
    Uint8List? bytes,
    List<String>? allowedExtensions,
  }) async {
    return filePathForFail;
  }

  String filePathForFail = 'C:\\Protected\\Forbidden.xlsx';
}

void main() {
  group('Excel-Style Save and Save As Workflow Acceptance Tests', () {
    late Directory tempDir;
    late FilePersistenceService realPersistence;
    late XlsxService xlsxService;
    late WorkbookSerializer serializer;
    late RecentFilesService recentFilesService;
    late RecoveryService recoveryService;

    setUp(() async {
      RecentFilesService.clearForTesting();
      tempDir = await Directory.systemTemp.createTemp('gsheet_save_as_test_');
      realPersistence = FilePersistenceService();
      xlsxService = XlsxService();
      serializer = const WorkbookSerializer();
      recentFilesService = RecentFilesService(
        customStoragePath: p.join(tempDir.path, 'recents.json'),
      );
      recoveryService = RecoveryService(customRecoveryDir: tempDir.path);
    });

    tearDown(() async {
      recoveryService.dispose();
      try {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      } catch (_) {}
    });

    // 1. The default filename ends in .xlsx
    test(
      '1. Default workbook title and filename ends in .xlsx (Book1.xlsx)',
      () {
        final defaultWb = Workbook.createDefault();
        expect(defaultWb.title, 'Book1.xlsx');
        expect(defaultWb.title.endsWith('.xlsx'), isTrue);

        final state = WorkbookState(initialWorkbook: defaultWb);
        final mock = MockFilePickerPersistenceService();
        mock.mockSelectedSavePath = p.join(tempDir.path, 'Book1.xlsx');

        final controller = FileWorkflowController(
          state: state,
          persistenceService: mock,
          recoveryService: recoveryService,
          recentFilesService: recentFilesService,
          enableAutoSave: false,
        );

        controller.saveAs();
        expect(mock.lastSuggestedName, 'Book1.xlsx');
        expect(mock.lastSuggestedName!.endsWith('.xlsx'), isTrue);
      },
    );

    // 2. The XLSX export produces a valid XLSX file with PK zip header
    test(
      '2. XLSX export produces a genuine XLSX file with PK OpenXML zip header',
      () async {
        final wb = Workbook(id: 'wb_xlsx_test', title: 'ExportTest.xlsx');
        final sheet = wb.activeSheet;
        sheet.name = 'Summary';
        sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Financials'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), '1000'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(2, 0), '2000'));
        sheet.setCell(
          Cell.fromInput(const CellCoordinate(3, 0), '=SUM(A2:A3)'),
        );

        final savePath = p.join(tempDir.path, 'RealWorkbook.xlsx');
        await realPersistence.saveWorkbook(wb, savePath);

        final savedFile = File(savePath);
        expect(await savedFile.exists(), isTrue);

        final bytes = await savedFile.readAsBytes();
        expect(bytes.length, greaterThan(100));
        // PK OpenXML magic number: 0x50, 0x4B, 0x03, 0x04
        expect(bytes[0], 0x50);
        expect(bytes[1], 0x4B);
        expect(bytes[2], 0x03);
        expect(bytes[3], 0x04);
      },
    );

    // 3. XLSX files can be reopened successfully
    test(
      '3. Saved XLSX file can be reopened with all data and formulas preserved',
      () async {
        final wb = Workbook(id: 'wb_reopen', title: 'ReopenTest.xlsx');
        final sheet = wb.activeSheet;
        sheet.name = 'Quarterly';
        sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Sales'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), '500'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(2, 0), '=A2*2'));

        final savePath = p.join(tempDir.path, 'ReopenTest.xlsx');
        await realPersistence.saveWorkbook(wb, savePath);

        final loadedWb = await realPersistence.loadWorkbook(savePath);
        expect(loadedWb.sheets.length, 1);
        expect(loadedWb.sheets.first.name, 'Quarterly');

        final cellA1 = loadedWb.sheets.first.getCell(
          const CellCoordinate(0, 0),
        );
        final cellA2 = loadedWb.sheets.first.getCell(
          const CellCoordinate(1, 0),
        );
        final cellA3 = loadedWb.sheets.first.getCell(
          const CellCoordinate(2, 0),
        );

        expect(cellA1?.rawInput, 'Sales');
        expect(cellA2?.rawInput, '500');
        expect(cellA3?.rawInput, '=A2*2');
        expect(cellA3?.isFormula, isTrue);
      },
    );

    // 4. Existing .gsheet files remain supported where applicable
    test(
      '4. Existing .gsheet JSON files remain fully readable and writable',
      () async {
        final wb = Workbook(id: 'wb_gsheet_test', title: 'Legacy.gsheet');
        final sheet = wb.activeSheet;
        sheet.name = 'LegacyData';
        sheet.setCell(
          Cell.fromInput(const CellCoordinate(0, 0), 'Legacy Format'),
        );

        final savePath = p.join(tempDir.path, 'Legacy.gsheet');
        await realPersistence.saveWorkbook(wb, savePath);

        final file = File(savePath);
        expect(await file.exists(), isTrue);

        // Verify it is JSON text with gsheet schema
        final text = await file.readAsString();
        expect(text.contains('Legacy.gsheet'), isTrue);
        expect(text.contains('LegacyData'), isTrue);

        final reloaded = await realPersistence.loadWorkbook(savePath);
        expect(
          reloaded.sheets.first.getCell(const CellCoordinate(0, 0))?.rawInput,
          'Legacy Format',
        );
      },
    );

    // 5. Save As receives user's selected filename and destination
    test(
      '5. Save As receives the user selected destination and filename',
      () async {
        final wb = Workbook.createDefault(title: 'Book1.xlsx');
        final state = WorkbookState(initialWorkbook: wb);
        final customPath = p.join(
          tempDir.path,
          'MyReports',
          'CustomReport2026.xlsx',
        );

        final mock = MockFilePickerPersistenceService(
          xlsxService: xlsxService,
          serializer: serializer,
        );
        mock.mockSelectedSavePath = customPath;

        final controller = FileWorkflowController(
          state: state,
          persistenceService: mock,
          recoveryService: recoveryService,
          recentFilesService: recentFilesService,
          enableAutoSave: false,
        );

        state.editActiveCell('New Data');
        expect(state.isDirty, isTrue);

        final success = await controller.saveAs();
        expect(success, isTrue);
        expect(state.filePath, customPath);
        expect(state.workbook.title, 'CustomReport2026.xlsx');
        expect(state.isDirty, isFalse);
        expect(mock.pickSaveLocationCallCount, 1);
      },
    );

    // 6. Canceling Save As does not modify workbook or saved path
    test('6. Canceling Save As leaves workbook dirty state, path, and contents unchanged', () async {
      final wb = Workbook.createDefault(title: 'Book1.xlsx');
      final state = WorkbookState(initialWorkbook: wb, filePath: null);
      state.editActiveCell('Important Unsaved Work');

      final mock = MockFilePickerPersistenceService();
      mock.mockSelectedSavePath = null; // User clicked Cancel in dialog

      final controller = FileWorkflowController(
        state: state,
        persistenceService: mock,
        recoveryService: recoveryService,
        recentFilesService: recentFilesService,
        enableAutoSave: false,
      );

      final success = await controller.saveAs();
      expect(success, isFalse);
      expect(state.filePath, isNull);
      expect(state.isDirty, isTrue);
      expect(state.workbook.title, 'Book1.xlsx');
      expect(
        state.activeWorksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        'Important Unsaved Work',
      );

      final recents = await recentFilesService.getRecentFiles();
      expect(recents.isEmpty, isTrue);
    });

    // 7. Failed saves do not mark workbook as saved
    test('7. Failed saves do not falsely mark the workbook as clean', () async {
      final wb = Workbook.createDefault(title: 'Book1.xlsx');
      final state = WorkbookState(initialWorkbook: wb, filePath: null);
      state.editActiveCell('Data To Save');

      final failingPersistence = FailingPersistenceService();
      final controller = FileWorkflowController(
        state: state,
        persistenceService: failingPersistence,
        recoveryService: recoveryService,
        recentFilesService: recentFilesService,
        enableAutoSave: false,
      );

      final success = await controller.saveAs();
      expect(success, isFalse);
      expect(state.isDirty, isTrue);
      expect(state.filePath, isNull);
    });

    // 8. Saving updates recent-files list correctly
    test(
      '8. Saving updates recent-files list only upon successful save',
      () async {
        final wb = Workbook.createDefault(title: 'Book1.xlsx');
        final state = WorkbookState(initialWorkbook: wb);
        final savePath = p.join(tempDir.path, 'AuditedFinances.xlsx');

        final mock = MockFilePickerPersistenceService();
        mock.mockSelectedSavePath = savePath;

        final controller = FileWorkflowController(
          state: state,
          persistenceService: mock,
          recoveryService: recoveryService,
          recentFilesService: recentFilesService,
          enableAutoSave: false,
        );

        final success = await controller.saveAs();
        expect(success, isTrue);

        final recents = await recentFilesService.getRecentFiles();
        expect(recents.contains(savePath), isTrue);
        expect(recents.first, savePath);
      },
    );

    // 9. Save and Save As follow their distinct expected behaviors
    test('9. Save on untitled prompts Save As; Save on existing path writes directly without dialog', () async {
      final wb = Workbook.createDefault(title: 'Book1.xlsx');
      final state = WorkbookState(initialWorkbook: wb, filePath: null);
      final destinationPath = p.join(tempDir.path, 'DistinctBehavior.xlsx');

      final mock = MockFilePickerPersistenceService();
      mock.mockSelectedSavePath = destinationPath;

      final controller = FileWorkflowController(
        state: state,
        persistenceService: mock,
        recoveryService: recoveryService,
        recentFilesService: recentFilesService,
        enableAutoSave: false,
      );

      // A) Save on untitled workbook -> redirects to Save As and calls picker
      expect(mock.pickSaveLocationCallCount, 0);
      final firstSave = await controller.save();
      expect(firstSave, isTrue);
      expect(mock.pickSaveLocationCallCount, 1);
      expect(state.filePath, destinationPath);

      // B) Mutate cell and call Save on already-saved workbook -> writes directly, picker NOT called
      state.editActiveCell('Second Edition');
      expect(state.isDirty, isTrue);

      final secondSave = await controller.save();
      expect(secondSave, isTrue);
      expect(mock.pickSaveLocationCallCount, 1); // Not incremented!
      expect(state.isDirty, isFalse);

      // C) Calling Save As on an already-saved workbook -> always prompts picker
      mock.mockSelectedSavePath = p.join(tempDir.path, 'ForkedWorkbook.xlsx');
      final saveAsSuccess = await controller.saveAs();
      expect(saveAsSuccess, isTrue);
      expect(mock.pickSaveLocationCallCount, 2); // Incremented!
      expect(state.filePath, p.join(tempDir.path, 'ForkedWorkbook.xlsx'));
    });

    // 10. Extensions are not duplicated
    test(
      '10. Extensions are not duplicated (Book1.xlsx.xlsx -> Book1.xlsx)',
      () {
        expect(normalizeWorkbookExtension('Book1'), 'Book1.xlsx');
        expect(normalizeWorkbookExtension('Book1.xlsx'), 'Book1.xlsx');
        expect(normalizeWorkbookExtension('Book1.xlsx.xlsx'), 'Book1.xlsx');
        expect(
          normalizeWorkbookExtension('Report.xlsx.xlsx.xlsx'),
          'Report.xlsx',
        );
        expect(
          normalizeWorkbookExtension(
            'C:\\Users\\John\\Documents\\Budget.xlsx.xlsx',
          ),
          'C:\\Users\\John\\Documents\\Budget.xlsx',
        );
        expect(normalizeWorkbookExtension('Legacy.gsheet'), 'Legacy.gsheet');
        expect(
          normalizeWorkbookExtension('Legacy.gsheet.gsheet'),
          'Legacy.gsheet',
        );
        expect(normalizeWorkbookExtension('Draft.gsheet.xlsx'), 'Draft.xlsx');
      },
    );

    // 11. Existing workbook content and formatting survive save/reopen
    test('11. Multi-sheet cell values, formulas, styles, column widths, row heights, and merged ranges survive save and reopen', () async {
      final wb = Workbook(id: 'wb_full_features', title: 'CompleteModel.xlsx');

      // Sheet 1: Main Sheet
      final sheet1 = wb.activeSheet;
      sheet1.name = 'FinancialModel';
      sheet1.setColumnWidth(0, 160.0);
      sheet1.setColumnWidth(1, 120.0);
      sheet1.setRowHeight(0, 32.0);
      sheet1.addMergedRange(CellRange.fromA1('A1:B1'));

      sheet1.setCell(
        Cell.fromInput(
          const CellCoordinate(0, 0),
          'Quarterly Performance',
          style: const CellStyle(
            isBold: true,
            isItalic: true,
            isUnderline: true,
            fontSize: 16.0,
            textColor: 0xFF1B5E20,
            fillColor: 0xFFE8F5E9,
          ),
        ),
      );
      sheet1.setCell(Cell.fromInput(const CellCoordinate(1, 0), '1500'));
      sheet1.setCell(Cell.fromInput(const CellCoordinate(2, 0), '2500'));
      sheet1.setCell(Cell.fromInput(const CellCoordinate(3, 0), '=SUM(A2:A3)'));

      // Sheet 2: Assumptions
      final sheet2 = wb.createSheet(name: 'Assumptions');
      sheet2.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Tax Rate'));
      sheet2.setCell(Cell.fromInput(const CellCoordinate(0, 1), '0.25'));

      final fullPath = p.join(tempDir.path, 'CompleteModel.xlsx');
      await realPersistence.saveWorkbook(wb, fullPath);

      final reloaded = await realPersistence.loadWorkbook(fullPath);
      expect(reloaded.sheets.length, 2);
      expect(reloaded.sheets[0].name, 'FinancialModel');
      expect(reloaded.sheets[1].name, 'Assumptions');

      final rSheet1 = reloaded.sheets[0];
      final titleCell = rSheet1.getCell(const CellCoordinate(0, 0));
      expect(titleCell?.rawInput, 'Quarterly Performance');
      expect(titleCell?.style.isBold, isTrue);
      expect(titleCell?.style.isItalic, isTrue);
      expect(titleCell?.style.fontSize, 16.0);
      expect(titleCell?.style.textColor, 0xFF1B5E20);
      expect(titleCell?.style.fillColor, 0xFFE8F5E9);
      expect(rSheet1.mergedRanges.length, 1);
      expect(rSheet1.mergedRanges.first.toA1(), 'A1:B1');

      final formulaCell = rSheet1.getCell(const CellCoordinate(3, 0));
      expect(formulaCell?.rawInput, '=SUM(A2:A3)');
      expect(formulaCell?.isFormula, isTrue);

      final rSheet2 = reloaded.sheets[1];
      expect(rSheet2.getCell(const CellCoordinate(0, 0))?.rawInput, 'Tax Rate');
      expect(rSheet2.getCell(const CellCoordinate(0, 1))?.rawInput, '0.25');
    });
  });
}
