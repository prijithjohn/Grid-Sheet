import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/commands/goal_seek_command.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/domain.dart';

/// Interactive modal dialog for Excel-standard What-If Analysis Goal Seek.
class GoalSeekDialog extends StatefulWidget {
  final WorkbookState state;
  final GoalSeekSolver solver;

  const GoalSeekDialog({
    super.key,
    required this.state,
    this.solver = const GoalSeekSolver(),
  });

  static Future<void> show(BuildContext context, WorkbookState state) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => GoalSeekDialog(state: state),
    );
  }

  @override
  State<GoalSeekDialog> createState() => _GoalSeekDialogState();
}

class _GoalSeekDialogState extends State<GoalSeekDialog> {
  late final TextEditingController _setCellController;
  late final TextEditingController _targetValueController;
  late final TextEditingController _changingCellController;

  String? _errorMessage;
  bool _isSolving = false;
  GoalSeekResult? _statusResult;
  String? _previousChangingCellInput;
  CellCoordinate? _changingCoord;

  @override
  void initState() {
    super.initState();
    final primary = widget.state.selection.primaryCell;
    _setCellController = TextEditingController(text: primary.a1);
    _targetValueController = TextEditingController();
    _changingCellController = TextEditingController();
  }

  @override
  void dispose() {
    _setCellController.dispose();
    _targetValueController.dispose();
    _changingCellController.dispose();
    super.dispose();
  }

  void _handleSolve() {
    setState(() {
      _errorMessage = null;
    });

    final setA1 = _setCellController.text.trim().toUpperCase();
    final toValText = _targetValueController.text.trim();
    final changeA1 = _changingCellController.text.trim().toUpperCase();

    if (setA1.isEmpty || toValText.isEmpty || changeA1.isEmpty) {
      setState(() => _errorMessage = 'Please complete all three fields.');
      return;
    }

    final targetVal = double.tryParse(toValText);
    if (targetVal == null) {
      setState(() => _errorMessage = 'Target value must be a valid number.');
      return;
    }

    CellCoordinate setCoord;
    CellCoordinate changeCoord;
    try {
      setCoord = CellCoordinate.fromA1(setA1);
    } catch (_) {
      setState(() => _errorMessage = 'Invalid Set cell address "$setA1".');
      return;
    }

    try {
      changeCoord = CellCoordinate.fromA1(changeA1);
    } catch (_) {
      setState(
        () => _errorMessage = 'Invalid Changing cell address "$changeA1".',
      );
      return;
    }

    if (setCoord == changeCoord) {
      setState(
        () => _errorMessage = 'Set cell and changing cell cannot be the same.',
      );
      return;
    }

    final changingCellModel = widget.state.activeWorksheet.getCell(changeCoord);
    if (changingCellModel != null && changingCellModel.isFormula) {
      setState(
        () => _errorMessage =
            'Cell must contain a value. Changing cell cannot be a formula.',
      );
      return;
    }

    _changingCoord = changeCoord;
    _previousChangingCellInput = changingCellModel?.rawInput ?? '0';

    setState(() => _isSolving = true);

    final params = GoalSeekParams(
      worksheet: widget.state.activeWorksheet,
      setCell: setCoord,
      targetValue: targetVal,
      changingCell: changeCoord,
      engine: widget.state.formulaEngine,
      workbook: widget.state.workbook,
    );

    final result = widget.solver.solve(params);

    setState(() {
      _isSolving = false;
      _statusResult = result;
    });
  }

  void _commitSolution() {
    if (_statusResult != null &&
        _statusResult!.success &&
        _changingCoord != null &&
        _previousChangingCellInput != null &&
        _statusResult!.solution != null) {
      final cmd = GoalSeekCommand(
        worksheet: widget.state.activeWorksheet,
        changingCell: _changingCoord!,
        previousInput: _previousChangingCellInput!,
        solutionInput: _statusResult!.solution!.toString(),
        engine: widget.state.formulaEngine,
        workbook: widget.state.workbook,
      );
      widget.state.executeCommand(cmd);
    }
    Navigator.of(context).pop();
  }

  void _cancelSolution() {
    if (_changingCoord != null && _previousChangingCellInput != null) {
      widget.state.formulaEngine.setCellInput(
        widget.state.activeWorksheet,
        _changingCoord!,
        _previousChangingCellInput!,
        workbook: widget.state.workbook,
      );
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      backgroundColor: AppColors.canvasWhite,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: _statusResult == null ? _buildInputForm() : _buildStatusView(),
        ),
      ),
    );
  }

  Widget _buildInputForm() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header
        Row(
          children: [
            const Icon(Icons.tune, color: AppColors.primary, size: 20),
            const SizedBox(width: 8),
            const Text(
              'Goal Seek',
              style: TextStyle(
                fontFamily: AppTypography.uiFontFamily,
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const Spacer(),
            IconButton(
              icon: const Icon(Icons.close, size: 18),
              onPressed: () => Navigator.of(context).pop(),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          ],
        ),
        const SizedBox(height: 16),

        _buildFieldRow('Set cell:', _setCellController, 'e.g. B5'),
        const SizedBox(height: 10),
        _buildFieldRow(
          'To value:',
          _targetValueController,
          'e.g. 5000',
          isNumber: true,
        ),
        const SizedBox(height: 10),
        _buildFieldRow('By changing cell:', _changingCellController, 'e.g. B2'),

        if (_errorMessage != null) ...[
          const SizedBox(height: 12),
          Text(
            _errorMessage!,
            style: const TextStyle(
              fontSize: 11,
              color: Colors.redAccent,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],

        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: _isSolving ? null : _handleSolve,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.canvasWhite,
              ),
              child: _isSolving
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('OK'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFieldRow(
    String label,
    TextEditingController controller,
    String hint, {
    bool isNumber = false,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: const TextStyle(
              fontFamily: AppTypography.uiFontFamily,
              fontSize: 12,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        Expanded(
          child: SizedBox(
            height: 32,
            child: TextField(
              controller: controller,
              keyboardType: isNumber
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : TextInputType.text,
              style: const TextStyle(fontSize: 12),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 6,
                ),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusView() {
    final res = _statusResult!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              res.success ? Icons.check_circle_outline : Icons.error_outline,
              color: res.success ? AppColors.primary : Colors.orange,
              size: 22,
            ),
            const SizedBox(width: 8),
            const Text(
              'Goal Seek Status',
              style: TextStyle(
                fontFamily: AppTypography.uiFontFamily,
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          res.message,
          style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.recessedChrome,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: AppColors.neutralBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Target value:',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Text(
                    _targetValueController.text,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Current value:',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Text(
                    res.finalTargetValue != null
                        ? res.finalTargetValue!.toStringAsFixed(2)
                        : 'N/A',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              if (res.solution != null) ...[
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Changing cell (${_changingCoord?.a1}):',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    Text(
                      res.solution!.toString(),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(onPressed: _cancelSolution, child: const Text('Cancel')),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: _commitSolution,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.canvasWhite,
              ),
              child: const Text('OK'),
            ),
          ],
        ),
      ],
    );
  }
}
