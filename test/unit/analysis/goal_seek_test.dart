import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/core/commands/commands.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('Feature 06: What-If Analysis — Goal Seek Solver Tests', () {
    const solver = GoalSeekSolver();
    late Workbook workbook;
    late Worksheet sheet;
    late FormulaEngine engine;

    setUp(() {
      engine = FormulaEngine();
      workbook = Workbook(id: 'wb1', title: 'Goal Seek Test');
      sheet = workbook.sheets[0];
    });

    test('Solves linear equation: f(x) = 2*x + 10 = 50 -> x = 20', () {
      // B1 = Changing cell (initial value 0)
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), '0'));
      // B2 = Formula =2*B1 + 10
      engine.setCellInput(
        sheet,
        const CellCoordinate(1, 1),
        '=2*B1+10',
        workbook: workbook,
      );

      expect(
        sheet.getCell(const CellCoordinate(1, 1))?.computedValue,
        const NumberCellValue(10),
      );

      final result = solver.solve(
        GoalSeekParams(
          worksheet: sheet,
          setCell: const CellCoordinate(1, 1), // B2
          targetValue: 50.0,
          changingCell: const CellCoordinate(0, 1), // B1
          engine: engine,
          workbook: workbook,
        ),
      );

      expect(result.success, isTrue);
      expect(result.solution, closeTo(20.0, 0.001));
      expect(
        sheet.getCell(const CellCoordinate(1, 1))?.computedValue,
        const NumberCellValue(50),
      );
    });

    test('Solves commercial revenue target: Units * Price = Target', () {
      // A1: Units (Changing, start at 10)
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), '10'));
      // B1: Price (Constant 25)
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), '25'));
      // C1: Total Revenue = A1 * B1
      engine.setCellInput(
        sheet,
        const CellCoordinate(0, 2),
        '=A1*B1',
        workbook: workbook,
      );

      expect(
        sheet.getCell(const CellCoordinate(0, 2))?.computedValue,
        const NumberCellValue(250),
      );

      // Goal Seek target: $5,000 revenue -> Units should be 200
      final result = solver.solve(
        GoalSeekParams(
          worksheet: sheet,
          setCell: const CellCoordinate(0, 2), // C1
          targetValue: 5000.0,
          changingCell: const CellCoordinate(0, 0), // A1
          engine: engine,
          workbook: workbook,
        ),
      );

      expect(result.success, isTrue);
      expect(result.solution, closeTo(200.0, 0.001));
    });

    test('Rejects changing cell if it contains a formula', () {
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), '=SUM(1, 2)'));
      engine.setCellInput(
        sheet,
        const CellCoordinate(0, 1),
        '=A1*2',
        workbook: workbook,
      );

      final result = solver.solve(
        GoalSeekParams(
          worksheet: sheet,
          setCell: const CellCoordinate(0, 1),
          targetValue: 100.0,
          changingCell: const CellCoordinate(0, 0), // Contains formula
          engine: engine,
          workbook: workbook,
        ),
      );

      expect(result.success, isFalse);
      expect(
        result.message,
        contains('Changing cell cannot contain a formula'),
      );
    });

    test('Rejects when set cell and changing cell are identical', () {
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), '10'));

      final result = solver.solve(
        GoalSeekParams(
          worksheet: sheet,
          setCell: const CellCoordinate(0, 0),
          targetValue: 100.0,
          changingCell: const CellCoordinate(0, 0),
          engine: engine,
          workbook: workbook,
        ),
      );

      expect(result.success, isFalse);
      expect(result.message, contains('cannot be the same'));
    });

    test('GoalSeekCommand executes and undos cleanly', () {
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), '50'));
      engine.setCellInput(
        sheet,
        const CellCoordinate(0, 1),
        '=A1*2',
        workbook: workbook,
      );

      final cmd = GoalSeekCommand(
        worksheet: sheet,
        changingCell: const CellCoordinate(0, 0),
        previousInput: '50',
        solutionInput: '150',
        engine: engine,
        workbook: workbook,
      );

      cmd.execute();
      expect(sheet.getCell(const CellCoordinate(0, 0))?.rawInput, '150');
      expect(
        sheet.getCell(const CellCoordinate(0, 1))?.computedValue,
        const NumberCellValue(300),
      );

      cmd.undo();
      expect(sheet.getCell(const CellCoordinate(0, 0))?.rawInput, '50');
      expect(
        sheet.getCell(const CellCoordinate(0, 1))?.computedValue,
        const NumberCellValue(100),
      );
    });
  });
}
