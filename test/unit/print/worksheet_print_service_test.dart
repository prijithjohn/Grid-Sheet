import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/print/services/worksheet_print_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Builds a PDF containing the configured worksheet print range',
    () async {
      final worksheet = Worksheet(id: 'sheet', name: 'Report');
      worksheet.setCell(
        Cell.fromInput(const CellCoordinate(0, 0), 'Résumé included cell'),
      );
      worksheet.setCell(
        Cell.fromInput(const CellCoordinate(20, 20), 'Outside print area'),
      );
      final setup = PageSetupModel(
        paperSize: PaperSize.a4,
        printArea: CellRange.fromA1('A1:B2'),
        showGridlines: false,
        showHeadings: false,
        margins: PageMarginsPreset.custom,
        customMargins: const PageMargins(
          top: 20,
          bottom: 30,
          left: 40,
          right: 50,
        ),
      );

      final pdf = await WorksheetPrintService.buildPdf(worksheet, setup);

      final fontAsset = await rootBundle.load(
        'assets/fonts/Roboto-Regular.ttf',
      );
      expect(fontAsset.lengthInBytes, greaterThan(1000));
      expect(utf8.decode(pdf.take(5).toList()), '%PDF-');
      expect(pdf.length, greaterThan(500));
      expect(setup.calculatePages(worksheet), hasLength(1));
      expect(setup.calculatePages(worksheet).single.range.a1, 'A1:B2');
    },
  );

  test(
    'Builds a one-page PDF with headings inside the printable area',
    () async {
      final worksheet = Worksheet(id: 'sheet', name: 'Fitted');
      worksheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'First'));
      worksheet.setCell(Cell.fromInput(const CellCoordinate(4, 3), 'Last'));
      final setup = PageSetupModel(
        paperSize: PaperSize.a4,
        fitToWidthPages: 1,
        fitToHeightPages: 1,
      );
      final layout = PrintPageLayout(setup);

      final page = setup.calculatePages(worksheet).single;
      final renderedWidth =
          (4 * Worksheet.defaultColumnWidth + layout.rowHeadingWidth) *
          page.scale;
      final renderedHeight =
          (5 * Worksheet.defaultRowHeight + layout.columnHeadingHeight) *
          page.scale;
      final pdf = await WorksheetPrintService.buildPdf(worksheet, setup);

      expect(renderedWidth, lessThanOrEqualTo(layout.contentWidth + 0.01));
      expect(renderedHeight, lessThanOrEqualTo(layout.contentHeight + 0.01));
      expect(utf8.decode(pdf.take(5).toList()), '%PDF-');
      expect(pdf.length, greaterThan(500));
    },
  );
}
