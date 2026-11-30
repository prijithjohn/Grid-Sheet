import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/data/import_export/csv_engine.dart';
import 'package:grid_sheet/data/import_export/csv_service.dart';
import 'package:grid_sheet/data/import_export/xlsx_service.dart';
import 'package:grid_sheet/data/persistence/file_persistence_service.dart';
import 'package:grid_sheet/data/persistence/recovery_service.dart';
import 'package:grid_sheet/data/serialization/workbook_serializer.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/file_management/file_management.dart';
import 'package:path/path.dart' as p;

void main() {
  group('Save As Filename and Extension Synchronization Unit Tests', () {
    test('extractBaseFileName correctly removes known extensions and path prefixes', () {
      expect(extractBaseFileName('Book1.xlsx'), equals('Book1'));
      expect(extractBaseFileName('Budget.gsheet'), equals('Budget'));
      expect(extractBaseFileName('Data.csv'), equals('Data'));
      expect(extractBaseFileName('Export.tsv'), equals('Export'));
      expect(extractBaseFileName('Notes.txt'), equals('Notes'));
      expect(
        extractBaseFileName('Quarterly Report 2024'),
        equals('Quarterly Report 2024'),
      );
      expect(
        extractBaseFileName('C:\\Spreadsheets\\Sales.xlsx'),
        equals('Sales'),
      );
      expect(extractBaseFileName('/var/data/Report.csv'), equals('Report'));
    });

    test('extractBaseFileName strips stacked / duplicate extensions', () {
      expect(extractBaseFileName('Report.xlsx.xlsx'), equals('Report'));
      expect(extractBaseFileName('Budget.gsheet.xlsx'), equals('Budget'));
      expect(extractBaseFileName('Data.csv.tsv.xlsx'), equals('Data'));
      expect(extractBaseFileName('TrailingDot.'), equals('TrailingDot'));
    });

    test('extractBaseFileName preserves non-extension dots', () {
      expect(extractBaseFileName('Release.v1.0'), equals('Release.v1.0'));
      expect(
        extractBaseFileName('Model.2024.final'),
        equals('Model.2024.final'),
      );
    });

    test('syncFileNameExtension attaches target extension cleanly without duplicates', () {
      expect(
        syncFileNameExtension('Book1.xlsx', SaveAsFormat.gsheet),
        equals('Book1.gsheet'),
      );
      expect(
        syncFileNameExtension('Budget.gsheet', SaveAsFormat.xlsx),
        equals('Budget.xlsx'),
      );
      expect(
        syncFileNameExtension('Annual Report 2024.xlsx', SaveAsFormat.csv),
        equals('Annual Report 2024.csv'),
      );
      expect(
        syncFileNameExtension('Sales.csv', SaveAsFormat.tsv),
        equals('Sales.tsv'),
      );
      expect(
        syncFileNameExtension('Draft.xlsx.xlsx', SaveAsFormat.xlsx),
        equals('Draft.xlsx'),
      );
      expect(
        syncFileNameExtension('Quarterly Summary', SaveAsFormat.xlsx),
        equals('Quarterly Summary.xlsx'),
      );
    });

    test('validateFileName validates empty, invalid characters, and reserved names', () {
      // Empty / whitespace
      expect(validateFileName(''), equals('File name cannot be empty.'));
      expect(validateFileName('   '), equals('File name cannot be empty.'));

      // Forbidden characters: \ / : * ? " < > |
      expect(
        validateFileName('report/2024.xlsx'),
        contains('cannot contain any of the following characters'),
      );
      expect(
        validateFileName('report\\2024.xlsx'),
        contains('cannot contain any of the following characters'),
      );
      expect(
        validateFileName('report:final.xlsx'),
        contains('cannot contain any of the following characters'),
      );
      expect(
        validateFileName('test*.xlsx'),
        contains('cannot contain any of the following characters'),
      );
      expect(
        validateFileName('what?.xlsx'),
        contains('cannot contain any of the following characters'),
      );
      expect(
        validateFileName('"quoted".xlsx'),
        contains('cannot contain any of the following characters'),
      );
      expect(
        validateFileName('<tag>.xlsx'),
        contains('cannot contain any of the following characters'),
      );
      expect(
        validateFileName('pipe|name.xlsx'),
        contains('cannot contain any of the following characters'),
      );

      // Windows reserved names
      expect(
        validateFileName('CON.xlsx'),
        contains('is a reserved system file name'),
      );
      expect(
        validateFileName('prn.csv'),
        contains('is a reserved system file name'),
      );
      expect(
        validateFileName('aux.gsheet'),
        contains('is a reserved system file name'),
      );
      expect(
        validateFileName('NUL.tsv'),
        contains('is a reserved system file name'),
      );
      expect(
        validateFileName('COM1.xlsx'),
        contains('is a reserved system file name'),
      );
      expect(
        validateFileName('lpt2.csv'),
        contains('is a reserved system file name'),
      );

      // Valid names
      expect(validateFileName('Book1.xlsx'), isNull);
      expect(validateFileName('Q1 Financial Report (Audited).xlsx'), isNull);
      expect(validateFileName('Données Financières 2024.csv'), isNull);
      expect(validateFileName('Tax-Return_Final_v2.gsheet'), isNull);
    });
  });

  group('Save As Format Serialization Pipeline Tests', () {
    late Workbook workbook;

    setUp(() {
      workbook = Workbook.createDefault(title: 'AcceptanceTest');
      final sheet = workbook.activeSheet;
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Item'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'Cost'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'Widget A'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 1), '45.50'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(2, 0), 'Widget B'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(2, 1), '120.00'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(3, 0), 'Total'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(3, 1), '=SUM(B2:B3)'));
    });

    test('1. GSHEET format serialization produces valid JSON preserving workbook structure', () {
      final serializer = const WorkbookSerializer();
      final jsonString = serializer.encode(workbook);
      final decoded = json.decode(jsonString) as Map<String, dynamic>;

      expect(decoded.containsKey('schemaVersion'), isTrue);
      expect(decoded.containsKey('workbook'), isTrue);
      final wbMap = decoded['workbook'] as Map<String, dynamic>;
      expect(wbMap.containsKey('sheets'), isTrue);
      expect(wbMap['sheets'], isNotEmpty);

      // Roundtrip decode
      final reloaded = serializer.decode(jsonString);
      expect(
        reloaded.sheets.first.getCell(const CellCoordinate(0, 0))?.rawInput,
        equals('Item'),
      );
      expect(
        reloaded.sheets.first.getCell(const CellCoordinate(3, 1))?.rawInput,
        equals('=SUM(B2:B3)'),
      );
    });

    test(
      '2. XLSX format serialization produces genuine OpenXML PK zip bytes',
      () {
        final xlsxService = XlsxService();
        final bytes = xlsxService.exportXlsx(workbook);

        // Verify PK zip signature (0x50, 0x4B, 0x03, 0x04)
        expect(bytes.length, greaterThan(100));
        expect(bytes[0], equals(0x50));
        expect(bytes[1], equals(0x4B));
        expect(bytes[2], equals(0x03));
        expect(bytes[3], equals(0x04));

        // Verify roundtrip read
        final imported = xlsxService.importXlsx(bytes);
        expect(
          imported.sheets.first.getCell(const CellCoordinate(0, 0))?.rawInput,
          equals('Item'),
        );
      },
    );

    test(
      '3. CSV format serialization produces valid comma-separated UTF-8 text',
      () {
        final csvService = const CsvService();
        final csvString = csvService.exportSheetToString(
          workbook.activeSheet,
          delimiter: CsvDelimiter.comma,
        );

        expect(csvString, contains('Item,Cost'));
        expect(csvString, contains('Widget A,45.5'));
        expect(csvString, contains('Widget B,120'));

        final bytes = csvService.exportSheetBytes(
          workbook.activeSheet,
          delimiter: CsvDelimiter.comma,
        );
        expect(bytes, isNotEmpty);
        final decodedText = utf8.decode(bytes);
        expect(decodedText, equals(csvString));
      },
    );

    test(
      '4. TSV format serialization produces valid tab-separated UTF-8 text',
      () {
        final csvService = const CsvService();
        final tsvString = csvService.exportSheetToString(
          workbook.activeSheet,
          delimiter: CsvDelimiter.tab,
        );

        expect(tsvString, contains('Item\tCost'));
        expect(tsvString, contains('Widget A\t45.5'));
        expect(tsvString, contains('Widget B\t120'));

        final bytes = csvService.exportSheetBytes(
          workbook.activeSheet,
          delimiter: CsvDelimiter.tab,
        );
        expect(bytes, isNotEmpty);
        final decodedText = utf8.decode(bytes);
        expect(decodedText, equals(tsvString));
      },
    );
  });

  group('Save As Non-Destructive Export and State Handling Tests', () {
    late Directory tempDir;
    late FilePersistenceService persistenceService;
    late RecoveryService recoveryService;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('save_as_state_test_');
      persistenceService = FilePersistenceService();
      recoveryService = RecoveryService(customRecoveryDir: tempDir.path);
    });

    tearDown(() async {
      recoveryService.dispose();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('Exporting active sheet to CSV via persistence writes atomic bytes without corrupting workbook', () async {
      final state = WorkbookState();
      state.editActiveCell('Active Sheet Data');
      expect(state.isDirty, isTrue);

      final csvPath = p.join(tempDir.path, 'ExportedSheet.csv');
      final bytes = const CsvService().exportSheetBytes(
        state.activeWorksheet,
        delimiter: CsvDelimiter.comma,
      );

      await persistenceService.saveRawBytes(bytes, csvPath);

      final savedFile = File(csvPath);
      expect(await savedFile.exists(), isTrue);
      final content = await savedFile.readAsString(encoding: utf8);
      expect(content, contains('Active Sheet Data'));

      // In-memory state remains intact
      expect(state.isDirty, isTrue);
      expect(
        state.activeWorksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        equals('Active Sheet Data'),
      );
    });

    test(
      'Exporting active sheet to TSV via persistence writes tab-delimited text',
      () async {
        final state = WorkbookState();
        state.editActiveCell('Tab Data');

        final tsvPath = p.join(tempDir.path, 'ExportedSheet.tsv');
        final bytes = const CsvService().exportSheetBytes(
          state.activeWorksheet,
          delimiter: CsvDelimiter.tab,
        );

        await persistenceService.saveRawBytes(bytes, tsvPath);

        final savedFile = File(tsvPath);
        expect(await savedFile.exists(), isTrue);
        final content = await savedFile.readAsString(encoding: utf8);
        expect(content, contains('Tab Data'));
      },
    );
  });
}
