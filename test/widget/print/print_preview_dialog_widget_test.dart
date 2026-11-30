import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/features/print/dialogs/print_preview_dialog.dart';
import 'package:grid_sheet/features/print/painters/print_page_painter.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('PrintPreviewDialog Widget Tests', () {
    late WorkbookState state;

    setUp(() {
      state = WorkbookState();
    });

    testWidgets(
      'Renders Print Preview dialog with header, sidebar, canvas, and controls',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => PrintPreviewDialog.show(context, state),
                  child: const Text('Open Print Preview'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Print Preview'));
        await tester.pumpAndSettle();

        expect(find.text('Print Preview — Sheet1'), findsOneWidget);
        expect(find.text('Print Document'), findsOneWidget);
        expect(find.text('Paper Size:'), findsOneWidget);
        expect(find.text('Orientation:'), findsOneWidget);
        expect(find.text('Margins:'), findsOneWidget);
        expect(find.text('Scale to Fit:'), findsOneWidget);
        expect(find.text('Print Gridlines'), findsOneWidget);
        expect(find.text('Print Row & Column Headings'), findsOneWidget);
        expect(find.textContaining('Page 1 of'), findsOneWidget);
        expect(find.text('Close Preview'), findsOneWidget);
      },
    );

    testWidgets('Preview paints worksheet content on the print page', (
      tester,
    ) async {
      state.activeWorksheet.setCell(
        Cell.fromInput(const CellCoordinate(0, 0), 'Preview content'),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => PrintPreviewDialog.show(context, state),
                child: const Text('Open Print Preview'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Print Preview'));
      await tester.pumpAndSettle();

      final pagePaint = tester.widget<CustomPaint>(
        find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint && widget.painter is PrintPagePainter,
        ),
      );
      final painter = pagePaint.painter! as PrintPagePainter;
      expect(
        painter.worksheet.getCell(const CellCoordinate(0, 0))?.formattedText,
        'Preview content',
      );
      expect(painter.slice.range.contains(const CellCoordinate(0, 0)), isTrue);
    });

    testWidgets('Preview navigation advances across calculated print pages', (
      tester,
    ) async {
      state.activeWorksheet.setCell(
        Cell.fromInput(const CellCoordinate(99, 14), 'last cell'),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => PrintPreviewDialog.show(context, state),
                child: const Text('Open Print Preview'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Print Preview'));
      await tester.pumpAndSettle();

      expect(find.text('Page 1 of 6'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Page 2 of 6'), findsOneWidget);
      final pagePaint = tester.widget<CustomPaint>(
        find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint && widget.painter is PrintPagePainter,
        ),
      );
      expect((pagePaint.painter! as PrintPagePainter).slice.pageIndex, 1);
    });

    testWidgets('Print action invokes the platform print workflow', (
      tester,
    ) async {
      var printCalled = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => PrintPreviewDialog(
                    state: state,
                    onPrint: (worksheet, setup) async {
                      printCalled = true;
                      expect(worksheet, same(state.activeWorksheet));
                      expect(setup.calculatePages(worksheet), isNotEmpty);
                      return true;
                    },
                  ),
                ),
                child: const Text('Open Print Preview'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Print Preview'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Print Document'));
      await tester.pumpAndSettle();

      expect(printCalled, isTrue);
      expect(find.byType(PrintPreviewDialog), findsNothing);
    });

    testWidgets('Page setup controls update persisted worksheet settings', (
      tester,
    ) async {
      state.activeWorksheet.setCell(
        Cell.fromInput(const CellCoordinate(0, 0), 'A1'),
      );
      state.selectCell(const CellCoordinate(1, 1));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => PrintPreviewDialog.show(context, state),
                child: const Text('Open Print Preview'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Print Preview'));
      await tester.pumpAndSettle();

      PageSetupModel settings() => state.activeWorksheet.pageSetup;
      final printArea = find.byKey(const Key('print_area_selector'));
      await tester.ensureVisible(printArea);
      await tester.tap(printArea);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Selection (B2)'));
      await tester.pumpAndSettle();
      expect(settings().printArea?.a1, 'B2');
      await tester.tap(printArea);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Entire Active Sheet'));
      await tester.pumpAndSettle();
      expect(settings().printArea, isNull);

      final paperSize = find.byKey(const Key('paper_size'));
      await tester.ensureVisible(paperSize);
      await tester.tap(paperSize);
      await tester.pumpAndSettle();
      await tester.tap(find.text('A3 (297 x 420 mm)'));
      await tester.pumpAndSettle();
      expect(settings().paperSize, PaperSize.a3);

      final orientation = find.byKey(const Key('page_orientation'));
      await tester.ensureVisible(orientation);
      await tester.tap(orientation);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Landscape'));
      await tester.pumpAndSettle();
      expect(settings().orientation, PageOrientation.landscape);

      final margins = find.byKey(const Key('margin_preset'));
      await tester.ensureVisible(margins);
      await tester.tap(margins);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Custom'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('margin_top')), '30');
      await tester.tap(find.byKey(const Key('save_custom_margins')));
      await tester.pumpAndSettle();
      expect(settings().margins, PageMarginsPreset.custom);
      expect(settings().marginInsets.top, 30);

      await tester.ensureVisible(find.byKey(const Key('fit_to_width')));
      await tester.tap(find.byKey(const Key('fit_to_width')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1 page'));
      await tester.pumpAndSettle();
      expect(settings().fitToWidthPages, 1);
      expect(settings().manualScale, isFalse);

      var pagePaint = tester.widget<CustomPaint>(
        find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint && widget.painter is PrintPagePainter,
        ),
      );
      final initialPainter = pagePaint.painter! as PrintPagePainter;
      await tester.ensureVisible(find.text('Print Gridlines'));
      await tester.tap(find.text('Print Gridlines'));
      await tester.pumpAndSettle();
      expect(settings().showGridlines, isFalse);
      expect(state.activeWorksheet.showGridlines, isTrue);
      pagePaint = tester.widget<CustomPaint>(
        find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint && widget.painter is PrintPagePainter,
        ),
      );
      final gridlinesPainter = pagePaint.painter! as PrintPagePainter;
      expect(gridlinesPainter.setup.showGridlines, isFalse);
      expect(gridlinesPainter.shouldRepaint(initialPainter), isTrue);

      await tester.ensureVisible(find.text('Print Row & Column Headings'));
      await tester.tap(find.text('Print Row & Column Headings'));
      await tester.pumpAndSettle();
      expect(settings().showHeadings, isFalse);
      expect(state.activeWorksheet.showHeadings, isTrue);
      pagePaint = tester.widget<CustomPaint>(
        find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint && widget.painter is PrintPagePainter,
        ),
      );
      final updatedPainter = pagePaint.painter! as PrintPagePainter;
      expect(updatedPainter.setup.showHeadings, isFalse);
      expect(updatedPainter.shouldRepaint(gridlinesPainter), isTrue);
    });

    testWidgets(
      'Tapping Close Preview dismisses modal without modifying workbook',
      (tester) async {
        final initialSheetCount = state.sheets.length;
        final initialCellCount = state.activeWorksheet.populatedCells.length;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => PrintPreviewDialog.show(context, state),
                  child: const Text('Open Print Preview'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Print Preview'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Close Preview'));
        await tester.pumpAndSettle();

        expect(find.byType(PrintPreviewDialog), findsNothing);
        expect(state.sheets.length, initialSheetCount);
        expect(state.activeWorksheet.populatedCells.length, initialCellCount);
      },
    );
  });
}
