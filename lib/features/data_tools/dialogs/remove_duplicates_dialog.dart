import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../domain/domain.dart';
import '../commands/set_cell_inputs_command.dart';
import '../services/remove_duplicates_service.dart';

class RemoveDuplicatesDialog extends StatefulWidget {
  const RemoveDuplicatesDialog({super.key, required this.state});

  final WorkbookState state;

  static Future<void> show(
    BuildContext context, {
    required WorkbookState state,
  }) => showDialog<void>(
    context: context,
    builder: (_) => RemoveDuplicatesDialog(state: state),
  );

  @override
  State<RemoveDuplicatesDialog> createState() => _RemoveDuplicatesDialogState();
}

class _RemoveDuplicatesDialogState extends State<RemoveDuplicatesDialog> {
  late final CellRange _range;
  late final Set<int> _selectedColumns;
  bool _hasHeader = false;

  @override
  void initState() {
    super.initState();
    final worksheet = widget.state.activeWorksheet;
    final selection = widget.state.selection.activeRange;
    final table = worksheet.getTableAt(widget.state.selection.primaryCell);
    if (table != null) {
      _range = table.range;
    } else if (selection.isSingleCell &&
        worksheet.maxPopulatedRow >= 0 &&
        worksheet.maxPopulatedCol >= 0) {
      _range = CellRange(
        const CellCoordinate(0, 0),
        CellCoordinate(worksheet.maxPopulatedRow, worksheet.maxPopulatedCol),
      );
    } else {
      _range = selection;
    }
    _selectedColumns = {
      for (var column = _range.leftCol; column <= _range.rightCol; column++)
        column,
    };
  }

  RemoveDuplicatesResult get _result => const RemoveDuplicatesService().analyze(
    worksheet: widget.state.activeWorksheet,
    range: _range,
    keyColumns: _selectedColumns,
    hasHeader: _hasHeader,
  );

  String _columnLabel(int column) {
    final letter = CellCoordinate.columnToLetters(column);
    if (_hasHeader) {
      final header = widget.state.activeWorksheet.getCell(
        CellCoordinate(_range.topRow, column),
      );
      if (header != null && header.displayValue.isNotEmpty) {
        return '$letter (${header.displayValue})';
      }
    }
    return 'Column $letter';
  }

  void _apply(RemoveDuplicatesResult result) {
    final worksheet = widget.state.activeWorksheet;
    final rowMapping = <int, int?>{
      for (var row = _range.topRow; row <= _range.bottomRow; row++) row: null,
    };
    for (var index = 0; index < result.uniqueRows.length; index++) {
      rowMapping[result.uniqueRows[index]] = _range.topRow + index;
    }

    final inputs = <CellCoordinate, String>{};
    final styles = <int, CellStyle>{};
    for (var offset = 0; offset < result.uniqueRows.length; offset++) {
      final sourceRow = result.uniqueRows[offset];
      final destinationRow = _range.topRow + offset;
      styles[destinationRow] =
          worksheet.getCell(CellCoordinate(sourceRow, _range.leftCol))?.style ??
          CellStyle.defaultStyle;
      for (var column = _range.leftCol; column <= _range.rightCol; column++) {
        final source = CellCoordinate(sourceRow, column);
        final cell = worksheet.getCell(source);
        var value = cell?.rawInput ?? '';
        if (cell?.isFormula == true && sourceRow != destinationRow) {
          value = FormulaReferenceAdjuster.adjustReferences(
            value,
            deltaRows: destinationRow - sourceRow,
          );
        }
        inputs[CellCoordinate(destinationRow, column)] = value;
      }
    }
    for (
      var row = _range.topRow + result.uniqueRows.length;
      row <= _range.bottomRow;
      row++
    ) {
      for (var column = _range.leftCol; column <= _range.rightCol; column++) {
        inputs[CellCoordinate(row, column)] = '';
      }
    }

    widget.state.executeCommand(
      SetCellInputsCommand(
        worksheet: worksheet,
        engine: widget.state.formulaEngine,
        workbook: widget.state.workbook,
        inputs: inputs,
        sourceStyles: styles,
        metadataRange: _range,
        rowMapping: rowMapping,
        description: 'Remove Duplicates',
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final error = _selectedColumns.isEmpty
        ? 'Select at least one column.'
        : null;
    final columnCount = _range.rightCol - _range.leftCol + 1;
    final cellCount =
        (_range.bottomRow - _range.topRow + 1) *
        (_range.rightCol - _range.leftCol + 1);
    final tooLarge = cellCount > 250000;
    final result = _selectedColumns.isEmpty || tooLarge ? null : _result;

    return AlertDialog(
      title: const Text('Remove Duplicates'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Range: ${_range.a1}'),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _hasHeader,
                title: const Text('My data has headers'),
                onChanged: (value) =>
                    setState(() => _hasHeader = value ?? false),
              ),
              const Text('Compare duplicates using:'),
              for (var index = 0; index < columnCount; index++)
                () {
                  final column = _range.leftCol + index;
                  return CheckboxListTile(
                    key: Key('duplicate_column_$column'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _selectedColumns.contains(column),
                    title: Text(_columnLabel(column)),
                    onChanged: (selected) => setState(() {
                      if (selected ?? false) {
                        _selectedColumns.add(column);
                      } else {
                        _selectedColumns.remove(column);
                      }
                    }),
                  );
                }(),
              if (result != null)
                Text(
                  '${result.duplicateCount} duplicate rows; '
                  '${result.uniqueRows.length - (_hasHeader ? 1 : 0)} '
                  'unique data rows will remain.',
                  key: const Key('duplicate_preview_count'),
                ),
              if (tooLarge)
                const Text(
                  'The selected range is too large to process safely.',
                ),
              if (error != null)
                Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      actionsOverflowDirection: VerticalDirection.down,
      actionsOverflowButtonSpacing: 8,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          key: const Key('apply_remove_duplicates'),
          onPressed:
              result != null &&
                  result.duplicateCount > 0 &&
                  !tooLarge &&
                  _selectedColumns.isNotEmpty
              ? () => _apply(result)
              : null,
          child: const Text('Remove Duplicates'),
        ),
      ],
    );
  }
}
