import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('Merge Operations Unit Tests', () {
    late WorkbookState state;
    late Worksheet sheet;

    setUp(() {
      state = WorkbookState();
      sheet = state.activeWorksheet;
    });

    test('Merge & Center: merges A1:G1, centers text, clears non-anchor data, and toggles', () {
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Title Header'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'Discarded 1'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 2), 'Discarded 2'));

      final range = CellRange.fromA1('A1:G1');
      state.selectRange(range);
      expect(state.isSelectionMerged, isFalse);

      state.mergeAndCenterSelection();

      // Verified merged range exists
      expect(sheet.mergedRanges.length, 1);
      expect(sheet.mergedRanges.first, range);
      expect(state.isSelectionMerged, isTrue);

      // Top-left anchor preserves value and has center alignment
      final anchor = sheet.getCell(const CellCoordinate(0, 0));
      expect(anchor, isNotNull);
      expect(anchor!.formattedText, 'Title Header');
      expect(anchor.style.horizontalAlignment, CellHorizontalAlignment.center);

      // Non-anchor cells are cleared from worksheet
      expect(sheet.getCell(const CellCoordinate(0, 1)), isNull);
      expect(sheet.getCell(const CellCoordinate(0, 2)), isNull);

      // Clicking Merge & Center again unmerges
      state.mergeAndCenterSelection();
      expect(sheet.mergedRanges.isEmpty, isTrue);
      expect(state.isSelectionMerged, isFalse);
    });

    test('Merge Across: merges each row in selection horizontally into separate merged ranges', () {
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Row 1'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'Row 2'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(2, 0), 'Row 3'));

      final range = CellRange.fromA1('A1:D3');
      state.selectRange(range);

      state.mergeAcrossSelection();

      expect(sheet.mergedRanges.length, 3);
      expect(sheet.mergedRanges[0], CellRange.fromA1('A1:D1'));
      expect(sheet.mergedRanges[1], CellRange.fromA1('A2:D2'));
      expect(sheet.mergedRanges[2], CellRange.fromA1('A3:D3'));

      // Single undo restores all 3 rows
      state.undo();
      expect(sheet.mergedRanges.isEmpty, isTrue);

      // Redo restores all 3 merged ranges
      state.redo();
      expect(sheet.mergedRanges.length, 3);
    });

    test('Merge Cells: merges range without altering existing alignment', () {
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Left Aligned'));
      final anchorBefore = sheet.getCell(const CellCoordinate(0, 0))!;
      expect(
        anchorBefore.style.horizontalAlignment,
        CellHorizontalAlignment.general,
      );

      final range = CellRange.fromA1('A1:C2');
      state.selectRange(range);
      state.mergeCellsSelection();

      expect(sheet.mergedRanges.length, 1);
      expect(sheet.mergedRanges.first, range);

      final anchorAfter = sheet.getCell(const CellCoordinate(0, 0))!;
      expect(
        anchorAfter.style.horizontalAlignment,
        CellHorizontalAlignment.general,
      );
    });

    test(
      'Unmerge Cells: unmerges intersecting merged ranges and can be undone',
      () {
        final range = CellRange.fromA1('B2:E4');
        state.selectRange(range);
        state.mergeCellsSelection();
        expect(sheet.mergedRanges.length, 1);

        // Select intersecting cell C3 and unmerge
        state.selectCell(const CellCoordinate(2, 2));
        state.unmergeSelection();
        expect(sheet.mergedRanges.isEmpty, isTrue);

        // Undo restores the merged range
        state.undo();
        expect(sheet.mergedRanges.length, 1);
        expect(sheet.mergedRanges.first, range);
      },
    );

    test('selectCell on non-anchor coordinate selects the entire merged range and anchors at top-left', () {
      final range = CellRange.fromA1('A1:G1');
      state.selectRange(range);
      state.mergeAndCenterSelection();

      // Click on D1 (col 3, row 0)
      state.selectCell(const CellCoordinate(0, 3));

      expect(state.selection.primaryCell, const CellCoordinate(0, 0));
      expect(state.selection.activeRange, range);
      expect(state.isSelectionMerged, isTrue);
    });

    test('extendSelection across merged range snaps to encompass the entire merged range', () {
      final range = CellRange.fromA1('B2:D4');
      state.selectRange(range);
      state.mergeCellsSelection();

      // Drag select from A1 to C3
      state.selectCell(const CellCoordinate(0, 0));
      state.extendSelection(const CellCoordinate(2, 2));

      // Must expand to include the entire B2:D4 merged range
      final active = state.selection.activeRange;
      expect(active.leftCol, 0); // includes col A
      expect(active.rightCol, 3); // includes col D
      expect(active.topRow, 0); // includes row 0
      expect(active.bottomRow, 3); // includes row 3
    });
  });
}
