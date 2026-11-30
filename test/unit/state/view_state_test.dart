import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('Worksheet view state', () {
    test('view visibility settings update without entering cell history', () {
      final state = WorkbookState(initialWorkbook: Workbook.createDefault());

      state.updateViewOptions(
        gridlines: false,
        headings: false,
        formulaBar: false,
      );

      expect(state.activeWorksheet.showGridlines, isFalse);
      expect(state.activeWorksheet.showHeadings, isFalse);
      expect(state.activeWorksheet.showFormulaBar, isFalse);
      expect(state.canUndo, isFalse);
      expect(state.isDirty, isTrue);
    });

    test('zoom is clamped and independent of cell dimensions', () {
      final state = WorkbookState(initialWorkbook: Workbook.createDefault());
      final originalWidth = state.activeWorksheet.getColumnWidth(0);

      state.setZoomFactor(5);
      expect(state.activeWorksheet.zoomFactor, Worksheet.maxZoomFactor);
      expect(state.activeWorksheet.getColumnWidth(0), originalWidth);

      state.setZoomFactor(0.1);
      expect(state.activeWorksheet.zoomFactor, Worksheet.minZoomFactor);
      expect(state.canUndo, isFalse);
    });

    test('Zoom to Selection fits non-uniform selected dimensions', () {
      final state = WorkbookState(initialWorkbook: Workbook.createDefault());
      final worksheet = state.activeWorksheet;
      worksheet.setColumnWidth(2, 120);
      worksheet.setColumnWidth(3, 80);
      worksheet.setRowHeight(2, 30);
      worksheet.setRowHeight(3, 50);
      state.selectRange(CellRange.fromA1('C3:D4'));
      state.updateGridViewportSize(width: 190, height: 75);

      state.zoomToSelection();

      expect(worksheet.zoomFactor, closeTo(0.9, 0.0001));
    });

    test('freeze changes are saved view state, not cell undo commands', () {
      final state = WorkbookState(initialWorkbook: Workbook.createDefault());

      state.setFreezePanes(rows: 3, cols: 2);

      expect(state.activeWorksheet.frozenRows, 3);
      expect(state.activeWorksheet.frozenCols, 2);
      expect(state.isDirty, isTrue);
      expect(state.canUndo, isFalse);

      state.unfreezePanes();
      expect(state.activeWorksheet.frozenRows, 0);
      expect(state.activeWorksheet.frozenCols, 0);
    });
  });
}
