import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/commands/commands.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/domain.dart';
import '../services/subtotal_service.dart';

/// Modal dialog for configuring automatic Subtotals and Outlines on a sorted dataset.
class SubtotalDialog extends StatefulWidget {
  const SubtotalDialog({super.key, required this.state, this.initialRange});

  final WorkbookState state;
  final CellRange? initialRange;

  static Future<void> show(
    BuildContext context,
    WorkbookState state, {
    CellRange? initialRange,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) =>
          SubtotalDialog(state: state, initialRange: initialRange),
    );
  }

  @override
  State<SubtotalDialog> createState() => _SubtotalDialogState();
}

class _SubtotalDialogState extends State<SubtotalDialog> {
  late CellRange _range;
  late List<(int, String)> _columns; // (colIndex, displayName)
  late int _groupByCol;
  SubtotalFunction _function = SubtotalFunction.sum;
  final Set<int> _targetCols = {};
  bool _replaceCurrent = true;
  bool _summaryBelow = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final sheet = widget.state.activeWorksheet;
    final sel = widget.initialRange ?? widget.state.selection.activeRange;

    // If single cell, auto-expand to populated bounds
    if (sel.cellCount <= 1 && sheet.populatedCells.isNotEmpty) {
      var minR = 0, maxR = 0, minC = 0, maxC = 0;
      var first = true;
      for (final cell in sheet.populatedCells) {
        if (first) {
          minR = maxR = cell.coordinate.row;
          minC = maxC = cell.coordinate.col;
          first = false;
        } else {
          if (cell.coordinate.row < minR) minR = cell.coordinate.row;
          if (cell.coordinate.row > maxR) maxR = cell.coordinate.row;
          if (cell.coordinate.col < minC) minC = cell.coordinate.col;
          if (cell.coordinate.col > maxC) maxC = cell.coordinate.col;
        }
      }
      _range = CellRange(
        CellCoordinate(minR, minC),
        CellCoordinate(maxR, maxC),
      );
    } else {
      _range = sel;
    }

    _columns = [];
    for (var c = _range.leftCol; c <= _range.rightCol; c++) {
      final headerCell = sheet.getCell(CellCoordinate(_range.topRow, c));
      final text = headerCell?.displayValue.trim() ?? '';
      _columns.add((c, text.isNotEmpty ? text : 'Column ${c + 1}'));
    }

    _groupByCol = _columns.isNotEmpty ? _columns.first.$1 : _range.leftCol;

    // Default target column: last column or any numeric column
    if (_columns.isNotEmpty) {
      _targetCols.add(_columns.last.$1);
    }
  }

  void _onApply() {
    if (_targetCols.isEmpty) {
      setState(
        () => _errorMessage = 'Please select at least one column to subtotal.',
      );
      return;
    }

    final params = SubtotalParams(
      range: _range,
      groupByCol: _groupByCol,
      function: _function,
      targetCols: _targetCols.toList(),
      replaceCurrentSubtotals: _replaceCurrent,
      summaryBelowData: _summaryBelow,
    );

    final cmd = ApplySubtotalsCommand(
      worksheet: widget.state.activeWorksheet,
      params: params,
    );

    widget.state.executeCommand(cmd);
    widget.state.recalculateSheet();
    Navigator.of(context).pop();
  }

  void _onRemoveAll() {
    SubtotalService.removeSubtotals(widget.state.activeWorksheet, _range);
    widget.state.recalculateSheet();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Container(
        width: 440,
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(
                      Icons.functions,
                      color: AppColors.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Subtotal',
                      style: TextStyle(
                        fontFamily: AppTypography.uiFontFamily,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(height: 16),

              if (_errorMessage != null) ...[
                Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.red, fontSize: 12),
                ),
                const SizedBox(height: 8),
              ],

              // 1. At each change in:
              const Text(
                'At each change in:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.neutralBorder),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _groupByCol,
                    isExpanded: true,
                    items: _columns.map((col) {
                      return DropdownMenuItem<int>(
                        value: col.$1,
                        child: Text(
                          col.$2,
                          style: const TextStyle(fontSize: 13),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _groupByCol = val);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 2. Use function:
              const Text(
                'Use function:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.neutralBorder),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<SubtotalFunction>(
                    value: _function,
                    isExpanded: true,
                    items: SubtotalFunction.values.map((fn) {
                      return DropdownMenuItem<SubtotalFunction>(
                        value: fn,
                        child: Text(
                          fn.displayName,
                          style: const TextStyle(fontSize: 13),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _function = val);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 3. Add subtotal to:
              const Text(
                'Add subtotal to:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                height: 120,
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.neutralBorder),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Material(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(4),
                  child: ListView.builder(
                    itemCount: _columns.length,
                    itemBuilder: (context, idx) {
                      final col = _columns[idx];
                      final isChecked = _targetCols.contains(col.$1);
                      return CheckboxListTile(
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        value: isChecked,
                        title: Text(
                          col.$2,
                          style: const TextStyle(fontSize: 13),
                        ),
                        onChanged: (val) {
                          setState(() {
                            if (val == true) {
                              _targetCols.add(col.$1);
                            } else {
                              _targetCols.remove(col.$1);
                            }
                            _errorMessage = null;
                          });
                        },
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Options
              CheckboxListTile(
                value: _replaceCurrent,
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Replace current subtotals',
                  style: TextStyle(fontSize: 13),
                ),
                onChanged: (val) =>
                    setState(() => _replaceCurrent = val ?? true),
              ),
              CheckboxListTile(
                value: _summaryBelow,
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Summary data below data',
                  style: TextStyle(fontSize: 13),
                ),
                onChanged: (val) => setState(() => _summaryBelow = val ?? true),
              ),
              const SizedBox(height: 16),

              // Actions
              Row(
                children: [
                  TextButton(
                    onPressed: _onRemoveAll,
                    child: const Text(
                      'Remove All',
                      style: TextStyle(color: Colors.red),
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _onApply,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('OK'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
