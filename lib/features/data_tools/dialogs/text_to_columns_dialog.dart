import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../domain/domain.dart';
import '../commands/set_cell_inputs_command.dart';
import '../services/text_to_columns_service.dart';

class TextToColumnsDialog extends StatefulWidget {
  const TextToColumnsDialog({super.key, required this.state});

  final WorkbookState state;

  static Future<void> show(
    BuildContext context, {
    required WorkbookState state,
  }) => showDialog<void>(
    context: context,
    builder: (_) => TextToColumnsDialog(state: state),
  );

  @override
  State<TextToColumnsDialog> createState() => _TextToColumnsDialogState();
}

class _TextToColumnsDialogState extends State<TextToColumnsDialog> {
  final TextEditingController _destinationController = TextEditingController();
  final TextEditingController _customDelimiterController =
      TextEditingController();
  late final int _sourceStartRow;
  late final int _sourceEndRow;
  late final int _sourceColumn;
  String _delimiter = ',';
  bool _confirmOverwrite = false;

  @override
  void initState() {
    super.initState();
    final selection = widget.state.selection.activeRange;
    _sourceColumn = widget.state.selection.primaryCell.col.clamp(
      selection.leftCol,
      selection.rightCol,
    );
    if (selection.isSingleCell) {
      _sourceStartRow = 0;
      _sourceEndRow =
          widget.state.activeWorksheet.maxPopulatedRow >=
              widget.state.selection.primaryCell.row
          ? widget.state.activeWorksheet.maxPopulatedRow
          : widget.state.selection.primaryCell.row;
    } else {
      _sourceStartRow = selection.topRow;
      _sourceEndRow = selection.bottomRow;
    }
    _destinationController.text = widget.state.selection.primaryCell.a1;
    _customDelimiterController.text = ',';
  }

  @override
  void dispose() {
    _destinationController.dispose();
    _customDelimiterController.dispose();
    super.dispose();
  }

  String get _activeDelimiter =>
      _delimiter == 'custom' ? _customDelimiterController.text : _delimiter;

  List<List<String>> _parseRows() {
    final service = const TextToColumnsService();
    return [
      for (var row = _sourceStartRow; row <= _sourceEndRow; row++)
        service.split(
          widget.state.activeWorksheet
                  .getCell(CellCoordinate(row, _sourceColumn))
                  ?.displayValue ??
              '',
          _activeDelimiter,
        ),
    ];
  }

  ({List<List<String>> rows, String? error}) _parseRowsSafely() {
    if (_activeDelimiter.isEmpty) {
      return (rows: const [], error: 'Choose a delimiter.');
    }
    try {
      return (rows: _parseRows(), error: null);
    } on FormatException catch (error) {
      return (rows: const [], error: error.message);
    }
  }

  CellCoordinate? _parseDestination() {
    try {
      return CellCoordinate.fromA1(_destinationController.text);
    } on FormatException {
      return null;
    }
  }

  bool _hasOverwriteConflict(
    CellCoordinate destination,
    List<List<String>> rows,
  ) {
    final worksheet = widget.state.activeWorksheet;
    final width = rows.fold<int>(
      0,
      (max, row) => row.length > max ? row.length : max,
    );
    for (var row = 0; row < rows.length; row++) {
      for (var col = 0; col < width; col++) {
        final targetRow = destination.row + row;
        final targetColumn = destination.col + col;
        if (targetRow >= CellCoordinate.maxRows ||
            targetColumn >= CellCoordinate.maxCols) {
          continue;
        }
        final coordinate = CellCoordinate(targetRow, targetColumn);
        final isSourceCell =
            coordinate.col == _sourceColumn &&
            coordinate.row >= _sourceStartRow &&
            coordinate.row <= _sourceEndRow;
        if (!isSourceCell && worksheet.getCell(coordinate)?.isEmpty == false) {
          return true;
        }
      }
    }
    return false;
  }

