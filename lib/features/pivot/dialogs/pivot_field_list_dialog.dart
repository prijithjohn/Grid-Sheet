import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/domain.dart';

/// Interactive modal/drawer for customizing Pivot Table fields and aggregations.
class PivotFieldListDialog extends StatefulWidget {
  const PivotFieldListDialog({
    super.key,
    required this.state,
    required this.definition,
  });

  final WorkbookState state;
  final PivotTableDefinition definition;

  static Future<void> show(
    BuildContext context,
    WorkbookState state, {
    required PivotTableDefinition definition,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) =>
          PivotFieldListDialog(state: state, definition: definition),
    );
  }

  @override
  State<PivotFieldListDialog> createState() => _PivotFieldListDialogState();
}

class _PivotFieldListDialogState extends State<PivotFieldListDialog> {
  late PivotTableDefinition _def;
  late Worksheet _sourceSheet;

  @override
  void initState() {
    super.initState();
    _def = widget.definition.copyWith();
    _sourceSheet = widget.state.workbook.sheets.firstWhere(
      (s) => s.id == _def.sourceSheetId,
      orElse: () => widget.state.activeWorksheet,
    );
  }

  void _applyUpdates() {
    // 1. Recompute pivot result
    final result = PivotEngine.compute(_sourceSheet, _def);

    // 2. Write onto active or target sheet
    final targetSheet = widget.state.activeWorksheet;
    PivotEngine.writeToSheet(
      targetSheet,
      result,
      startRow: _def.startRow + 1,
      startCol: _def.startCol + 1,
    );

    // 3. Trigger sheet recalculation and UI update
    widget.state.recalculateSheet();
    Navigator.of(context).pop();
  }

  void _moveFieldArea(PivotField field, PivotFieldArea newArea) {
    setState(() {
      final idx = _def.fields.indexWhere((f) => f.name == field.name);
      if (idx >= 0) {
        _def.fields[idx].area = newArea;
      }
    });
  }

  void _setAggregation(PivotField field, PivotAggregation agg) {
    setState(() {
      final idx = _def.fields.indexWhere((f) => f.name == field.name);
      if (idx >= 0) {
        _def.fields[idx].aggregation = agg;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final rowFields = _def.rowFields;
    final colFields = _def.colFields;
    final valFields = _def.valueFields;
    final filterFields = _def.filterFields;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Container(
        width: 640,
        height: 600,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                const Icon(Icons.tune, color: AppColors.primary, size: 22),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'PivotTable Fields',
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
                  tooltip: 'Close',
                ),
              ],
            ),
            const Divider(height: 16),

            // Available fields list
            const Text(
              'Choose fields to add to report:',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              height: 130,
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.neutralBorder),
                borderRadius: BorderRadius.circular(4),
                color: Colors.grey.shade50,
              ),
              child: ListView.builder(
                itemCount: _def.fields.length,
                itemBuilder: (context, index) {
                  final field = _def.fields[index];

                  return ListTile(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    title: Text(
                      field.name,
                      style: const TextStyle(fontSize: 13),
                    ),
                    subtitle: Text(
                      'Current area: ${field.area.displayName}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: PopupMenuButton<PivotFieldArea>(
                      tooltip: 'Change Area',
                      icon: const Icon(Icons.more_vert, size: 16),
                      onSelected: (newArea) => _moveFieldArea(field, newArea),
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: PivotFieldArea.row,
                          child: Text('Move to Rows'),
                        ),
                        const PopupMenuItem(
                          value: PivotFieldArea.column,
                          child: Text('Move to Columns'),
                        ),
                        const PopupMenuItem(
                          value: PivotFieldArea.value,
                          child: Text('Move to Values'),
                        ),
                        const PopupMenuItem(
                          value: PivotFieldArea.filter,
                          child: Text('Move to Filters'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),

            const Text(
              'Drag or assign fields between areas below:',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),

            // 4 Quadrants
            Expanded(
              child: Row(
                children: [
                  // Left column: Filters & Rows
                  Expanded(
                    child: Column(
                      children: [
                        Expanded(
                          child: _buildQuadrantCard(
                            title: 'FILTERS',
                            icon: Icons.filter_alt_outlined,
                            fields: filterFields,
                            area: PivotFieldArea.filter,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: _buildQuadrantCard(
                            title: 'ROWS',
                            icon: Icons.table_rows_outlined,
                            fields: rowFields,
                            area: PivotFieldArea.row,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Right column: Columns & Values
                  Expanded(
                    child: Column(
                      children: [
                        Expanded(
                          child: _buildQuadrantCard(
                            title: 'COLUMNS',
                            icon: Icons.view_column_outlined,
                            fields: colFields,
                            area: PivotFieldArea.column,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: _buildQuadrantCard(
                            title: 'VALUES',
                            icon: Icons.functions,
                            fields: valFields,
                            area: PivotFieldArea.value,
                            isValueQuadrant: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Actions
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: _applyUpdates,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Update PivotTable'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuadrantCard({
    required String title,
    required IconData icon,
    required List<PivotField> fields,
    required PivotFieldArea area,
    bool isValueQuadrant = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.neutralBorder),
        borderRadius: BorderRadius.circular(4),
        color: Colors.white,
      ),
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: AppColors.primary),
              const SizedBox(width: 6),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const Divider(height: 10),
          Expanded(
            child: fields.isEmpty
                ? const Center(
                    child: Text(
                      'No fields',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: fields.length,
                    itemBuilder: (context, idx) {
                      final f = fields[idx];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                isValueQuadrant
                                    ? '${f.aggregation.displayName} of ${f.name}'
                                    : f.name,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (isValueQuadrant)
                              PopupMenuButton<PivotAggregation>(
                                tooltip: 'Aggregate Function',
                                icon: const Icon(
                                  Icons.arrow_drop_down,
                                  size: 16,
                                ),
                                onSelected: (agg) => _setAggregation(f, agg),
                                itemBuilder: (context) =>
                                    PivotAggregation.values.map((agg) {
                                      return PopupMenuItem(
                                        value: agg,
                                        child: Text(
                                          agg.displayName,
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      );
                                    }).toList(),
                              ),
                            PopupMenuButton<PivotFieldArea>(
                              tooltip: 'Move to another area',
                              icon: const Icon(Icons.more_horiz, size: 14),
                              onSelected: (newArea) =>
                                  _moveFieldArea(f, newArea),
                              itemBuilder: (context) => PivotFieldArea.values
                                  .where((a) => a != area)
                                  .map(
                                    (a) => PopupMenuItem(
                                      value: a,
                                      child: Text(
                                        'Move to ${a.displayName}',
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
