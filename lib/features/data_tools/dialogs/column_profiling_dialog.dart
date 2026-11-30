import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/domain.dart';

/// Interactive modal displaying comprehensive statistical telemetry and data profiling.
class ColumnProfilingDialog extends StatefulWidget {
  const ColumnProfilingDialog({
    super.key,
    required this.state,
    this.initialCol,
    this.initialRange,
  });

  final WorkbookState state;
  final int? initialCol;
  final CellRange? initialRange;

  static Future<void> show(
    BuildContext context,
    WorkbookState state, {
    int? initialCol,
    CellRange? initialRange,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => ColumnProfilingDialog(
        state: state,
        initialCol: initialCol,
        initialRange: initialRange,
      ),
    );
  }

  @override
  State<ColumnProfilingDialog> createState() => _ColumnProfilingDialogState();
}

class _ColumnProfilingDialogState extends State<ColumnProfilingDialog> {
  late Worksheet _sheet;
  late CellRange _range;
  late List<(int, String)> _availableCols;
  late int _selectedCol;
  late ColumnProfile _profile;

  @override
  void initState() {
    super.initState();
    _sheet = widget.state.activeWorksheet;
    final sel = widget.initialRange ?? widget.state.selection.activeRange;
    _range = sel;

    // Detect available columns in range or sheet
    _availableCols = [];
    final left = sel.leftCol;
    final right = sel.rightCol;

    for (var c = left; c <= right; c++) {
      final headerCell = _sheet.getCell(CellCoordinate(sel.topRow, c));
      final text = headerCell?.displayValue.trim() ?? '';
      _availableCols.add((c, text.isNotEmpty ? text : 'Column ${c + 1}'));
    }

    if (_availableCols.isEmpty) {
      _availableCols.add((0, 'Column 1'));
    }

    _selectedCol = widget.initialCol ?? _availableCols.first.$1;
    if (!_availableCols.any((c) => c.$1 == _selectedCol)) {
      _selectedCol = _availableCols.first.$1;
    }

    _computeProfile();
  }

  void _computeProfile() {
    _profile = DataProfiler.profileColumn(
      _sheet,
      _selectedCol,
      startRow: _range.topRow,
      endRow: _range.bottomRow,
      hasHeader: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Container(
        width: 560,
        height: 620,
        padding: const EdgeInsets.all(20),
        child: Column(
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
                    Icons.analytics_outlined,
                    color: AppColors.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Data Profiling & Column Statistics',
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

            // Column Selector & Type Badge
            Row(
              children: [
                const Text(
                  'Select Column: ',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.neutralBorder),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<int>(
                        value: _selectedCol,
                        isExpanded: true,
                        isDense: true,
                        items: _availableCols.map((col) {
                          return DropdownMenuItem<int>(
                            value: col.$1,
                            child: Text(
                              col.$2,
                              style: const TextStyle(fontSize: 13),
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() {
                              _selectedCol = val;
                              _computeProfile();
                            });
                          }
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    _profile.inferredType.displayName,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // High-Level Row Completeness Bar
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColors.neutralBorder),
              ),
              child: Column(
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Text(
                        'Rows: ${_profile.totalRows}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        'Distinct: ${_profile.distinctCount}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        'Filled: ${_profile.filledCount}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        'Empty: ${_profile.emptyCount} (${_profile.emptyPercentage.toStringAsFixed(1)}%)',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: _profile.emptyCount > 0
                              ? Colors.orange.shade800
                              : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: _profile.totalRows > 0
                          ? _profile.filledCount / _profile.totalRows
                          : 0.0,
                      minHeight: 6,
                      backgroundColor: Colors.orange.shade100,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Type-Specific Analytics
            Expanded(
              child: _profile.inferredType == ColumnDataType.numeric
                  ? _buildNumericStats()
                  : _buildTextStats(),
            ),

            // Footer
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Done'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNumericStats() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'NUMERICAL METRICS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Table(
            border: TableBorder.all(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(4),
            ),
            children: [
              TableRow(
                children: [
                  _statCell('Sum', _formatNum(_profile.sum)),
                  _statCell('Average', _formatNum(_profile.average)),
                ],
              ),
              TableRow(
                children: [
                  _statCell('Median', _formatNum(_profile.median)),
                  _statCell('Std Deviation', _formatNum(_profile.stdDev)),
                ],
              ),
              TableRow(
                children: [
                  _statCell('Minimum', _formatNum(_profile.min)),
                  _statCell('Maximum', _formatNum(_profile.max)),
                ],
              ),
              TableRow(
                children: [
                  _statCell('25th Percentile (Q1)', _formatNum(_profile.q1)),
                  _statCell('75th Percentile (Q3)', _formatNum(_profile.q3)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Outliers
          Row(
            children: [
              const Text(
                'Anomalies / Outliers: ',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              Expanded(
                child: Text(
                  _profile.outliers.isEmpty
                      ? 'None detected (normal distribution)'
                      : '${_profile.outliers.length} value(s) outside IQR fences',
                  style: TextStyle(
                    fontSize: 12,
                    color: _profile.outliers.isEmpty
                        ? Colors.green.shade700
                        : Colors.red.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Mini Distribution Histogram
          const Text(
            'DISTRIBUTION HISTOGRAM (5 BINS)',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            height: 110,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.neutralBorder),
              borderRadius: BorderRadius.circular(4),
              color: Colors.grey.shade50,
            ),
            child: _buildHistogramWidget(),
          ),
        ],
      ),
    );
  }

  Widget _buildHistogramWidget() {
    final bins = _profile.histogramBins;
    if (bins.isEmpty) return const SizedBox();
    final maxBin = bins.reduce(math.max);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: List.generate(bins.length, (idx) {
        final count = bins[idx];
        final fraction = maxBin > 0 ? count / maxBin : 0.0;
        final barHeight = math.max(4.0, fraction * 48.0);

        return Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              '$count',
              style: const TextStyle(
                fontSize: 9,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 2),
            Container(
              width: 32,
              height: barHeight,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.8),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(3),
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Bin ${idx + 1}',
              style: const TextStyle(
                fontSize: 9,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildTextStats() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Text length metrics
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Min Length: ${_profile.minLength ?? 0}',
              style: const TextStyle(fontSize: 12),
            ),
            Text(
              'Max Length: ${_profile.maxLength ?? 0}',
              style: const TextStyle(fontSize: 12),
            ),
            Text(
              'Avg Length: ${_profile.averageLength?.toStringAsFixed(1) ?? '0'}',
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const Text(
          'TOP FREQUENT VALUES',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _profile.topFrequencies.isEmpty
              ? const Center(child: Text('No data values'))
              : ListView.builder(
                  itemCount: _profile.topFrequencies.length,
                  itemBuilder: (context, idx) {
                    final item = _profile.topFrequencies.entries.elementAt(idx);
                    final pct = _profile.filledCount > 0
                        ? (item.value / _profile.filledCount) * 100.0
                        : 0.0;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                item.key,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              Text(
                                '${item.value} (${pct.toStringAsFixed(1)}%)',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: LinearProgressIndicator(
                              value: pct / 100.0,
                              minHeight: 4,
                              backgroundColor: Colors.grey.shade200,
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _statCell(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  String _formatNum(double? numVal) {
    if (numVal == null) return '-';
    if (numVal == numVal.truncateToDouble()) {
      return numVal.toInt().toString();
    }
    return numVal.toStringAsFixed(2);
  }
}
