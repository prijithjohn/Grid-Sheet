import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('Feature 10 — Print and Page Setup Unit & Workflow Tests', () {
    late WorkbookState state;

    setUp(() {
      state = WorkbookState();
    });

    Worksheet worksheetWithBounds(int rowCount, int columnCount) {
      final worksheet = Worksheet(id: 'layout', name: 'Layout');
      worksheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'first'));
      worksheet.setCell(
        Cell.fromInput(CellCoordinate(rowCount - 1, columnCount - 1), 'last'),
      );
      return worksheet;
    }

    test('Paper dimensions and orientation calculations', () {
      final setupPortrait = PageSetupModel(
        paperSize: PaperSize.letter,
        orientation: PageOrientation.portrait,
      );
      expect(setupPortrait.pageWidth, 816);
      expect(setupPortrait.pageHeight, 1056);

      final setupLandscape = PageSetupModel(
        paperSize: PaperSize.letter,
        orientation: PageOrientation.landscape,
      );
      expect(setupLandscape.pageWidth, 1056);
      expect(setupLandscape.pageHeight, 816);

      // Printable area after margins
      final setupNormal = PageSetupModel(margins: PageMarginsPreset.normal);
      expect(setupNormal.printableWidth, setupNormal.pageWidth - 67 - 67);
      expect(setupNormal.printableHeight, setupNormal.pageHeight - 72 - 72);
    });

    test('All supported paper sizes and orientations use real dimensions', () {
      final expected = <PaperSize, List<double>>{
        PaperSize.a3: [1122.52, 1587.40],
        PaperSize.a4: [793.70, 1122.52],
        PaperSize.a5: [559.37, 793.70],
        PaperSize.letter: [816, 1056],
        PaperSize.legal: [816, 1344],
        PaperSize.tabloid: [1056, 1632],
      };

      for (final entry in expected.entries) {
        final portrait = PageSetupModel(paperSize: entry.key);
        expect(portrait.pageWidth, closeTo(entry.value[0], 0.01));
        expect(portrait.pageHeight, closeTo(entry.value[1], 0.01));

        final landscape = PageSetupModel(
          paperSize: entry.key,
          orientation: PageOrientation.landscape,
        );
        expect(landscape.pageWidth, portrait.pageHeight);
        expect(landscape.pageHeight, portrait.pageWidth);
      }
    });

    test('Calculates multi-page slices for large worksheet', () {
      final sheet = state.activeWorksheet;

      // Populate 60 rows and 15 columns
      for (int r = 0; r < 60; r++) {
        for (int c = 0; c < 15; c++) {
          sheet.setCell(Cell.fromInput(CellCoordinate(r, c), 'Val $r-$c'));
        }
      }

      final setup = PageSetupModel(
        paperSize: PaperSize.letter,
        orientation: PageOrientation.portrait,
        scalingMode: PageScalingMode.actualSize,
      );

      final pages = setup.calculatePages(sheet);
      expect(pages.length, greaterThan(1));

      // First page starts at row 0, col 0
      final first = pages.first;
      expect(first.startRow, 0);
      expect(first.startCol, 0);
      expect(first.endRow, greaterThan(0));

      // Last page reaches bottom-right cell
      final last = pages.last;
      expect(last.endRow, 59);
      expect(last.endCol, 14);
    });

    test('Fit to Page scaling produces exactly 1 page', () {
      final sheet = state.activeWorksheet;

      for (int r = 0; r < 50; r++) {
        for (int c = 0; c < 12; c++) {
          sheet.setCell(Cell.fromInput(CellCoordinate(r, c), '$r,$c'));
        }
      }

      final setup = PageSetupModel(scalingMode: PageScalingMode.fitToPage);

      final pages = setup.calculatePages(sheet);
      expect(pages.length, 1);
      expect(pages.first.scale, lessThan(1.0));
      expect(pages.first.startRow, 0);
      expect(pages.first.endRow, 49);
      expect(pages.first.startCol, 0);
      expect(pages.first.endCol, 11);
    });

    test('Print Area constraint restricts pagination to specified bounds', () {
      final sheet = state.activeWorksheet;

      // Populate A1 to Z100
      for (int r = 0; r < 100; r++) {
        sheet.setCell(Cell.fromInput(CellCoordinate(r, 0), 'Row $r'));
      }

      // Restrict print area to B2:D10
      final printArea = CellRange.fromBounds(
        topRow: 1,
        bottomRow: 9,
        leftCol: 1,
        rightCol: 3,
      );
      final setup = PageSetupModel(printArea: printArea);

      final pages = setup.calculatePages(sheet);
      expect(pages.first.startRow, 1);
      expect(pages.first.endRow, 9);
      expect(pages.first.startCol, 1);
      expect(pages.first.endCol, 3);
    });

    test('Width and height fitting constrain their respective page counts', () {
      final sheet = state.activeWorksheet;
      for (var row = 0; row < 100; row++) {
        for (var col = 0; col < 6; col++) {
          sheet.setCell(Cell.fromInput(CellCoordinate(row, col), '$row,$col'));
        }
      }
      for (var col = 0; col < 6; col++) {
        sheet.setColumnWidth(col, 500);
      }

      for (var maxPages = 1; maxPages <= 5; maxPages++) {
        final widthFit = PageSetupModel(fitToWidthPages: maxPages);
        final widthPages = widthFit.calculatePages(sheet);
        expect(
          widthPages.map((page) => page.startCol).toSet().length,
          lessThanOrEqualTo(maxPages),
        );
      }

      final heightFit = PageSetupModel(fitToHeightPages: 1);
      for (var row = 100; row < 200; row++) {
        for (var col = 6; col < 45; col++) {
          sheet.setCell(Cell.fromInput(CellCoordinate(row, col), '$row,$col'));
        }
      }
      heightFit.printArea = CellRange.fromBounds(
        topRow: 0,
        bottomRow: 199,
        leftCol: 0,
        rightCol: 44,
      );
      final heightPages = heightFit.calculatePages(sheet);
      expect(heightPages.map((page) => page.startRow).toSet(), hasLength(1));
      expect(
        heightPages.map((page) => page.startCol).toSet().length,
        greaterThan(1),
      );
      for (var maxPages = 2; maxPages <= 5; maxPages++) {
        final setup = PageSetupModel(
          fitToHeightPages: maxPages,
          printArea: heightFit.printArea,
        );
        final pages = setup.calculatePages(sheet);
        expect(
          pages.map((page) => page.startRow).toSet().length,
          lessThanOrEqualTo(maxPages),
        );
      }

      final manualScale = PageSetupModel();
      manualScale.setManualScale(200);
      expect(manualScale.manualScale, isTrue);
      expect(manualScale.fitToWidthPages, 0);
      expect(manualScale.fitToHeightPages, 0);
      expect(manualScale.calculatePages(sheet).length, greaterThan(1));
    });

    test('A4 portrait fits a small range to one page wide', () {
      final worksheet = worksheetWithBounds(5, 4);
      final setup = PageSetupModel(paperSize: PaperSize.a4, fitToWidthPages: 1);
      final page = setup.calculatePages(worksheet).single;
      final layout = PrintPageLayout(setup);
      final rangeWidth = 4 * Worksheet.defaultColumnWidth;
      final rangeHeight = 5 * Worksheet.defaultRowHeight;

      expect(page.scale, greaterThan(1));
      expect(
        (rangeWidth + layout.rowHeadingWidth) * page.scale,
        closeTo(layout.contentWidth, 0.01),
      );
      expect(
        (rangeHeight + layout.columnHeadingHeight) * page.scale,
        lessThan(layout.contentHeight),
      );
    });

    test('A4 landscape fits a small range to one page without distortion', () {
      final worksheet = worksheetWithBounds(5, 4);
      final setup = PageSetupModel(
        paperSize: PaperSize.a4,
        orientation: PageOrientation.landscape,
        fitToWidthPages: 1,
        fitToHeightPages: 1,
      );
      final page = setup.calculatePages(worksheet).single;
      final layout = PrintPageLayout(setup);
      final sourceWidth =
          4 * Worksheet.defaultColumnWidth + layout.rowHeadingWidth;
      final sourceHeight =
          5 * Worksheet.defaultRowHeight + layout.columnHeadingHeight;
      final renderedWidth = sourceWidth * page.scale;
      final renderedHeight = sourceHeight * page.scale;

      expect(page.scale, greaterThan(1));
      expect(renderedWidth, lessThanOrEqualTo(layout.contentWidth + 0.01));
      expect(renderedHeight, lessThanOrEqualTo(layout.contentHeight + 0.01));
      expect(
        renderedWidth / renderedHeight,
        closeTo(sourceWidth / sourceHeight, 1e-10),
      );
    });

    test(
      'Automatic scaling paginates large ranges; fit-to-page contains them',
      () {
        final worksheet = worksheetWithBounds(100, 20);
        final automatic = PageSetupModel(paperSize: PaperSize.a4);
        final automaticPages = automatic.calculatePages(worksheet);
        expect(automaticPages.length, greaterThan(1));
        expect(automaticPages.first.scale, 1);
        expect(automaticPages.last.endRow, 99);
        expect(automaticPages.last.endCol, 19);

        final fitted = PageSetupModel(
          paperSize: PaperSize.a4,
          fitToWidthPages: 1,
          fitToHeightPages: 1,
        );
        final fittedPages = fitted.calculatePages(worksheet);
        final page = fittedPages.single;
        final layout = PrintPageLayout(fitted);
        final rangeWidth =
            20 * Worksheet.defaultColumnWidth + layout.rowHeadingWidth;
        final rangeHeight =
            100 * Worksheet.defaultRowHeight + layout.columnHeadingHeight;

        expect(
          rangeWidth * page.scale,
          lessThanOrEqualTo(layout.contentWidth + 0.01),
        );
        expect(
          rangeHeight * page.scale,
          lessThanOrEqualTo(layout.contentHeight + 0.01),
        );
      },
    );

    test('Printable area uses margins and reserves page header and footer', () {
      final setup = PageSetupModel(
        paperSize: PaperSize.a4,
        margins: PageMarginsPreset.custom,
        customMargins: const PageMargins(
          top: 30,
          bottom: 50,
          left: 40,
          right: 60,
        ),
      );
      final layout = PrintPageLayout(setup);

      expect(layout.contentLeft, 40);
      expect(layout.contentTop, 50);
      expect(layout.contentWidth, setup.pageWidth - 100);
      expect(layout.contentHeight, setup.pageHeight - 80 - 40);
      expect(
        layout.contentLeft + layout.contentWidth,
        setup.pageWidth - setup.marginInsets.right,
      );
      expect(layout.dataWidthCapacity(2), layout.contentWidth / 2 - 36);
    });

    test('Fit scaling responds to orientation and tighter margins', () {
      final worksheet = worksheetWithBounds(5, 12);
      final portrait = PageSetupModel(
        paperSize: PaperSize.a4,
        fitToWidthPages: 1,
      );
      final landscape = PageSetupModel(
        paperSize: PaperSize.a4,
        orientation: PageOrientation.landscape,
        fitToWidthPages: 1,
      );
      final narrowMargins = PageSetupModel(
        paperSize: PaperSize.a4,
        fitToWidthPages: 1,
        margins: PageMarginsPreset.custom,
        customMargins: const PageMargins(
          top: 72,
          bottom: 72,
          left: 120,
          right: 120,
        ),
      );

      expect(
        landscape.calculatePages(worksheet).single.scale,
        greaterThan(portrait.calculatePages(worksheet).single.scale),
      );
      expect(
        narrowMargins.calculatePages(worksheet).single.scale,
        lessThan(portrait.calculatePages(worksheet).single.scale),
      );
    });

    test('Manual percentage scale is applied to rendered page slices', () {
      final worksheet = worksheetWithBounds(5, 4);
      final setup = PageSetupModel();
      setup.setManualScale(150);

      final pages = setup.calculatePages(worksheet);

      expect(pages, hasLength(1));
      expect(pages.single.scale, 1.5);
      expect(setup.fitToWidthPages, 0);
      expect(setup.fitToHeightPages, 0);
    });

    test('Custom margins validate and change printable dimensions', () {
      final setup = PageSetupModel();
      final defaultWidth = setup.printableWidth;
      setup.setCustomMargins(
        const PageMargins(top: 30, bottom: 40, left: 100, right: 100),
      );

      expect(setup.margins, PageMarginsPreset.custom);
      expect(setup.printableWidth, setup.pageWidth - 200);
      expect(setup.printableWidth, lessThan(defaultWidth));
      expect(
        () => setup.setCustomMargins(
          PageMargins(left: setup.pageWidth, right: 1),
        ),
        throwsArgumentError,
      );
      expect(() => setup.setManualScale(401), throwsRangeError);
    });

    test(
      'Data integrity: Page calculation does NOT mutate worksheet or cells',
      () {
        final sheet = state.activeWorksheet;
        final coord = const CellCoordinate(0, 0);
        sheet.setCell(
          Cell.fromInput(
            coord,
            '=SUM(1,2,3)',
            style: const CellStyle(isBold: true),
          ),
        );

        final initialPopulatedCount = sheet.populatedCells.length;
        final initialInput = sheet.getCell(coord)?.rawInput;
        final initialStyle = sheet.getCell(coord)?.style;

        final setup = PageSetupModel();
        setup.calculatePages(sheet);

        expect(sheet.populatedCells.length, initialPopulatedCount);
        expect(sheet.getCell(coord)?.rawInput, initialInput);
        expect(sheet.getCell(coord)?.style, initialStyle);
      },
    );

    test('Serialization and deserialization of PageSetupModel', () {
      final setup = PageSetupModel(
        paperSize: PaperSize.a4,
        orientation: PageOrientation.landscape,
        margins: PageMarginsPreset.custom,
        customMargins: const PageMargins(
          top: 31,
          bottom: 37,
          left: 41,
          right: 43,
        ),
        fitToWidthPages: 2,
        fitToHeightPages: 3,
        scalePercent: 125,
        manualScale: true,
        showGridlines: false,
        showHeadings: false,
        printArea: CellRange.fromBounds(
          topRow: 2,
          bottomRow: 8,
          leftCol: 2,
          rightCol: 6,
        ),
      );

      final json = setup.toJson();
      final restored = PageSetupModel.fromJson(json);

      expect(restored.paperSize, PaperSize.a4);
      expect(restored.orientation, PageOrientation.landscape);
      expect(restored.margins, PageMarginsPreset.custom);
      expect(restored.marginInsets.left, 41);
      expect(restored.marginInsets.top, 31);
      expect(restored.fitToWidthPages, 2);
      expect(restored.fitToHeightPages, 3);
      expect(restored.scalePercent, 125);
      expect(restored.manualScale, isTrue);
      expect(restored.showGridlines, isFalse);
      expect(restored.showHeadings, isFalse);
      expect(restored.printArea?.a1, 'C3:G9');
    });
  });
}
