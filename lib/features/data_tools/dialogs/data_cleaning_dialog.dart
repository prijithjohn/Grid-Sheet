import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../domain/domain.dart';
import '../commands/set_cell_inputs_command.dart';

enum _DataCleaningOperation { trimAndClean, convertNumbers }

class DataCleaningDialog extends StatefulWidget {
  const DataCleaningDialog({super.key, required this.state});

  final WorkbookState state;

  static Future<void> show(
    BuildContext context, {
    required WorkbookState state,
  }) => showDialog<void>(
    context: context,
    builder: (_) => DataCleaningDialog(state: state),
  );

  @override
  State<DataCleaningDialog> createState() => _DataCleaningDialogState();
}

class _DataCleaningDialogState extends State<DataCleaningDialog> {
  _DataCleaningOperation _operation = _DataCleaningOperation.trimAndClean;

  Map<CellCoordinate, String> _changes() {
    final range = widget.state.selection.activeRange;
    final changes = <CellCoordinate, String>{};
    for (var row = range.topRow; row <= range.bottomRow; row++) {
      for (var column = range.leftCol; column <= range.rightCol; column++) {
        final coordinate = CellCoordinate(row, column);
        final cell = widget.state.activeWorksheet.getCell(coordinate);
        if (cell == null || cell.isFormula || cell.rawInput.isEmpty) continue;

        final String? replacement;
        switch (_operation) {
          case _DataCleaningOperation.trimAndClean:
            replacement = cell.rawInput
                .replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '')
                .trim();
          case _DataCleaningOperation.convertNumbers:
            if (cell.computedValue is! TextCellValue) continue;
            final value = num.tryParse(cell.rawInput.trim());
            replacement = value?.toString();
        }
        if (replacement != null &&
            (replacement != cell.rawInput ||
                _operation == _DataCleaningOperation.convertNumbers)) {
          changes[coordinate] = replacement;
        }
      }
    }
    return changes;
  }

  void _apply(Map<CellCoordinate, String> changes) {
    final worksheet = widget.state.activeWorksheet;
    widget.state.executeCommand(
      SetCellInputsCommand(
        worksheet: worksheet,
        engine: widget.state.formulaEngine,
        workbook: widget.state.workbook,
        inputs: changes,
        sourceStyles: {
          for (final entry in changes.entries)
            entry.key.row:
                worksheet.getCell(entry.key)?.style ?? CellStyle.defaultStyle,
        },
        description: _operation == _DataCleaningOperation.trimAndClean
            ? 'Trim and Clean Data'
            : 'Convert Text to Numbers',
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final changes = _changes();
    return AlertDialog(
      title: const Text('Data Cleaning'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownButtonFormField<_DataCleaningOperation>(
            key: const Key('data_cleaning_operation'),
            initialValue: _operation,
            decoration: const InputDecoration(labelText: 'Operation'),
            items: const [
              DropdownMenuItem(
                value: _DataCleaningOperation.trimAndClean,
                child: Text('Trim & Clean'),
              ),
              DropdownMenuItem(
                value: _DataCleaningOperation.convertNumbers,
                child: Text('Convert Text Numbers'),
              ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _operation = value);
            },
          ),
          const SizedBox(height: 8),
          Text(
            _operation == _DataCleaningOperation.trimAndClean
                ? 'Trims leading/trailing whitespace and removes ASCII control characters.'
                : 'Converts selected cells containing parseable numeric text.',
          ),
          Text(
            '${changes.length} selected cells will change. Undo is available.',
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          key: const Key('apply_data_cleaning'),
          onPressed: changes.isEmpty ? null : () => _apply(changes),
          child: const Text('Apply'),
        ),
      ],
    );
  }
}
