import '../domain.dart';

/// Parameters for numerical Goal Seek inverse analysis.
class GoalSeekParams {
  final Worksheet worksheet;
  final CellCoordinate setCell;
  final double targetValue;
  final CellCoordinate changingCell;
  final FormulaEngine engine;
  final Workbook? workbook;
  final int maxIterations;
  final double tolerance;

  const GoalSeekParams({
    required this.worksheet,
    required this.setCell,
    required this.targetValue,
    required this.changingCell,
    required this.engine,
    this.workbook,
    this.maxIterations = 100,
    this.tolerance = 0.001,
  });
}

/// The result of a Goal Seek numerical solution attempt.
class GoalSeekResult {
  final bool success;
  final double? solution;
  final double? finalTargetValue;
  final int iterations;
  final String message;

  const GoalSeekResult({
    required this.success,
    this.solution,
    this.finalTargetValue,
    required this.iterations,
    required this.message,
  });
}

/// Numerical solver finding input values for a designated target formula cell
/// using the Secant method with adaptive step dampening.
class GoalSeekSolver {
  const GoalSeekSolver();

  /// Solves for the changing cell value that drives the formula in [setCell] to [targetValue].
  GoalSeekResult solve(GoalSeekParams params) {
    final sheet = params.worksheet;
    final engine = params.engine;
    final wb = params.workbook;

    // 1. Validation checks matching Excel behavior
    if (params.setCell == params.changingCell) {
      return const GoalSeekResult(
        success: false,
        iterations: 0,
        message: 'Set cell and changing cell cannot be the same cell.',
      );
    }

    final changingCellModel = sheet.getCell(params.changingCell);
    if (changingCellModel != null && changingCellModel.isFormula) {
      return const GoalSeekResult(
        success: false,
        iterations: 0,
        message: 'Cell must contain a value. Changing cell cannot contain a formula.',
      );
    }

    final initialInput = changingCellModel?.rawInput ?? '0';

    // Helper to evaluate f(x) = SetCellComputedValue - TargetValue
    double? evaluateDiff(double candidate) {
      engine.setCellInput(
        sheet,
        params.changingCell,
        candidate.toString(),
        workbook: wb,
      );

      final cell = sheet.getCell(params.setCell);
      if (cell == null) return null;
      final val = cell.computedValue;
      if (val is NumberCellValue) {
        if (val.value.isNaN || val.value.isInfinite) return null;
        return val.value - params.targetValue;
      }
      return null;
    }

    // Initial state
    final initialNum = double.tryParse(initialInput) ?? 0.0;
    double x0 = initialNum;
    double? f0 = evaluateDiff(x0);

    if (f0 == null) {
      // Restore initial input
      engine.setCellInput(
        sheet,
        params.changingCell,
        initialInput,
        workbook: wb,
      );
      return const GoalSeekResult(
        success: false,
        iterations: 0,
        message: 'Set cell must refer to a valid numerical formula.',
      );
    }

    if (f0.abs() <= params.tolerance) {
      return GoalSeekResult(
        success: true,
        solution: x0,
        finalTargetValue: params.targetValue + f0,
        iterations: 0,
        message:
            'Goal Seeking with Cell ${params.setCell.a1} found a solution.',
      );
    }

    // Second point x1
    double x1 = (x0.abs() > 0.0001) ? x0 * 1.1 : 1.0;
    if ((x1 - x0).abs() < 0.0001) {
      x1 = x0 + 1.0;
    }

    double? f1 = evaluateDiff(x1);
    if (f1 == null) {
      x1 = x0 - 1.0;
      f1 = evaluateDiff(x1);
    }

    if (f1 != null && f1.abs() <= params.tolerance) {
      return GoalSeekResult(
        success: true,
        solution: x1,
        finalTargetValue: params.targetValue + f1,
        iterations: 1,
        message:
            'Goal Seeking with Cell ${params.setCell.a1} found a solution.',
      );
    }

    double bestX = x0;
    double bestF = f0.abs();

    // Secant Iterations
    int iter = 2;
    while (iter <= params.maxIterations) {
      if (f1 == null || f0 == null) break;

      final df = f1 - f0;
      double xNext;

      if (df.abs() < 1e-12) {
        // Flat derivative - perturb
        xNext = x1 + 0.5 * (1.0 + x1.abs());
      } else {
        xNext = x1 - f1 * ((x1 - x0) / df);
      }

      // Safeguard against extreme divergence
      if (xNext.isNaN || xNext.isInfinite) {
        xNext = (x0 + x1) / 2.0;
      }

      final fNext = evaluateDiff(xNext);

      if (fNext != null) {
        if (fNext.abs() < bestF) {
          bestF = fNext.abs();
          bestX = xNext;
        }

        if (fNext.abs() <= params.tolerance) {
          // Normalize clean integers if practically exact
          double cleanSolution = xNext;
          if ((cleanSolution - cleanSolution.roundToDouble()).abs() < 1e-7) {
            cleanSolution = cleanSolution.roundToDouble();
          }

          engine.setCellInput(
            sheet,
            params.changingCell,
            cleanSolution.toString(),
            workbook: wb,
          );

          return GoalSeekResult(
            success: true,
            solution: cleanSolution,
            finalTargetValue: params.targetValue + fNext,
            iterations: iter,
            message:
                'Goal Seeking with Cell ${params.setCell.a1} found a solution.',
          );
        }

        x0 = x1;
        f0 = f1;
        x1 = xNext;
        f1 = fNext;
      } else {
        // Dampened step if evaluation failed
        xNext = (x0 + x1) / 2.0;
        final fDamped = evaluateDiff(xNext);
        if (fDamped != null) {
          x1 = xNext;
          f1 = fDamped;
        } else {
          break;
        }
      }

      iter++;
    }

    // Check if best found candidate was close enough
    if (bestF <= params.tolerance * 5) {
      engine.setCellInput(
        sheet,
        params.changingCell,
        bestX.toString(),
        workbook: wb,
      );
      return GoalSeekResult(
        success: true,
        solution: bestX,
        finalTargetValue: params.targetValue + bestF,
        iterations: iter,
        message:
            'Goal Seeking with Cell ${params.setCell.a1} found an approximate solution.',
      );
    }

    // Failed to converge within tolerance: revert to original
    engine.setCellInput(sheet, params.changingCell, initialInput, workbook: wb);
    return const GoalSeekResult(
      success: false,
      iterations: 100,
      message: 'Goal Seek may not have found a solution.',
    );
  }
}
