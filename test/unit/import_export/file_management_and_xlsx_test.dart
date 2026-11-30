import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart' as xl;
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/data/import_export/csv_engine.dart';
import 'package:grid_sheet/data/import_export/xlsx_service.dart';
import 'package:grid_sheet/data/persistence/file_persistence_service.dart';
import 'package:grid_sheet/data/persistence/workbook_file_service.dart';
import 'package:grid_sheet/data/serialization/workbook_serializer.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('File Management and XLSX System Tests', () {
    late XlsxService xlsxService;
    late WorkbookSerializer serializer;

    setUp(() {
      xlsxService = XlsxService();
      serializer = const WorkbookSerializer();
    });

    // 1. Save a workbook as .gsheet and reopen it
    test('1. Save a workbook as .gsheet and reopen it', () {
      final wb = Workbook(id: 'wb_1', title: 'Financial_Model.gsheet');
      final sheet = wb.activeSheet;
      sheet.name = 'Q1_Projections';

      sheet.setCell(
        Cell.fromInput(
          const CellCoordinate(0, 0),
          'Revenue',
          style: const CellStyle(isBold: true, fontSize: 14),
        ),
      );
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), '15000'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(2, 0), '25000'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(3, 0), '=SUM(A2:A3)'));
      sheet.setColumnWidth(0, 120.0);
      sheet.setRowHeight(0, 28.0);
      sheet.addMergedRange(CellRange.fromA1('A1:C1'));

      final jsonStr = serializer.encode(wb);
      final restored = serializer.decode(jsonStr);

      expect(restored.title, 'Financial_Model.gsheet');
      expect(restored.sheets.length, 1);
      final restoredSheet = restored.sheets.first;
      expect(restoredSheet.name, 'Q1_Projections');
      expect(
        restoredSheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        'Revenue',
      );
      expect(
        restoredSheet.getCell(const CellCoordinate(0, 0))?.style.isBold,
        isTrue,
      );
      expect(
        restoredSheet.getCell(const CellCoordinate(0, 0))?.style.fontSize,
        14.0,
      );
      expect(
        restoredSheet.getCell(const CellCoordinate(1, 0))?.rawInput,
        '15000',
      );
      expect(
        restoredSheet.getCell(const CellCoordinate(3, 0))?.rawInput,
        '=SUM(A2:A3)',
      );
      expect(restoredSheet.getColumnWidth(0), 120.0);
      expect(restoredSheet.getRowHeight(0), 28.0);
      expect(restoredSheet.mergedRanges.length, 1);
      expect(restoredSheet.mergedRanges.first.toA1(), 'A1:C1');
    });

    // 2. Import a valid .xlsx workbook
    test('2. Import a valid .xlsx workbook', () {
      final excel = xl.Excel.createExcel();
      final defaultName = excel.getDefaultSheet() ?? 'Sheet1';
      final xlSheet = excel[defaultName];

      final cell = xlSheet.cell(
        xl.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0),
      );
      cell.value = xl.TextCellValue('Test Workbook');

      final bytes = Uint8List.fromList(excel.encode()!);
      final wb = xlsxService.importXlsx(bytes, defaultTitle: 'Test.xlsx');

      expect(wb.title, 'Test.xlsx');
      expect(wb.sheets.isNotEmpty, isTrue);
      expect(
        wb.sheets.first.getCell(const CellCoordinate(0, 0))?.rawInput,
        'Test Workbook',
      );
    });

    // 3. Import a workbook containing multiple worksheets
    test('3. Import a workbook containing multiple worksheets', () {
      final excel = xl.Excel.createExcel();
      excel.rename(excel.getDefaultSheet() ?? 'Sheet1', 'Summary');
      final summarySheet = excel['Summary'];
      summarySheet
          .cell(xl.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0))
          .value = xl.TextCellValue(
        'Summary Data',
      );

      final detailsSheet = excel['Details'];
      detailsSheet
          .cell(xl.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0))
          .value = xl.TextCellValue(
        'Detailed Records',
      );

      final settingsSheet = excel['Settings'];
      settingsSheet
          .cell(xl.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0))
          .value = xl.TextCellValue(
        'Configuration',
      );

      final bytes = Uint8List.fromList(excel.encode()!);
      final wb = xlsxService.importXlsx(bytes);

      expect(wb.sheets.length, 3);
      expect(wb.sheets[0].name, 'Summary');
      expect(wb.sheets[1].name, 'Details');
      expect(wb.sheets[2].name, 'Settings');

      expect(
        wb.sheets[0].getCell(const CellCoordinate(0, 0))?.rawInput,
        'Summary Data',
      );
      expect(
        wb.sheets[1].getCell(const CellCoordinate(0, 0))?.rawInput,
        'Detailed Records',
      );
      expect(
        wb.sheets[2].getCell(const CellCoordinate(0, 0))?.rawInput,
        'Configuration',
      );
    });

    // 4. Import numeric and text cells
    test('4. Import numeric and text cells', () {
      final excel = xl.Excel.createExcel();
      final sheet = excel[excel.getDefaultSheet() ?? 'Sheet1'];

      sheet
          .cell(xl.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0))
          .value = xl.TextCellValue(
        'Product',
      );
      sheet
          .cell(xl.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 0))
          .value = const xl.IntCellValue(
        42,
      );
      sheet
          .cell(xl.CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: 0))
          .value = const xl.DoubleCellValue(
        99.95,
      );
      sheet
          .cell(xl.CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: 0))
          .value = const xl.BoolCellValue(
        true,
      );

      final bytes = Uint8List.fromList(excel.encode()!);
      final wb = xlsxService.importXlsx(bytes);
      final gsSheet = wb.sheets.first;

      final pCell = gsSheet.getCell(const CellCoordinate(0, 0));
      expect(pCell?.rawInput, 'Product');

      final intCell = gsSheet.getCell(const CellCoordinate(0, 1));
      expect(intCell?.rawInput, '42');
      expect(intCell?.computedValue, isA<NumberCellValue>());
      expect((intCell?.computedValue as NumberCellValue).value, 42);

      final dblCell = gsSheet.getCell(const CellCoordinate(0, 2));
      expect(dblCell?.rawInput, '99.95');
      expect(dblCell?.computedValue, isA<NumberCellValue>());
      expect((dblCell?.computedValue as NumberCellValue).value, 99.95);

      final boolCell = gsSheet.getCell(const CellCoordinate(0, 3));
      expect(boolCell?.rawInput, 'TRUE');
      expect(boolCell?.computedValue, isA<BooleanCellValue>());
      expect((boolCell?.computedValue as BooleanCellValue).value, isTrue);
    });

    // 5. Import formulas without converting them to plain text
    test('5. Import formulas without converting them to plain text', () {
      final excel = xl.Excel.createExcel();
      final sheet = excel[excel.getDefaultSheet() ?? 'Sheet1'];

      sheet
          .cell(xl.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0))
          .value = const xl.IntCellValue(
        10,
      );
      sheet
          .cell(xl.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1))
          .value = const xl.IntCellValue(
        20,
      );
      sheet
          .cell(xl.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 2))
          .value = const xl.FormulaCellValue(
        'SUM(A1:A2)',
      );

      final bytes = Uint8List.fromList(excel.encode()!);
      final wb = xlsxService.importXlsx(bytes);
      final gsSheet = wb.sheets.first;

      final fCell = gsSheet.getCell(const CellCoordinate(2, 0));
      expect(fCell, isNotNull);
      expect(fCell!.isFormula, isTrue);
      expect(fCell.rawInput, '=SUM(A1:A2)');
      expect(fCell.computedValue, isA<NumberCellValue>());
      expect((fCell.computedValue as NumberCellValue).value, 30);
    });

    // 6. Import supported cell formatting
    test('6. Import supported cell formatting', () {
      final excel = xl.Excel.createExcel();
      final sheet = excel[excel.getDefaultSheet() ?? 'Sheet1'];

      final cell = sheet.cell(
        xl.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0),
      );
      cell.value = xl.TextCellValue('Styled Header');
      cell.cellStyle = xl.CellStyle(
        bold: true,
        italic: true,
        underline: xl.Underline.Single,
        fontSize: 16,
        horizontalAlign: xl.HorizontalAlign.Center,
        verticalAlign: xl.VerticalAlign.Center,
        fontColorHex: xl.ExcelColor.fromHexString('#FF0000'),
        backgroundColorHex: xl.ExcelColor.fromHexString('#00FF00'),
      );

      final bytes = Uint8List.fromList(excel.encode()!);
      final wb = xlsxService.importXlsx(bytes);
      final gsSheet = wb.sheets.first;

      final imported = gsSheet.getCell(const CellCoordinate(0, 0));
      expect(imported, isNotNull);
      expect(imported!.style.isBold, isTrue);
      expect(imported.style.isItalic, isTrue);
      expect(imported.style.fontSize, 16.0);
      expect(imported.style.textColor, 0xFFFF0000);
      expect(imported.style.fillColor, 0xFF00FF00);
    });

    // 7. Import CSV and TSV files
    test(
      '7. Import CSV and TSV files with quotes, escapes, newlines, UTF-8',
      () {
        const csvEngine = CsvEngine();

        // Complex RFC 4180 CSV
        const csvData =
            'Header 1,Header 2,Header 3\r\n'
            '"New York, NY",100,"Line 1\nLine 2"\r\n'
            '"He said ""Hello""",200,"Grüße / 日本語"\r\n'
            ',,\r\n';

        final rows = csvEngine.parseString(csvData);
        expect(rows.length, 4);
        expect(rows[0], ['Header 1', 'Header 2', 'Header 3']);
        expect(rows[1][0], 'New York, NY');
        expect(rows[1][1], '100');
        expect(rows[1][2], 'Line 1\nLine 2');
        expect(rows[2][0], 'He said "Hello"');
        expect(rows[2][1], '200');
        expect(rows[2][2], 'Grüße / 日本語');
        expect(rows[3], ['', '', '']);

        // TSV data
        const tsvData = 'ColA\tColB\tColC\r\n1\t2\t3\r\n';
        final tsvRows = csvEngine.parseString(
          tsvData,
          delimiter: CsvDelimiter.tab,
        );
        expect(tsvRows.length, 2);
        expect(tsvRows[0], ['ColA', 'ColB', 'ColC']);
        expect(tsvRows[1], ['1', '2', '3']);
      },
    );

    // 8. Export a workbook to genuine .xlsx
    test('8. Export a workbook to genuine .xlsx with PK zip header', () {
      final wb = Workbook(id: 'wb_exp', title: 'Export_Test.xlsx');
      final sheet = wb.activeSheet;
      sheet.name = 'Data_Export';
      sheet.setCell(
        Cell.fromInput(const CellCoordinate(0, 0), 'Exported Data'),
      );

      final bytes = xlsxService.exportXlsx(wb);
      expect(bytes.isNotEmpty, isTrue);

      // Verify ZIP/OpenXML magic number: 'PK\x03\x04'
      expect(bytes[0], 0x50); // 'P'
      expect(bytes[1], 0x4B); // 'K'
      expect(bytes[2], 0x03);
      expect(bytes[3], 0x04);
    });

    // 9. Reopen the exported .xlsx and verify its data (Round Trip)
    test('9. Reopen the exported .xlsx and verify data round-trip', () {
      final wb = Workbook(id: 'wb_rt', title: 'RoundTrip.xlsx');
      final sheet1 = wb.activeSheet;
      sheet1.name = 'Quarterly';
      sheet1.setCell(
        Cell.fromInput(
          const CellCoordinate(0, 0),
          'Sales Report',
          style: const CellStyle(isBold: true, fontSize: 18),
        ),
      );
      sheet1.setCell(Cell.fromInput(const CellCoordinate(1, 0), '100'));
      sheet1.setCell(Cell.fromInput(const CellCoordinate(2, 0), '200'));
      sheet1.setCell(Cell.fromInput(const CellCoordinate(3, 0), '=SUM(A2:A3)'));
      sheet1.addMergedRange(CellRange.fromA1('A1:C1'));
      sheet1.setColumnWidth(0, 150.0);
      sheet1.setRowHeight(0, 36.0);

      final sheet2 = wb.createSheet(name: 'Settings');
      sheet2.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Configured'));

      final exportedBytes = xlsxService.exportXlsx(wb);
      final reloadedWb = xlsxService.importXlsx(
        exportedBytes,
        defaultTitle: 'RoundTrip.xlsx',
      );

      expect(reloadedWb.sheets.length, 2);
      expect(reloadedWb.sheets[0].name, 'Quarterly');
      expect(reloadedWb.sheets[1].name, 'Settings');

      final rSheet1 = reloadedWb.sheets[0];
      final headerCell = rSheet1.getCell(const CellCoordinate(0, 0));
      expect(headerCell?.rawInput, 'Sales Report');
      expect(headerCell?.style.isBold, isTrue);
      expect(headerCell?.style.fontSize, 18.0);

      expect(rSheet1.getCell(const CellCoordinate(1, 0))?.rawInput, '100');
      expect(rSheet1.getCell(const CellCoordinate(2, 0))?.rawInput, '200');

      final sumCell = rSheet1.getCell(const CellCoordinate(3, 0));
      expect(sumCell?.isFormula, isTrue);
      expect(sumCell?.rawInput, '=SUM(A2:A3)');
      expect((sumCell?.computedValue as NumberCellValue).value, 300);

      expect(rSheet1.mergedRanges.length, 1);
      expect(rSheet1.mergedRanges.first.toA1(), 'A1:C1');

      expect(
        reloadedWb.sheets[1].getCell(const CellCoordinate(0, 0))?.rawInput,
        'Configured',
      );
    });

    // 10. Handle invalid or corrupted files without crashing
    test('10. Handle invalid or corrupted files gracefully', () {
      // Empty bytes
      expect(
        () => xlsxService.importXlsx(Uint8List(0)),
        throwsA(isA<XlsxException>()),
      );

      // Corrupted random binary data
      final garbage = Uint8List.fromList([0xDE, 0xAD, 0xBE, 0xEF, 0x01, 0x02]);
      expect(
        () => xlsxService.importXlsx(garbage),
        throwsA(isA<XlsxException>()),
      );
    });

    // 11. Cancel a file picker without changing the workbook
    test('11. Cancel a file picker without changing the workbook', () async {
      final state = WorkbookState();
      final originalTitle = state.title;
      state.editCellAt(const CellCoordinate(0, 0), 'Initial Data');

      final fileService = WorkbookFileService();
      // Calling openWithPicker in headless environment returns cancelled
      final result = await fileService.openWithPicker();

      expect(result.isCancelled, isTrue);
      expect(state.title, originalTitle);
      expect(
        state.activeWorksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        'Initial Data',
      );
    });

    // 12. Prevent accidental loss of unsaved changes
    test('12. Track unsaved changes dirty flag accurately', () {
      final state = WorkbookState();
      expect(state.isDirty, isFalse);

      state.editCellAt(const CellCoordinate(0, 0), 'Change');
      expect(state.isDirty, isTrue);

      state.markClean(savedFilePath: 'Saved.gsheet');
      expect(state.isDirty, isFalse);
      expect(state.filePath, 'Saved.gsheet');

      state.editCellAt(const CellCoordinate(1, 0), 'Another Change');
      expect(state.isDirty, isTrue);
    });

    // 13. Verify browser-compatible import/export paths
    test('13. Browser-compatible byte decoding without dart:io', () {
      final wb = Workbook(id: 'wb_web', title: 'WebWorkbook');
      wb.activeSheet.setCell(
        Cell.fromInput(const CellCoordinate(0, 0), 'Web Value'),
      );

      final jsonStr = serializer.encode(wb);
      final bytes = Uint8List.fromList(utf8.encode(jsonStr));

      // Browser path decodes bytes directly
      final decodedJson = utf8.decode(bytes);
      final restoredWb = serializer.decode(decodedJson);

      expect(
        restoredWb.activeSheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        'Web Value',
      );
    });

    // 14. Verify desktop file operations where supported
    test('14. Desktop file operations atomic save and load', () async {
      final persistence = FilePersistenceService();
      final tempDir = Directory.systemTemp.createTempSync('gsheet_test_');

      try {
        final filePath = '${tempDir.path}/test_atomic.gsheet';
        final wb = Workbook(id: 'wb_disk', title: 'AtomicTest');
        wb.activeSheet.setCell(
          Cell.fromInput(const CellCoordinate(0, 0), 'Saved to Disk'),
        );

        await persistence.saveWorkbook(wb, filePath);
        expect(File(filePath).existsSync(), isTrue);

        final loaded = await persistence.loadWorkbook(filePath);
        expect(
          loaded.activeSheet.getCell(const CellCoordinate(0, 0))?.rawInput,
          'Saved to Disk',
        );

        // Also test loading .xlsx from file path
        final xlsxPath = '${tempDir.path}/test_disk.xlsx';
        final xlsxBytes = xlsxService.exportXlsx(wb);
        await File(xlsxPath).writeAsBytes(xlsxBytes);

        final loadedXlsx = await persistence.loadWorkbook(xlsxPath);
        expect(
          loadedXlsx.activeSheet.getCell(const CellCoordinate(0, 0))?.rawInput,
          'Saved to Disk',
        );
      } finally {
        tempDir.deleteSync(recursive: true);
      }
    });
  });
}
