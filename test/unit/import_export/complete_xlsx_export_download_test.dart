import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/data/import_export/xlsx_service.dart';
import 'package:grid_sheet/data/persistence/file_persistence_service.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('Phase 1.3: formatWorkbookFileName Robust File Naming Tests', () {
    test('Preserves base name and appends target extension', () {
      expect(
        formatWorkbookFileName('Financials', targetExtension: 'xlsx'),
        'Financials.xlsx',
      );
      expect(
        formatWorkbookFileName('Financials', targetFormat: 'gsheet'),
        'Financials.gsheet',
      );
    });

    test(
      'Replaces existing extensions cleanly without duplicate extensions',
      () {
        expect(
          formatWorkbookFileName(
            'Expenses 2024.gsheet',
            targetExtension: 'xlsx',
          ),
          'Expenses 2024.xlsx',
        );
        expect(
          formatWorkbookFileName('Expenses 2024.xlsx', targetFormat: 'gsheet'),
          'Expenses 2024.gsheet',
        );
        expect(
          formatWorkbookFileName('Report.csv', targetExtension: 'xlsx'),
          'Report.xlsx',
        );
        expect(
          formatWorkbookFileName('Data.tsv', targetExtension: 'xlsx'),
          'Data.xlsx',
        );
        // Stacked extensions
        expect(
          formatWorkbookFileName(
            'Expenses 2024.gsheet.xlsx',
            targetExtension: 'xlsx',
          ),
          'Expenses 2024.xlsx',
        );
        expect(
          formatWorkbookFileName(
            'Expenses 2024.xlsx.gsheet',
            targetExtension: 'xlsx',
          ),
          'Expenses 2024.xlsx',
        );
        expect(
          formatWorkbookFileName(
            'Expenses 2024.gsheet.xlsx',
            targetExtension: 'gsheet',
          ),
          'Expenses 2024.gsheet',
        );
      },
    );

    test(
      'Sanitizes invalid file system characters while preserving valid spaces',
      () {
        final sanitized = formatWorkbookFileName(
          'Annual Report / 2024: Q1 * Final? <draft> | test',
          targetExtension: 'xlsx',
        );
        expect(sanitized.contains('/'), isFalse);
        expect(sanitized.contains(':'), isFalse);
        expect(sanitized.contains('*'), isFalse);
        expect(sanitized.contains('?'), isFalse);
        expect(sanitized.contains('<'), isFalse);
        expect(sanitized.contains('>'), isFalse);
        expect(sanitized.contains('|'), isFalse);
        expect(sanitized.endsWith('.xlsx'), isTrue);
        expect(sanitized.contains('Annual Report'), isTrue);
      },
    );

    test('Handles null, empty and whitespace names with fallback', () {
      expect(
        formatWorkbookFileName(null, targetExtension: 'xlsx'),
        'Workbook.xlsx',
      );
      expect(
        formatWorkbookFileName('', targetExtension: 'xlsx'),
        'Workbook.xlsx',
      );
      expect(
        formatWorkbookFileName('   ', targetFormat: 'gsheet'),
        'Workbook.gsheet',
      );
    });
  });

  group('Phase 3 & 4: Genuine XLSX Export & Style Preservation', () {
    late XlsxService xlsxService;

    setUp(() {
      xlsxService = XlsxService();
    });

    test('Exports multiple sheets in correct order with all cell types & leading zeros', () {
      final wb = Workbook(id: 'multi_sheet_test', title: 'Accounting 2024');

      // Sheet 1: Summary
      final sheet1 = wb.activeSheet;
      sheet1.name = 'Summary';

      // Leading zero identifier
      sheet1.setCell(
        Cell.fromInput(const CellCoordinate(0, 0), 'Account Code'),
      );
      sheet1.setCell(Cell.fromInput(const CellCoordinate(1, 0), '012345'));
      sheet1.setCell(Cell.fromInput(const CellCoordinate(2, 0), '007'));

      // Numbers, negative, decimals, booleans, dates
      sheet1.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'Amount'));
      sheet1.setCell(Cell.fromInput(const CellCoordinate(1, 1), '1500.50'));
      sheet1.setCell(Cell.fromInput(const CellCoordinate(2, 1), '-250.75'));

      sheet1.setCell(Cell.fromInput(const CellCoordinate(0, 2), 'Active'));
      sheet1.setCell(Cell.fromInput(const CellCoordinate(1, 2), 'TRUE'));

      sheet1.setCell(Cell.fromInput(const CellCoordinate(0, 3), 'Date'));
      sheet1.setCell(Cell.fromInput(const CellCoordinate(1, 3), '2024-11-19'));

      // Formula with '='
      sheet1.setCell(Cell.fromInput(const CellCoordinate(0, 4), 'Total'));
      sheet1.setCell(Cell.fromInput(const CellCoordinate(1, 4), '=SUM(B2:B3)'));

      // Sheet 2: Details
      final sheet2 = wb.createSheet(name: 'Details');
      sheet2.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Item'));
      sheet2.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'Laptop'));
      sheet2.setCell(Cell.fromInput(const CellCoordinate(2, 0), 'Monitor'));

      // Export
      final bytes = xlsxService.exportXlsx(wb);
      expect(bytes, isNotEmpty);

      // Verify ZIP OpenXML header: 0x50 0x4B 0x03 0x04 ("PK..")
      expect(bytes[0], 0x50);
      expect(bytes[1], 0x4B);
      expect(bytes[2], 0x03);
      expect(bytes[3], 0x04);

      // Re-import and verify data integrity
      final reimported = xlsxService.importXlsx(
        bytes,
        defaultTitle: 'Imported',
      );
      expect(reimported.sheets.length, 2);
      expect(reimported.sheets[0].name, 'Summary');
      expect(reimported.sheets[1].name, 'Details');

      // Verify leading zero strings are NOT converted to integer 12345 or 7
      final codeCell1 = reimported.sheets[0].getCell(
        const CellCoordinate(1, 0),
      );
      expect(codeCell1?.rawInput, '012345');
      final codeCell2 = reimported.sheets[0].getCell(
        const CellCoordinate(2, 0),
      );
      expect(codeCell2?.rawInput, '007');

      // Verify numeric cell
      final numCell = reimported.sheets[0].getCell(const CellCoordinate(1, 1));
      expect(numCell?.rawInput, '1500.5');

      // Verify formula cell preserved with '='
      final formulaCell = reimported.sheets[0].getCell(
        const CellCoordinate(1, 4),
      );
      expect(formulaCell?.rawInput, '=SUM(B2:B3)');
      expect(formulaCell?.isFormula, isTrue);
    });

    test('Preserves full cell styling, fonts, borders, alignments, and merged ranges', () {
      final wb = Workbook(id: 'styled_test', title: 'Styled Workbook');
      final sheet = wb.activeSheet;
      sheet.name = 'Styled';

      // Styled cell: Bold, Roboto, 14pt, blue fill, white text, center aligned, wrapped, borders
      sheet.setCell(
        Cell.fromInput(
          const CellCoordinate(0, 0),
          'Header Title',
          style: const CellStyle(
            fontFamily: 'Roboto',
            fontSize: 14.0,
            isBold: true,
            isItalic: true,
            isUnderline: true,
            fillColor: 0xFF1E88E5,
            textColor: 0xFFFFFFFF,
            horizontalAlignment: CellHorizontalAlignment.center,
            verticalAlignment: CellVerticalAlignment.middle,
            isWrapped: true,
            borders: CellBorders(
              top: CellBorderSide(
                style: CellBorderStyle.thin,
                color: 0xFF000000,
              ),
              bottom: CellBorderSide(
                style: CellBorderStyle.doubleBorder,
                color: 0xFF000000,
              ),
            ),
          ),
        ),
      );

      // Custom dimensions
      sheet.setColumnWidth(0, 150.0);
      sheet.setRowHeight(0, 36.0);

      // Merged range
      sheet.addMergedRange(CellRange.fromA1('A1:C1'));

      final bytes = xlsxService.exportXlsx(wb);

      // Verify OpenXML styles.xml contains proper alignment and font tags
      final archive = ZipDecoder().decodeBytes(bytes);
      final stylesFile = archive.findFile('xl/styles.xml');
      expect(stylesFile, isNotNull);
      final stylesXml = utf8.decode(stylesFile!.content as List<int>);
      expect(stylesXml.contains('horizontal="center"'), isTrue);
      expect(stylesXml.contains('vertical="center"'), isTrue);

      final reimported = xlsxService.importXlsx(bytes);
      final reimportedSheet = reimported.sheets.first;

      final cell = reimportedSheet.getCell(const CellCoordinate(0, 0));
      expect(cell, isNotNull);
      expect(cell?.rawInput, 'Header Title');
      expect(cell?.style.isBold, isTrue);
      expect(cell?.style.isItalic, isTrue);
      expect(cell?.style.fontSize, 14.0);

      // Merged range preserved
      expect(reimportedSheet.mergedRanges.length, 1);
      expect(reimportedSheet.mergedRanges.first.a1, 'A1:C1');

      // Column width & row height preserved
      expect(reimportedSheet.getColumnWidth(0), closeTo(150.0, 0.5));
      expect(reimportedSheet.getRowHeight(0), closeTo(36.0, 1.0));
    });

    test(
      'Phase 5: OpenXML package injection for Freeze Panes & Data Validations',
      () {
        final wb = Workbook(id: 'adv_test', title: 'Advanced Workbook');
        final sheet = wb.activeSheet;
        sheet.name = 'DataSheet';

        sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'ID'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'Status'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), '1'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(1, 1), 'Approved'));

        // Freeze top row and first column
        sheet.freezePanes(rows: 1, cols: 1);

        // Add list validation rule for Status column B2:B10
        sheet.addValidationRule(
          DataValidationRule(
            range: CellRange.fromA1('B2:B10'),
            type: DataValidationType.list,
            listItems: const ['Pending', 'Approved', 'Rejected'],
          ),
        );

        final bytes = xlsxService.exportXlsx(wb);

        // Verify the OpenXML package structure directly via ZIP inspection
        final archive = ZipDecoder().decodeBytes(bytes);
        final sheetXmlFile = archive.findFile('xl/worksheets/sheet1.xml');
        expect(sheetXmlFile, isNotNull);

        final xmlString = utf8.decode(sheetXmlFile!.content as List<int>);

        // Verify <pane> injection
        expect(xmlString.contains('<pane'), isTrue);
        expect(xmlString.contains('state="frozen"'), isTrue);
        expect(xmlString.contains('ySplit="1"'), isTrue);
        expect(xmlString.contains('xSplit="1"'), isTrue);

        // Verify <dataValidations> injection
        expect(xmlString.contains('<dataValidations'), isTrue);
        expect(xmlString.contains('type="list"'), isTrue);
        expect(xmlString.contains('Pending,Approved,Rejected'), isTrue);

        // Re-importing restores freeze panes
        final reimported = xlsxService.importXlsx(bytes);
        expect(reimported.sheets.first.frozenRows, 1);
        expect(reimported.sheets.first.frozenCols, 1);
      },
    );

    test('Phase 10: XlsxExportSummary reports accurate counts and limitations honestly', () {
      final wb = Workbook(id: 'summary_test', title: 'Summary Test');
      final sheet = wb.activeSheet;
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Item'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), '100'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(2, 0), '=SUM(A2:A2)'));
      sheet.freezePanes(rows: 1, cols: 0);

      // Add a vector shape (preserved in .gsheet, unsupported in .xlsx)
      sheet.addShape(
        const SheetShape(
          id: 'shape_1',
          type: ShapeType.rectangle,
          left: 100,
          top: 100,
          width: 50,
          height: 50,
        ),
      );

      final result = xlsxService.exportXlsxWithSummary(wb);
      final summary = result.summary;
      expect(summary.totalSheets, 1);
      expect(summary.totalCells, 3);
      expect(summary.totalFormulas, 1);
      expect(summary.totalFrozenPanes, 1);
      expect(summary.hasLimitations, isTrue);
      expect(summary.limitations.length, 1);
      expect(summary.limitations.first.contains('Vector shapes'), isTrue);
      expect(summary.preservedFeatures.contains('Freeze Panes'), isTrue);
    });
  });
}