  void _apply(List<List<String>> rows, CellCoordinate destination) {
    final worksheet = widget.state.activeWorksheet;
    final width = rows.fold<int>(
      0,
      (max, row) => row.length > max ? row.length : max,
    );
    final inputs = <CellCoordinate, String>{};
    final styles = <int, CellStyle>{};
    for (var row = 0; row < rows.length; row++) {
      final targetRow = destination.row + row;
      final sourceRow = _sourceStartRow + row;
      styles[targetRow] =
          worksheet.getCell(CellCoordinate(sourceRow, _sourceColumn))?.style ??
          CellStyle.defaultStyle;
      for (var col = 0; col < width; col++) {
        final target = CellCoordinate(targetRow, destination.col + col);
        inputs[target] = col < rows[row].length ? rows[row][col] : '';
      }
    }

    widget.state.executeCommand(
      SetCellInputsCommand(
        worksheet: worksheet,
        engine: widget.state.formulaEngine,
        workbook: widget.state.workbook,
        inputs: inputs,
        sourceStyles: styles,
        description: 'Text to Columns',
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final destination = _parseDestination();
    final parsed = _parseRowsSafely();
    final preview = parsed.rows;
    final error =
        parsed.error ??
        (_activeDelimiter.isEmpty
            ? 'Choose a delimiter.'
            : destination == null
            ? 'Enter a valid destination cell.'
            : null);
    final conflicts = destination != null && preview.isNotEmpty
        ? _hasOverwriteConflict(destination, preview)
        : false;
    final maxColumns = preview.fold<int>(
      0,
      (max, row) => row.length > max ? row.length : max,
    );
    final canApply =
        error == null &&
        preview.isNotEmpty &&
        destination!.row + preview.length <= CellCoordinate.maxRows &&
        destination.col + maxColumns <= CellCoordinate.maxCols &&
        (!conflicts || _confirmOverwrite);

    return AlertDialog(
      title: const Text('Text to Columns'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Source: ${CellRange.fromBounds(topRow: _sourceStartRow, bottomRow: _sourceEndRow, leftCol: _sourceColumn, rightCol: _sourceColumn).a1}',
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: const Key('text_to_columns_delimiter'),
                initialValue: _delimiter,
                decoration: const InputDecoration(labelText: 'Delimiter'),
                items: const [
                  DropdownMenuItem(value: ',', child: Text('Comma')),
                  DropdownMenuItem(value: '\t', child: Text('Tab')),
                  DropdownMenuItem(value: ';', child: Text('Semicolon')),
                  DropdownMenuItem(value: ' ', child: Text('Space')),
                  DropdownMenuItem(value: 'custom', child: Text('Custom')),
                ],
                onChanged: (value) => setState(() {
                  _delimiter = value ?? ',';
                }),
              ),
              if (_delimiter == 'custom')
                TextField(
                  key: const Key('text_to_columns_custom_delimiter'),
                  controller: _customDelimiterController,
                  decoration: const InputDecoration(
                    labelText: 'Custom delimiter',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              TextField(
                key: const Key('text_to_columns_destination'),
                controller: _destinationController,
                decoration: const InputDecoration(
                  labelText: 'Destination cell',
                  hintText: 'A1',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              const Text('Preview'),
              for (final row in preview.take(5))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text(row.map((field) => '[$field]').join('  ')),
                ),
              if (conflicts)
                CheckboxListTile(
                  key: const Key('confirm_text_to_columns_overwrite'),
                  contentPadding: EdgeInsets.zero,
                  value: _confirmOverwrite,
                  title: const Text('Overwrite non-empty destination cells'),
                  onChanged: (value) =>
                      setState(() => _confirmOverwrite = value ?? false),
                ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          key: const Key('apply_text_to_columns'),
          onPressed: canApply ? () => _apply(preview, destination) : null,
          child: const Text('Apply'),
        ),
      ],
    );
  }
}
