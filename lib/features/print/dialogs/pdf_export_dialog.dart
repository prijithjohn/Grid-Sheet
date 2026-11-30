import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/domain.dart';
import '../services/pdf_export_service.dart';

/// Comprehensive modal dialog for designing, configuring, and exporting PDF reports.
class PdfExportDialog extends StatefulWidget {
  const PdfExportDialog({super.key, required this.state});

  final WorkbookState state;

  /// Displays the PDF Export & Report Designer dialog.
  static Future<void> show(
    BuildContext context, {
    required WorkbookState state,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => PdfExportDialog(state: state),
    );
  }

  @override
  State<PdfExportDialog> createState() => _PdfExportDialogState();
}

class _PdfExportDialogState extends State<PdfExportDialog> {
  PdfExportScope _scope = PdfExportScope.activeSheet;
  PaperSize _paperSize = PaperSize.a4;
  PageOrientation _orientation = PageOrientation.portrait;
  PageMarginsPreset _marginsPreset = PageMarginsPreset.normal;
  PageScalingMode _scalingMode = PageScalingMode.fitToWidth;
  bool _showGridlines = true;
  bool _showHeadings = true;
  bool _showPageNumbers = true;
  late final TextEditingController _headerController;
  late final TextEditingController _footerController;
  bool _isExporting = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _headerController = TextEditingController(
      text: widget.state.activeWorksheet.name,
    );
    _footerController = TextEditingController();
  }

  @override
  void dispose() {
    _headerController.dispose();
    _footerController.dispose();
    super.dispose();
  }

  PdfExportOptions _buildOptions() {
    final range = widget.state.selection.activeRange;
    return PdfExportOptions(
      scope: _scope,
      paperSize: _paperSize,
      orientation: _orientation,
      marginsPreset: _marginsPreset,
      scalingMode: _scalingMode,
      showGridlines: _showGridlines,
      showHeadings: _showHeadings,
      showPageNumbers: _showPageNumbers,
      customHeader: _headerController.text.trim().isEmpty
          ? null
          : _headerController.text.trim(),
      customFooter: _footerController.text.trim().isEmpty
          ? null
          : _footerController.text.trim(),
      selectedRange: _scope == PdfExportScope.selectedRange ? range : null,
    );
  }

  Future<void> _handleExport() async {
    setState(() {
      _isExporting = true;
      _statusMessage = 'Generating PDF...';
    });

    try {
      final options = _buildOptions();
      final bytes = await PdfExportService.generatePdfBytes(
        workbook: widget.state.workbook,
        options: options,
        activeSheetIndex: widget.state.workbook.activeSheetIndex,
      );

      final filename = '${widget.state.activeWorksheet.name}_report.pdf';
      final success = await PdfExportService.saveOrDownloadPdf(
        bytes: bytes,
        filename: filename,
      );

      if (mounted) {
        if (success) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Successfully exported "$filename"'),
              backgroundColor: AppColors.primaryContainer,
            ),
          );
        } else {
          setState(() {
            _isExporting = false;
            _statusMessage = 'Export cancelled or failed.';
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isExporting = false;
          _statusMessage = 'Error: $e';
        });
      }
    }
  }

  Future<void> _handlePrintLayout() async {
    final options = _buildOptions();
    final bytes = await PdfExportService.generatePdfBytes(
      workbook: widget.state.workbook,
      options: options,
      activeSheetIndex: widget.state.workbook.activeSheetIndex,
    );

    if (mounted) {
      await Printing.layoutPdf(
        name: '${widget.state.activeWorksheet.name}.pdf',
        onLayout: (_) => bytes,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final rangeText = widget.state.selection.activeRange.a1;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      backgroundColor: AppColors.canvasWhite,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  const Icon(
                    Icons.picture_as_pdf,
                    size: 22,
                    color: AppColors.primaryContainer,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Direct PDF Export & Report Designer',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppTypography.uiFontFamily,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(height: 1, color: AppColors.neutralBorder),
              const SizedBox(height: 16),

              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Scope
                      const Text(
                        'Export Scope',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('Active Sheet'),
                            selected: _scope == PdfExportScope.activeSheet,
                            onSelected: (_) => setState(
                              () => _scope = PdfExportScope.activeSheet,
                            ),
                          ),
                          ChoiceChip(
                            label: const Text('Entire Workbook'),
                            selected: _scope == PdfExportScope.entireWorkbook,
                            onSelected: (_) => setState(
                              () => _scope = PdfExportScope.entireWorkbook,
                            ),
                          ),
                          ChoiceChip(
                            label: Text('Selected Range ($rangeText)'),
                            selected: _scope == PdfExportScope.selectedRange,
                            onSelected: (_) => setState(
                              () => _scope = PdfExportScope.selectedRange,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Layout Row 1: Paper Size & Orientation
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<PaperSize>(
                              isExpanded: true,
                              initialValue: _paperSize,
                              decoration: const InputDecoration(
                                labelText: 'Paper Size',
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                border: OutlineInputBorder(),
                              ),
                              items: [
                                for (final size in PaperSize.values)
                                  DropdownMenuItem(
                                    value: size,
                                    child: Text(
                                      size.name.toUpperCase(),
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _paperSize = val);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<PageOrientation>(
                              isExpanded: true,
                              initialValue: _orientation,
                              decoration: const InputDecoration(
                                labelText: 'Orientation',
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                border: OutlineInputBorder(),
                              ),
                              items: [
                                for (final o in PageOrientation.values)
                                  DropdownMenuItem(
                                    value: o,
                                    child: Text(
                                      o.label,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _orientation = val);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Layout Row 2: Scaling & Margins
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<PageScalingMode>(
                              isExpanded: true,
                              initialValue: _scalingMode,
                              decoration: const InputDecoration(
                                labelText: 'Scaling',
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                border: OutlineInputBorder(),
                              ),
                              items: [
                                for (final s in PageScalingMode.values)
                                  DropdownMenuItem(
                                    value: s,
                                    child: Text(
                                      s.label,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _scalingMode = val);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<PageMarginsPreset>(
                              isExpanded: true,
                              initialValue: _marginsPreset,
                              decoration: const InputDecoration(
                                labelText: 'Margins',
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                border: OutlineInputBorder(),
                              ),
                              items: [
                                for (final m in PageMarginsPreset.values)
                                  DropdownMenuItem(
                                    value: m,
                                    child: Text(
                                      m.label,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _marginsPreset = val);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Options Checkboxes
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Checkbox(
                                value: _showGridlines,
                                onChanged: (v) =>
                                    setState(() => _showGridlines = v ?? true),
                              ),
                              const Text(
                                'Print Gridlines',
                                style: TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Checkbox(
                                value: _showHeadings,
                                onChanged: (v) =>
                                    setState(() => _showHeadings = v ?? true),
                              ),
                              const Text(
                                'Print Row/Col Headings',
                                style: TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Checkbox(
                                value: _showPageNumbers,
                                onChanged: (v) => setState(
                                  () => _showPageNumbers = v ?? true,
                                ),
                              ),
                              const Text(
                                'Include Page Numbers',
                                style: TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Header & Footer
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _headerController,
                              decoration: const InputDecoration(
                                labelText: 'Header Title',
                                hintText: 'Sheet or Report Title',
                                border: OutlineInputBorder(),
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                              ),
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: _footerController,
                              decoration: const InputDecoration(
                                labelText: 'Footer Note (Optional)',
                                hintText: 'Confidential / Custom Footer',
                                border: OutlineInputBorder(),
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                              ),
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),

                      if (_statusMessage != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _statusMessage!,
                          style: TextStyle(
                            fontSize: 12,
                            color: _statusMessage!.startsWith('Error')
                                ? Colors.red
                                : AppColors.primaryContainer,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),
              const Divider(height: 1, color: AppColors.neutralBorder),
              const SizedBox(height: 12),

              // Action buttons
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.print, size: 16),
                    label: const Text('Print Preview...'),
                    onPressed: _isExporting ? null : _handlePrintLayout,
                  ),
                  ElevatedButton.icon(
                    icon: _isExporting
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.download, size: 16),
                    label: const Text('Export & Save PDF'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryContainer,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _isExporting ? null : _handleExport,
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
