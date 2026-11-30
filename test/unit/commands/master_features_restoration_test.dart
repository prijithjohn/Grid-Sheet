import 'package:flutter_test/flutter_test.dart';

import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('Master Features Restoration Unit Tests', () {
    late WorkbookState state;

    setUp(() {
      state = WorkbookState();
    });

    test(
      'Borders formatting: FormatRangeBordersCommand applies perimeter borders',
      () {
        final sheet = state.activeWorksheet;
        // Populate 3x3 block B2:D4 (rows 1..3, cols 1..3)
        for (int r = 1; r <= 3; r++) {
          for (int c = 1; c <= 3; c++) {
            sheet.setCell(Cell.fromInput(CellCoordinate(r, c), 'Cell $r,$c'));
          }
        }

        state.selectRange(
          CellRange(const CellCoordinate(1, 1), const CellCoordinate(3, 3)),
        );

        const thick = CellBorderSide(
          style: CellBorderStyle.thick,
          color: 0xFF107C41,
        );

        // Apply outside borders only
        state.applyBordersToSelection(
          top: thick,
          bottom: thick,
          left: thick,
          right: thick,
          isOutsideOnly: true,
        );

        // Check top-left cell B2 (1, 1): should have top and left thick borders, but none on bottom or right
        final b2 = sheet.getCell(const CellCoordinate(1, 1));
        expect(b2?.style.borders.top.style, equals(CellBorderStyle.thick));
        expect(b2?.style.borders.left.style, equals(CellBorderStyle.thick));
        expect(b2?.style.borders.bottom.style, equals(CellBorderStyle.none));
        expect(b2?.style.borders.right.style, equals(CellBorderStyle.none));

        // Check center cell C3 (2, 2): should have no outside borders
        final c3 = sheet.getCell(const CellCoordinate(2, 2));
        expect(c3?.style.borders.top.style, equals(CellBorderStyle.none));
        expect(c3?.style.borders.bottom.style, equals(CellBorderStyle.none));
        expect(c3?.style.borders.left.style, equals(CellBorderStyle.none));
        expect(c3?.style.borders.right.style, equals(CellBorderStyle.none));

        // Check bottom-right cell D4 (3, 3): should have bottom and right thick borders
        final d4 = sheet.getCell(const CellCoordinate(3, 3));
        expect(d4?.style.borders.bottom.style, equals(CellBorderStyle.thick));
        expect(d4?.style.borders.right.style, equals(CellBorderStyle.thick));
        expect(d4?.style.borders.top.style, equals(CellBorderStyle.none));
        expect(d4?.style.borders.left.style, equals(CellBorderStyle.none));

        // Test Undo
        state.undo();
        final b2Undone = sheet.getCell(const CellCoordinate(1, 1));
        expect(b2Undone?.style.borders.top.style, equals(CellBorderStyle.none));

        // Test Redo
        state.redo();
        final b2Redone = sheet.getCell(const CellCoordinate(1, 1));
        expect(
          b2Redone?.style.borders.top.style,
          equals(CellBorderStyle.thick),
        );
      },
    );

    test('Directional Row and Column insertion and deletion with undo/redo', () {
      final sheet = state.activeWorksheet;
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'A1'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'A2'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'B1'));

      // Select row 1 (A2)
      state.selectCell(const CellCoordinate(1, 0));

      // Insert Row Above -> new empty row at index 1, old A2 pushed to index 2
      state.insertRowsAbove();
      expect(sheet.getCell(const CellCoordinate(1, 0)), isNull);
      expect(
        sheet.getCell(const CellCoordinate(2, 0))?.formattedText,
        equals('A2'),
      );

      // Undo row insertion
      state.undo();
      expect(
        sheet.getCell(const CellCoordinate(1, 0))?.formattedText,
        equals('A2'),
      );

      // Select col 1 (B1)
      state.selectCell(const CellCoordinate(0, 1));

      // Insert Column Left -> new empty column at col 1, old B1 becomes C1 (col 2)
      state.insertColumnsLeft();
      expect(sheet.getCell(const CellCoordinate(0, 1)), isNull);
      expect(
        sheet.getCell(const CellCoordinate(0, 2))?.formattedText,
        equals('B1'),
      );

      // Undo column insertion
      state.undo();
      expect(
        sheet.getCell(const CellCoordinate(0, 1))?.formattedText,
        equals('B1'),
      );
    });

    test('Fill Series Right: days, months, and step numbers', () {
      final sheet = state.activeWorksheet;

      // Test Days of week
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Monday'));
      final dayMap = FillPatternHelper.computeFillRight(
        worksheet: sheet,
        row: 0,
        leftCol: 0,
        rightCol: 3,
      );
      expect(dayMap[const CellCoordinate(0, 1)], equals('Tuesday'));
      expect(dayMap[const CellCoordinate(0, 2)], equals('Wednesday'));
      expect(dayMap[const CellCoordinate(0, 3)], equals('Thursday'));

      // Test Months
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'Jan'));
      final monthMap = FillPatternHelper.computeFillRight(
        worksheet: sheet,
        row: 1,
        leftCol: 0,
        rightCol: 2,
      );
      expect(monthMap[const CellCoordinate(1, 1)], equals('Feb'));
      expect(monthMap[const CellCoordinate(1, 2)], equals('Mar'));

      // Test Numbers with 2-cell pattern step
      sheet.setCell(Cell.fromInput(const CellCoordinate(2, 0), '10'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(2, 1), '20'));
      final numMap = FillPatternHelper.computeFillRight(
        worksheet: sheet,
        row: 2,
        leftCol: 0,
        rightCol: 4,
      );
      expect(numMap[const CellCoordinate(2, 2)], equals('30'));
      expect(numMap[const CellCoordinate(2, 3)], equals('40'));
      expect(numMap[const CellCoordinate(2, 4)], equals('50'));
    });

    test('Find/Replace Match visual highlighting state in WorkbookState', () {
      expect(state.findMatches, isEmpty);
      expect(state.currentFindMatch, isNull);

      final match1 = const CellCoordinate(1, 1);
      final match2 = const CellCoordinate(3, 4);

      state.setFindMatches([match1, match2]);
      expect(state.findMatches.length, equals(2));
      expect(state.currentFindMatch, equals(match1));
      expect(state.selection.primaryCell, equals(match1));

      // Select next match index
      state.selectFindMatchIndex(1);
      expect(state.currentFindMatch, equals(match2));
      expect(state.selection.primaryCell, equals(match2));

      // Clear find matches
      state.clearFindMatches();
      expect(state.findMatches, isEmpty);
      expect(state.currentFindMatch, isNull);
    });

    test('Protection state locking/unlocking across WorkbookState', () {
      expect(state.isCurrentSheetProtected, isFalse);
      expect(state.isWorkbookProtected, isFalse);

      state.protectSheet(password: 'secret');
      expect(state.isCurrentSheetProtected, isTrue);

      state.unprotectSheet(password: 'secret');
      expect(state.isCurrentSheetProtected, isFalse);

      state.protectWorkbook(password: 'admin');
      expect(state.isWorkbookProtected, isTrue);

      state.unprotectWorkbook(password: 'admin');
      expect(state.isWorkbookProtected, isFalse);
    });
  });
}
