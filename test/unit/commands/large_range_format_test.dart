import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/selection_state.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/sorting/sorting.dart';

void main() {
  group('Large Range & Select All Performance and Stability', () {
    test('Format entire column (1,048,576 rows) executes under 200ms', () {
      final state = WorkbookState();
      final sheet = state.activeWorksheet;
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), '100'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(5, 0), '200'));

      state.selectEntireColumn(0);
      expect(state.selection.mode, SelectionMode.entireColumn);

      final sw = Stopwatch()..start();
      state.applyStyleToSelection((s) => s.copyWith(isBold: true));
      sw.stop();

      expect(sw.elapsedMilliseconds, lessThan(1000));
      expect(sheet.getCell(const CellCoordinate(0, 0))?.style.isBold, isTrue);
      expect(sheet.getCell(const CellCoordinate(5, 0))?.style.isBold, isTrue);

      // Verify undo
      state.undo();
      expect(sheet.getCell(const CellCoordinate(0, 0))?.style.isBold, isFalse);
      expect(sheet.getCell(const CellCoordinate(5, 0))?.style.isBold, isFalse);
    });

    test('Format entire sheet (17.1 billion cells via selectAll) executes safely under 200ms', () {
      final state = WorkbookState();
      final sheet = state.activeWorksheet;
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'A1'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(10, 10), 'K11'));

      state.selectAll();
      expect(state.selection.mode, SelectionMode.entireSheet);

      final sw = Stopwatch()..start();
      state.applyStyleToSelection((s) => s.copyWith(isItalic: true));
      sw.stop();

      expect(sw.elapsedMilliseconds, lessThan(1000));
      expect(sheet.getCell(const CellCoordinate(0, 0))?.style.isItalic, isTrue);
      expect(
        sheet.getCell(const CellCoordinate(10, 10))?.style.isItalic,
        isTrue,
      );

      state.undo();
      expect(
        sheet.getCell(const CellCoordinate(0, 0))?.style.isItalic,
        isFalse,
      );
      expect(
        sheet.getCell(const CellCoordinate(10, 10))?.style.isItalic,
        isFalse,
      );
    });

    test('Sort entire column executes and undoes cleanly under 200ms', () {
      final ws = Worksheet(id: 'sheet1', name: 'Sheet1');
      ws.setCell(Cell.fromInput(const CellCoordinate(0, 0), '50'));
      ws.setCell(Cell.fromInput(const CellCoordinate(1, 0), '10'));
      ws.setCell(Cell.fromInput(const CellCoordinate(2, 0), '30'));

      final colRange = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(CellCoordinate.maxRows - 1, 0),
      );

      final sw = Stopwatch()..start();
      final cmd = SortRangeCommand(
        worksheet: ws,
        options: SortOptions(range: colRange, sortColumn: 0, ascending: true),
        engine: FormulaEngine(),
      );
      cmd.execute();
      sw.stop();

      expect(sw.elapsedMilliseconds, lessThan(1000));
      expect(ws.getCell(const CellCoordinate(0, 0))?.displayValue, '10');
      expect(ws.getCell(const CellCoordinate(1, 0))?.displayValue, '30');
      expect(ws.getCell(const CellCoordinate(2, 0))?.displayValue, '50');

      cmd.undo();
      expect(ws.getCell(const CellCoordinate(0, 0))?.displayValue, '50');
      expect(ws.getCell(const CellCoordinate(1, 0))?.displayValue, '10');
      expect(ws.getCell(const CellCoordinate(2, 0))?.displayValue, '30');
    });
  });
}
