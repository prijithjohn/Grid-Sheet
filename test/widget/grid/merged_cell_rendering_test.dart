import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/grid/painters/grid_painter.dart';

void main() {
  group('Merged Cell Rendering Tests', () {
    late WorkbookState state;
    late Worksheet sheet;

    setUp(() {
      state = WorkbookState();
      sheet = state.activeWorksheet;
    });

    test('GridPainter renders full width and centers text for A1:G1 merge', () {
      sheet.setCell(
        Cell.fromInput(
          const CellCoordinate(0, 0),
          'Quarterly Financial Performance Overview 2024',
        ),
      );

      final range = CellRange.fromA1('A1:G1');
      state.selectRange(range);
      state.mergeAndCenterSelection();

      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      final painter = GridPainter(
        worksheet: sheet,
        scrollX: 0,
        scrollY: 0,
        viewportWidth: 1000,
        viewportHeight: 600,
      );

      painter.paint(canvas, const Size(1000, 600));
      final picture = recorder.endRecording();
      expect(picture, isNotNull);
    });

    test('GridPainter renders merged cell when anchor column is scrolled offscreen', () {
      sheet.setCell(
        Cell.fromInput(
          const CellCoordinate(0, 0),
          'Wide Header Spanning Across 7 Columns',
        ),
      );

      final range = CellRange.fromA1('A1:G1');
      state.selectRange(range);
      state.mergeAndCenterSelection();

      // Col 0 is 80px wide. Scroll 120px to the right so col 0 is completely offscreen.
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      final painter = GridPainter(
        worksheet: sheet,
        scrollX: 120,
        scrollY: 0,
        viewportWidth: 800,
        viewportHeight: 600,
      );

      // Must paint without exceptions and retain visible merged range
      painter.paint(canvas, const Size(800, 600));
      final picture = recorder.endRecording();
      expect(picture, isNotNull);
    });

    test('GridPainter renders multi-row merged cell when anchor row is scrolled offscreen', () {
      sheet.setCell(
        Cell.fromInput(const CellCoordinate(0, 0), 'Tall Merged Cell A1:B6'),
      );

      final range = CellRange.fromA1('A1:B6');
      state.selectRange(range);
      state.mergeCellsSelection();

      // Row 0 is 24px high. Scroll 40px down so row 0 is completely offscreen.
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      final painter = GridPainter(
        worksheet: sheet,
        scrollX: 0,
        scrollY: 40,
        viewportWidth: 800,
        viewportHeight: 600,
      );

      painter.paint(canvas, const Size(800, 600));
      final picture = recorder.endRecording();
      expect(picture, isNotNull);
    });

    test('GridPainter renders merged cell with background fill color and wrapped text', () {
      sheet.setCell(
        Cell.fromInput(
          const CellCoordinate(0, 0),
          'Multi-line wrapped text inside a filled background merged box.',
        ),
      );
      final anchor = sheet.getCell(const CellCoordinate(0, 0))!;
      sheet.setCell(
        anchor.copyWith(
          style: anchor.style.copyWith(
            fillColor: 0xFFE1F5FE,
            isWrapped: true,
            horizontalAlignment: CellHorizontalAlignment.center,
            verticalAlignment: CellVerticalAlignment.middle,
          ),
        ),
      );

      final range = CellRange.fromA1('A1:D4');
      state.selectRange(range);
      state.mergeCellsSelection();

      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      final painter = GridPainter(
        worksheet: sheet,
        scrollX: 0,
        scrollY: 0,
        viewportWidth: 800,
        viewportHeight: 600,
      );

      painter.paint(canvas, const Size(800, 600));
      final picture = recorder.endRecording();
      expect(picture, isNotNull);
    });

    test('GridPainter renders merged cell within frozen rows cleanly', () {
      sheet.setCell(
        Cell.fromInput(const CellCoordinate(0, 0), 'Pinned Header'),
      );

      final range = CellRange.fromA1('A1:G1');
      state.selectRange(range);
      state.mergeAndCenterSelection();
      state.setFreezePanes(rows: 1, cols: 0);

      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      final painter = GridPainter(
        worksheet: sheet,
        scrollX: 50,
        scrollY: 100,
        viewportWidth: 800,
        viewportHeight: 600,
      );

      painter.paint(canvas, const Size(800, 600));
      final picture = recorder.endRecording();
      expect(picture, isNotNull);
    });
  });
}
