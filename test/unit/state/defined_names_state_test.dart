import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/state.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('WorkbookState defined names', () {
    late WorkbookState state;

    setUp(() {
      state = WorkbookState();
    });

    test('creating a name rebuilds formula dependencies and recalculates', () {
      state.editCellAt(const CellCoordinate(0, 0), '12');
      state.editCellAt(const CellCoordinate(0, 1), '=SUM(Amount)');
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(0, 1))
            ?.computedValue,
        const ErrorCellValue(CellError.name),
      );

      state.defineName(name: 'Amount', range: CellRange.fromA1('A1'));
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(0, 1))
            ?.computedValue,
        const NumberCellValue(12),
      );

      state.editCellAt(const CellCoordinate(0, 0), '19');
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(0, 1))
            ?.computedValue,
        const NumberCellValue(19),
      );
    });

    test('inserts a defined name into the formula edit buffer', () {
      state.defineName(name: 'TaxRate', range: CellRange.fromA1('A1'));
      state.selectCell(const CellCoordinate(0, 1));

      state.insertDefinedName('TaxRate');

      expect(state.isEditing, isTrue);
      expect(state.editingText, '=TaxRate');
      expect(state.cursorOffset, '=TaxRate'.length);
    });

    test('creates names from selected column labels', () {
      state.editCellAt(const CellCoordinate(0, 0), 'Revenue');
      state.editCellAt(const CellCoordinate(1, 0), '100');
      state.editCellAt(const CellCoordinate(0, 1), 'Cost');
      state.editCellAt(const CellCoordinate(1, 1), '35');
      state.selectRange(CellRange.fromA1('A1:B2'));

      final created = state.createNamesFromSelection(fromTopRow: true);

      expect(created, ['Revenue', 'Cost']);
      expect(state.workbook.getDefinedName('Revenue')?.range.a1, 'A2');
      expect(state.workbook.getDefinedName('Cost')?.range.a1, 'B2');
      expect(state.isDirty, isTrue);
    });

    test('formula tracing returns precedents and dependents', () {
      state.editCellAt(const CellCoordinate(0, 0), '4');
      state.editCellAt(const CellCoordinate(0, 1), '=A1*2');

      state.selectCell(const CellCoordinate(0, 1));
      state.tracePrecedents();
      expect(state.formulaTraceCoordinates, [const CellCoordinate(0, 0)]);
      expect(state.traceTowardsSelection, isTrue);

      state.selectCell(const CellCoordinate(0, 0));
      state.traceDependents();
      expect(state.formulaTraceCoordinates, [const CellCoordinate(0, 1)]);
      expect(state.traceTowardsSelection, isFalse);
    });

    test('Show Formulas state and formula evaluation use worksheet data', () {
      state.editCellAt(const CellCoordinate(0, 0), '=1+2');
      state.setShowFormulas(true);

      expect(state.activeWorksheet.showFormulas, isTrue);
      expect(state.evaluateActiveFormula(), const NumberCellValue(3));
    });

    test('Error Checking finds and selects the next formula error', () {
      state.editCellAt(const CellCoordinate(0, 0), '=1/0');

      expect(state.findNextFormulaError(), isTrue);
      expect(state.selection.primaryCell.a1, 'A1');
      expect(
        state.activeCell?.computedValue,
        const ErrorCellValue(CellError.divZero),
      );
    });

    test('rejects duplicate generated labels without partial changes', () {
      state.editCellAt(const CellCoordinate(0, 0), 'Value');
      state.editCellAt(const CellCoordinate(0, 1), 'Value');
      state.editCellAt(const CellCoordinate(1, 0), '1');
      state.editCellAt(const CellCoordinate(1, 1), '2');
      state.selectRange(CellRange.fromA1('A1:B2'));

      expect(
        () => state.createNamesFromSelection(fromTopRow: true),
        throwsArgumentError,
      );
      expect(state.workbook.definedNames, isEmpty);
    });
  });
}
