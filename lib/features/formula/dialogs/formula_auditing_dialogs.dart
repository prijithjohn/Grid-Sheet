import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../domain/domain.dart';

class FormulaEvaluationDialog extends StatelessWidget {
  const FormulaEvaluationDialog({
    super.key,
    required this.state,
    required this.formula,
    required this.result,
    required this.address,
  });

  final WorkbookState state;
  final String formula;
  final CellValue result;
  final String address;

  static Future<void> show(
    BuildContext context, {
    required WorkbookState state,
  }) {
    final formulaCell = state.activeCell;
    if (formulaCell == null || !formulaCell.isFormula) {
      return showDialog<void>(
        context: context,
        builder: (context) => const AlertDialog(
          title: Text('Evaluate Formula'),
          content: Text('Select a cell that contains a formula.'),
        ),
      );
    }
    return showDialog<void>(
      context: context,
      builder: (context) => FormulaEvaluationDialog(
        state: state,
        formula: formulaCell.rawInput,
        result: state.evaluateActiveFormula(),
        address: state.activeCellAddress,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Evaluate Formula'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$address · ${state.activeWorksheet.name}',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 12),
            const Text(
              'Formula',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            SelectableText(formula),
            const SizedBox(height: 12),
            const Text(
              'Calculated result',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            SelectableText(
              result.displayString,
              key: const Key('formula_evaluation_result'),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class WatchWindowDialog extends StatelessWidget {
  const WatchWindowDialog({super.key, required this.state});

  final WorkbookState state;

  static Future<void> show(
    BuildContext context, {
    required WorkbookState state,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => WatchWindowDialog(state: state),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.canvasWhite,
      child: SizedBox(
        width: 560,
        height: 390,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: AnimatedBuilder(
            animation: state,
            builder: (context, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.visibility_outlined, size: 20),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Watch Window',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Add selected cell',
                      onPressed: state.addActiveCellToWatch,
                      icon: const Icon(Icons.add),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const Divider(),
                Expanded(
                  child: state.watchedCells.isEmpty
                      ? const Center(
                          child: Text(
                            'No watched cells. Select a cell and add it to the Watch Window.',
                            textAlign: TextAlign.center,
                          ),
                        )
                      : ListView.separated(
                          itemCount: state.watchedCells.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final watchedCell = state.watchedCells[index];
                            final coordinate = watchedCell.coordinate;
                            final sheet = state.workbook.getSheetById(
                              watchedCell.sheetId,
                            );
                            final cell = sheet?.getCell(coordinate);
                            return ListTile(
                              dense: true,
                              title: Text(
                                '${sheet?.name ?? '#REF!'}!${coordinate.a1}',
                              ),
                              subtitle: Text(
                                cell?.isFormula == true
                                    ? '${cell!.rawInput} = ${cell.computedValue.displayString}'
                                    : cell?.computedValue.displayString ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: IconButton(
                                tooltip: 'Remove from Watch Window',
                                onPressed: () =>
                                    state.removeWatchedCell(watchedCell),
                                icon: const Icon(Icons.remove_circle_outline),
                              ),
                            );
                          },
                        ),
                ),
                const Divider(),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Done'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
