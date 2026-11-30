import '../../domain/domain.dart';
import 'command.dart';

/// Reversible command that applies Flash Fill generated values across multiple cells.
class FlashFillCommand extends Command {
  final Worksheet worksheet;
  final Map<CellCoordinate, String> generatedValues;
  final FormulaEngine engine;
  final Workbook? workbook;
  final String ruleDescription;

  final Map<CellCoordinate, Cell?> _previousCells = {};
  bool _executedOnce = false;

  FlashFillCommand({
    required this.worksheet,
    required this.generatedValues,
    required this.engine,
    this.workbook,
    this.ruleDescription = 'Flash Fill',
  });

  @override
  String get description =>
      'Flash Fill (${generatedValues.length} cells: $ruleDescription)';

  @override
  void execute() {
    if (!_executedOnce) {
      for (final coord in generatedValues.keys) {
        _previousCells[coord] = worksheet.getCell(coord);
      }
      _executedOnce = true;
    }

    for (final entry in generatedValues.entries) {
      engine.setCellInput(
        worksheet,
        entry.key,
        entry.value,
        workbook: workbook,
      );
    }
  }

  @override
  void undo() {
    for (final entry in generatedValues.entries) {
      final prev = _previousCells[entry.key];
      if (prev != null) {
        worksheet.setCell(prev);
        if (prev.isFormula) {
          engine.setCellInput(
            worksheet,
            entry.key,
            prev.rawInput,
            workbook: workbook,
          );
        } else {
          engine.recalculateDependents(worksheet, [
            entry.key,
          ], workbook: workbook);
        }
      } else {
        engine.removeCell(worksheet, entry.key, workbook: workbook);
      }
    }
  }
}
