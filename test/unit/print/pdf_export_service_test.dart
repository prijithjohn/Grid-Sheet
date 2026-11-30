import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/print/services/pdf_export_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PdfExportService Unit Tests', () {
    late Workbook workbook;
    late Worksheet sheet1;
    late Worksheet sheet2;

    setUp(() {
      sheet1 = Worksheet(id: 'sheet1', name: 'Sheet1');
      sheet2 = Worksheet(id: 'sheet2', name: 'Sheet2');
      workbook = Workbook(id: 'wb1', initialSheets: [sheet1, sheet2]);

      // Populate sheet1
      sheet1.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Header A'));
      sheet1.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'Header B'));
      sheet1.setCell(Cell.fromInput(const CellCoordinate(1, 0), '100'));
      sheet1.setCell(Cell.fromInput(const CellCoordinate(1, 1), '200'));

      // Populate sheet2
      sheet2.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Sheet2 Data'));
    });

    test('generates valid PDF byte stream for active sheet', () async {
      final bytes = await PdfExportService.generatePdfBytes(
        workbook: workbook,
        options: const PdfExportOptions(
          scope: PdfExportScope.activeSheet,
          paperSize: PaperSize.a4,
          orientation: PageOrientation.portrait,
          scalingMode: PageScalingMode.fitToWidth,
          showGridlines: true,
          showHeadings: true,
          showPageNumbers: true,
        ),
        activeSheetIndex: 0,
      );

      expect(bytes, isNotEmpty);
      // Valid PDF magic header check
      final header = ascii.decode(bytes.sublist(0, 4));
      expect(header, equals('%PDF'));
    });

    test('generates unified multi-page PDF for entire workbook', () async {
      final bytes = await PdfExportService.generatePdfBytes(
        workbook: workbook,
        options: const PdfExportOptions(
          scope: PdfExportScope.entireWorkbook,
          paperSize: PaperSize.letter,
          orientation: PageOrientation.landscape,
          customHeader: 'Executive Annual Report',
          customFooter: 'Confidential Internal',
        ),
      );

      expect(bytes, isNotEmpty);
      final header = ascii.decode(bytes.sublist(0, 4));
      expect(header, equals('%PDF'));
    });

    test('generates PDF for selected range only', () async {
      final range = CellRange.fromBounds(
        topRow: 0,
        bottomRow: 0,
        leftCol: 0,
        rightCol: 1,
      );
      final bytes = await PdfExportService.generatePdfBytes(
        workbook: workbook,
        options: PdfExportOptions(
          scope: PdfExportScope.selectedRange,
          selectedRange: range,
          paperSize: PaperSize.a4,
        ),
      );

      expect(bytes, isNotEmpty);
      final header = ascii.decode(bytes.sublist(0, 4));
      expect(header, equals('%PDF'));
    });
  });
}
