import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/data/serialization/workbook_serializer.dart';

void main() {
  test('manual mode defers dependent formula updates until recalculation', () {
    final state = WorkbookState();
    state.editCellAt(const CellCoordinate(0, 0), '1');
    state.editCellAt(const CellCoordinate(0, 1), '2');
    state.editCellAt(const CellCoordinate(0, 2), '=A1+B1');
    expect(
      state.activeWorksheet.getCell(const CellCoordinate(0, 2))!.computedValue,
      const NumberCellValue(3),
    );

    state.setCalculationMode(CalculationMode.manual);
    state.editCellAt(const CellCoordinate(0, 0), '10');
    expect(
      state.activeWorksheet.getCell(const CellCoordinate(0, 2))!.computedValue,
      const NumberCellValue(3),
    );

    state.recalculateSheet();
    expect(
      state.activeWorksheet.getCell(const CellCoordinate(0, 2))!.computedValue,
      const NumberCellValue(12),
    );
  });

  test(
    'calculation mode round-trips and older workbooks default to automatic',
    () {
      final serializer = const WorkbookSerializer();
      final workbook = Workbook.createDefault()
        ..calculationMode = CalculationMode.manual;

      final reopened = serializer.decode(serializer.encode(workbook));
      expect(reopened.calculationMode, CalculationMode.manual);

      final legacyJson = serializer.encode(Workbook.createDefault());
      final legacyWithoutMode = legacyJson.replaceAll(
        '"calculationMode":"automatic",',
        '',
      );
      expect(
        serializer.decode(legacyWithoutMode).calculationMode,
        CalculationMode.automatic,
      );
    },
  );
}
