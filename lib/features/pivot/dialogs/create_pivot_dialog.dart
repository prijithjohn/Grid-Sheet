import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/commands/commands.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/domain.dart';
import 'pivot_field_list_dialog.dart';

/// Modal dialog for initializing a new Pivot Table and optional Pivot Chart.
class CreatePivotDialog extends StatefulWidget {
  const CreatePivotDialog({
    super.key,
    required this.state,
    this.initialRange,
    this.forceIncludeChart = false,
  });

  final WorkbookState state;
  final CellRange? initialRange;
  final bool forceIncludeChart;

  static Future<void> show(
    BuildContext context,
    WorkbookState state, {
    CellRange? initialRange,
    bool forceIncludeChart = false,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => CreatePivotDialog(
        state: state,
        initialRange: initialRange,
        forceIncludeChart: forceIncludeChart,
      ),
    );
  }

  @override
  State<CreatePivotDialog> createState() => _CreatePivotDialogState();
}

class _CreatePivotDialogState extends State<CreatePivotDialog> {
  late TextEditingController _rangeController;
  late CellRange _resolvedRange;
  bool _createNewSheet = true;
  late bool _includeChart;
  ChartType _chartType = ChartType.column;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _includeChart = widget.forceIncludeChart;

    final sheet = widget.state.activeWorksheet;
    final sel = widget.initialRange ?? widget.state.selection.activeRange;

    // If selection is a single cell, attempt to auto-expand to populated range or default 10x4
    if (sel.cellCount <= 1) {
      if (sheet.populatedCells.isNotEmpty) {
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
        _resolvedRange = CellRange(
          CellCoordinate(minR, minC),
          CellCoordinate(maxR, maxC),
        );
      } else {
        _resolvedRange = CellRange(
          const CellCoordinate(0, 0),
          const CellCoordinate(9, 3),
        );
      }
    } else {
      _resolvedRange = sel;
    }

    _rangeController = TextEditingController(text: _resolvedRange.toA1());
  }

  @override
  void dispose() {
    _rangeController.dispose();
    super.dispose();
  }

  void _validateAndSubmit() {
    final text = _rangeController.text.trim();
    final parsed = CellRange.tryParse(text);
    if (parsed == null) {
      setState(() {
        _errorMessage = 'Invalid range syntax (e.g. A1:D10).';
      });
      return;
    }

    if (parsed.rowCount < 2 || parsed.colCount < 1) {
      setState(() {
        _errorMessage =
            'Source range must contain at least a header row and 1 data row.';
      });
      return;
    }

    final sheet = widget.state.activeWorksheet;
    final definition = PivotEngine.createDefaultDefinition(
      id: 'pivot_${DateTime.now().microsecondsSinceEpoch}',
      name: 'PivotTable_${sheet.name}',
      sourceSheetId: sheet.id,
      range: parsed,
      sourceSheet: sheet,
    );

    final command = CreatePivotTableCommand(
      workbook: widget.state.workbook,
      sourceSheet: sheet,
      definition: definition,
      createNewSheet: _createNewSheet,
      includeChart: _includeChart,
      chartType: _chartType,
    );

    widget.state.executeCommand(command);
    Navigator.of(context).pop();

    // Open Pivot Field List dialog for immediate interactive customization
    PivotFieldListDialog.show(context, widget.state, definition: definition);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Container(
        width: 480,
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Title Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(
                      Icons.pivot_table_chart,
                      color: AppColors.primary,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _includeChart
                              ? 'Create PivotTable & PivotChart'
                              : 'Create PivotTable',
                          style: const TextStyle(
                            fontFamily: AppTypography.uiFontFamily,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const Text(
                          'Summarize and analyze complex data without formulas',
                          style: TextStyle(
                            fontFamily: AppTypography.uiFontFamily,
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Close',
                  ),
                ],
              ),
              const Divider(height: 24),

              // Step 1: Select Data Range
              const Text(
                'Choose the data that you want to analyze',
                style: TextStyle(
                  fontFamily: AppTypography.uiFontFamily,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _rangeController,
                decoration: InputDecoration(
                  labelText: 'Table / Range',
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.table_chart_outlined, size: 18),
                  errorText: _errorMessage,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                ),
                onChanged: (_) {
                  if (_errorMessage != null) {
                    setState(() => _errorMessage = null);
                  }
                },
              ),
              const SizedBox(height: 16),

              // Step 2: Choose Destination
              const Text(
                'Choose where you want the PivotTable to be placed',
                style: TextStyle(
                  fontFamily: AppTypography.uiFontFamily,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              // ignore: deprecated_member_use
              RadioListTile<bool>(
                value: true,
                // ignore: deprecated_member_use
                groupValue: _createNewSheet,
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'New Worksheet',
                  style: TextStyle(fontSize: 13),
                ),
                subtitle: const Text(
                  'Place the pivot table onto a clean dedicated tab',
                  style: TextStyle(fontSize: 11),
                ),
                // ignore: deprecated_member_use
                onChanged: (val) =>
                    setState(() => _createNewSheet = val ?? true),
              ),
              // ignore: deprecated_member_use
              RadioListTile<bool>(
                value: false,
                // ignore: deprecated_member_use
                groupValue: _createNewSheet,
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Existing Worksheet',
                  style: TextStyle(fontSize: 13),
                ),
                subtitle: const Text(
                  'Place the pivot table starting at cell B2 on active sheet',
                  style: TextStyle(fontSize: 11),
                ),
                // ignore: deprecated_member_use
                onChanged: (val) =>
                    setState(() => _createNewSheet = val ?? false),
              ),
              const SizedBox(height: 12),

              // Step 3: Linked Chart Options
              CheckboxListTile(
                value: _includeChart,
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Include linked PivotChart',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                ),
                subtitle: const Text(
                  'Automatically generate a visual chart tied to this pivot table',
                  style: TextStyle(fontSize: 11),
                ),
                onChanged: (val) =>
                    setState(() => _includeChart = val ?? false),
              ),
              if (_includeChart) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    const SizedBox(width: 32),
                    const Text(
                      'Chart Type: ',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    DropdownButton<ChartType>(
                      value: _chartType,
                      isDense: true,
                      items: ChartType.values.map((type) {
                        return DropdownMenuItem(
                          value: type,
                          child: Text(
                            type.displayName,
                            style: const TextStyle(fontSize: 12),
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _chartType = val);
                      },
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 20),

              // Action Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: _validateAndSubmit,
                    icon: const Icon(Icons.check, size: 16),
                    label: const Text('OK'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                    ),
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
