import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/domain.dart';
import '../widgets/sheet_chart_painter.dart';

/// Modal dialog for configuring, previewing, and inserting/editing a spreadsheet chart.
class ChartConfigDialog extends StatefulWidget {
  const ChartConfigDialog({
    super.key,
    required this.state,
    required this.initialRange,
    this.initialType = ChartType.column,
    this.existingChart,
  });

  final WorkbookState state;
  final CellRange initialRange;
  final ChartType initialType;
  final SheetChart? existingChart;

  /// Shows the dialog and creates or updates the chart upon confirmation.
  static Future<SheetChart?> show(
    BuildContext context, {
    required WorkbookState state,
    required CellRange initialRange,
    ChartType initialType = ChartType.column,
    SheetChart? existingChart,
  }) {
    return showDialog<SheetChart>(
      context: context,
      barrierDismissible: true,
      builder: (_) => ChartConfigDialog(
        state: state,
        initialRange: initialRange,
        initialType: initialType,
        existingChart: existingChart,
      ),
    );
  }

  @override
  State<ChartConfigDialog> createState() => _ChartConfigDialogState();
}

class _ChartConfigDialogState extends State<ChartConfigDialog> {
  late ChartType _selectedType;
  late final TextEditingController _rangeController;
  late final TextEditingController _titleController;
  late bool _hasSeriesHeaders;
  late bool _hasCategoryLabels;
  late bool _showLegend;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final chart = widget.existingChart;
    _selectedType = chart?.type ?? widget.initialType;
    _rangeController = TextEditingController(
      text: (chart?.sourceRange ?? widget.initialRange).a1,
    );
    _titleController = TextEditingController(
      text: chart?.title ?? '${_selectedType.displayName} Chart',
    );
    _hasSeriesHeaders = chart?.hasSeriesHeaders ?? true;
    _hasCategoryLabels = chart?.hasCategoryLabels ?? true;
    _showLegend = chart?.showLegend ?? true;
  }

  @override
  void dispose() {
    _rangeController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  CellRange? get _parsedRange {
    final raw = _rangeController.text
        .trim()
        .replaceAll('=', '')
        .replaceAll('\$', '');
    return CellRange.tryParse(raw);
  }

  ChartData get _previewData {
    final range = _parsedRange;
    if (range == null) {
      return const ChartData(
        categories: [],
        series: [],
        validationError: 'Please enter a valid range (e.g. A1:D10).',
      );
    }
    return ChartDataExtractor.extract(
      widget.state.activeWorksheet,
      range,
      hasSeriesHeaders: _hasSeriesHeaders,
      hasCategoryLabels: _hasCategoryLabels,
      type: _selectedType,
    );
  }

  void _onConfirm() {
    final range = _parsedRange;
    if (range == null) {
      setState(() {
        _errorMessage = 'Invalid range. Please use format like A1:D10.';
      });
      return;
    }

    final data = ChartDataExtractor.extract(
      widget.state.activeWorksheet,
      range,
      hasSeriesHeaders: _hasSeriesHeaders,
      hasCategoryLabels: _hasCategoryLabels,
      type: _selectedType,
    );

    if (!data.isValid) {
      setState(() {
        _errorMessage =
            data.validationError ??
            'Cannot generate chart from specified range.';
      });
      return;
    }

    final title = _titleController.text.trim().isNotEmpty
        ? _titleController.text.trim()
        : '${_selectedType.displayName} Chart';

    if (widget.existingChart != null) {
      final updated = widget.existingChart!.copyWith(
        type: _selectedType,
        sourceRange: range,
        title: title,
        hasSeriesHeaders: _hasSeriesHeaders,
        hasCategoryLabels: _hasCategoryLabels,
        showLegend: _showLegend,
      );
      widget.state.updateChart(updated);
      Navigator.of(context).pop(updated);
    } else {
      // Calculate placement: place chart near the selection or at reasonable default
      final topOffset = math.max(
        20.0,
        widget.state.activeWorksheet.getRowOffset(range.bottomRow + 2),
      );
      final leftOffset = math.max(
        20.0,
        widget.state.activeWorksheet.getColumnOffset(range.leftCol),
      );

      final newChart = SheetChart(
        id: 'chart_${DateTime.now().microsecondsSinceEpoch}',
        type: _selectedType,
        sourceRange: range,
        title: title,
        hasSeriesHeaders: _hasSeriesHeaders,
        hasCategoryLabels: _hasCategoryLabels,
        showLegend: _showLegend,
        left: leftOffset,
        top: topOffset,
        width: 480.0,
        height: 290.0,
      );
      widget.state.insertChart(newChart);
      Navigator.of(context).pop(newChart);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existingChart != null;
    final previewData = _previewData;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      elevation: 8,
      child: Container(
        width: 520,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.canvasWhite,
          borderRadius: BorderRadius.circular(8),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Title Header
              Row(
                children: [
                  const Icon(
                    Icons.insert_chart_outlined,
                    color: AppColors.primary,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isEditing ? 'Edit Chart' : 'Insert Chart',
                    style: const TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Chart Type Selector
              const Text(
                'Chart Type',
                style: TextStyle(
                  fontFamily: AppTypography.uiFontFamily,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: ChartType.values.map((type) {
                  final isSelected = type == _selectedType;
                  final icon = switch (type) {
                    ChartType.column => Icons.bar_chart,
                    ChartType.bar => Icons.view_headline,
                    ChartType.line => Icons.show_chart,
                    ChartType.pie => Icons.pie_chart_outline,
                    ChartType.area => Icons.area_chart,
                    ChartType.doughnut => Icons.donut_large,
                    ChartType.scatter => Icons.scatter_plot,
                    ChartType.combo => Icons.multiline_chart,
                  };

                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: InkWell(
                        key: ValueKey('chart_type_${type.name}'),
                        onTap: () {
                          setState(() {
                            _selectedType = type;
                            if (_titleController.text.endsWith('Chart')) {
                              _titleController.text =
                                  '${type.displayName} Chart';
                            }
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.selectionFill
                                : AppColors.recessedChrome,
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.primary
                                  : AppColors.neutralBorder,
                              width: isSelected ? 1.5 : 1.0,
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Column(
                            children: [
                              Icon(
                                icon,
                                color: isSelected
                                    ? AppColors.primary
                                    : AppColors.textSecondary,
                                size: 20,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                type.displayName,
                                style: TextStyle(
                                  fontFamily: AppTypography.uiFontFamily,
                                  fontSize: 11,
                                  fontWeight: isSelected
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: isSelected
                                      ? AppColors.primary
                                      : AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),

              // Source Range & Title Fields in Row
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Data Range',
                          style: TextStyle(
                            fontFamily: AppTypography.uiFontFamily,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        TextField(
                          key: const ValueKey('chart_range_input'),
                          controller: _rangeController,
                          decoration: InputDecoration(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(4),
                              borderSide: const BorderSide(
                                color: AppColors.neutralBorder,
                              ),
                            ),
                            hintText: 'e.g. A1:D10',
                          ),
                          style: const TextStyle(
                            fontFamily: AppTypography.monoFontFamily,
                            fontSize: 12,
                          ),
                          onChanged: (_) =>
                              setState(() => _errorMessage = null),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Chart Title',
                          style: TextStyle(
                            fontFamily: AppTypography.uiFontFamily,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        TextField(
                          key: const ValueKey('chart_title_input'),
                          controller: _titleController,
                          decoration: InputDecoration(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(4),
                              borderSide: const BorderSide(
                                color: AppColors.neutralBorder,
                              ),
                            ),
                          ),
                          style: const TextStyle(
                            fontFamily: AppTypography.uiFontFamily,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Checkbox options
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      key: const ValueKey('chart_headers_checkbox_tap'),
                      onTap: () => setState(
                        () => _hasSeriesHeaders = !_hasSeriesHeaders,
                      ),
                      child: Row(
                        children: [
                          Checkbox(
                            key: const ValueKey('chart_headers_checkbox'),
                            value: _hasSeriesHeaders,
                            activeColor: AppColors.primary,
                            onChanged: (val) =>
                                setState(() => _hasSeriesHeaders = val ?? true),
                          ),
                          const Expanded(
                            child: Text(
                              'First row as headers',
                              style: TextStyle(
                                fontFamily: AppTypography.uiFontFamily,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: InkWell(
                      key: const ValueKey('chart_categories_checkbox_tap'),
                      onTap: () => setState(
                        () => _hasCategoryLabels = !_hasCategoryLabels,
                      ),
                      child: Row(
                        children: [
                          Checkbox(
                            key: const ValueKey('chart_categories_checkbox'),
                            value: _hasCategoryLabels,
                            activeColor: AppColors.primary,
                            onChanged: (val) => setState(
                              () => _hasCategoryLabels = val ?? true,
                            ),
                          ),
                          const Expanded(
                            child: Text(
                              'First col as labels',
                              style: TextStyle(
                                fontFamily: AppTypography.uiFontFamily,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  InkWell(
                    key: const ValueKey('chart_legend_checkbox_tap'),
                    onTap: () => setState(() => _showLegend = !_showLegend),
                    child: Row(
                      children: [
                        Checkbox(
                          key: const ValueKey('chart_legend_checkbox'),
                          value: _showLegend,
                          activeColor: AppColors.primary,
                          onChanged: (val) =>
                              setState(() => _showLegend = val ?? true),
                        ),
                        const Text(
                          'Legend',
                          style: TextStyle(
                            fontFamily: AppTypography.uiFontFamily,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Real-time Preview Area
              Container(
                height: 120,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.recessedChrome,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppColors.neutralBorder),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: previewData.isValid
                      ? CustomPaint(
                          painter: SheetChartPainter(
                            worksheet: widget.state.activeWorksheet,
                            chart: SheetChart(
                              id: 'preview',
                              type: _selectedType,
                              sourceRange: _parsedRange!,
                              title: '',
                              hasSeriesHeaders: _hasSeriesHeaders,
                              hasCategoryLabels: _hasCategoryLabels,
                              showLegend: _showLegend,
                              width: 480,
                              height: 120,
                            ),
                          ),
                        )
                      : Center(
                          child: Text(
                            previewData.validationError ??
                                'No valid data to preview.',
                            style: const TextStyle(
                              fontFamily: AppTypography.uiFontFamily,
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                ),
              ),

              // Error display
              if (_errorMessage != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.errorRed.withAlpha(20),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: AppColors.errorRed.withAlpha(60)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline,
                        size: 16,
                        color: AppColors.errorRed,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            fontFamily: AppTypography.uiFontFamily,
                            color: AppColors.errorRed,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // Action Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    key: const ValueKey('chart_cancel_button'),
                    onPressed: () => Navigator.of(context).pop(null),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    key: const ValueKey('chart_confirm_button'),
                    onPressed: _onConfirm,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    child: Text(isEditing ? 'Save Changes' : 'Insert Chart'),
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
