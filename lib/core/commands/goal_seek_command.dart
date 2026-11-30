import '../../domain/domain.dart';
import 'command.dart';

/// Reversible command that applies a Goal Seek solution to a designated changing cell.
class GoalSeekCommand extends Command {
  final Worksheet worksheet;
  final CellCoordinate changingCell;
  final String previousInput;
  final String solutionInput;
  final FormulaEngine engine;
  final Workbook? workbook;

  GoalSeekCommand({
    required this.worksheet,
    required this.changingCell,
    required this.previousInput,
    required this.solutionInput,
    required this.engine,
    this.workbook,
  });

  @override
  String get description => 'Goal Seek at ${changingCell.a1} to $solutionInput';

  @override
  void execute() {
    engine.setCellInput(
      worksheet,
      changingCell,
      solutionInput,
      workbook: workbook,
    );
  }

  @override
  void undo() {
    engine.setCellInput(
      worksheet,
      changingCell,
      previousInput,
      workbook: workbook,
    );
  }
}
