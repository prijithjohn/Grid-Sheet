import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/domain.dart';
import '../painters/print_page_painter.dart';
import '../services/worksheet_print_service.dart';

/// Full-featured print preview and page setup modal dialog.
///
/// Features authentic Excel-style print settings:
/// - Paper size (Letter, A4, Legal)
/// - Orientation (Portrait, Landscape)
/// - Margin presets (Normal, Narrow, Wide)
/// - Scaling (Actual Size, Fit Sheet on 1 Page, Fit All Columns, Fit All Rows)
/// - Print area selection (Entire Sheet vs Selection)
/// - Sheet options (Gridlines, Row/Column Headings)
/// - Page-by-page interactive preview with page navigation
class PrintPreviewDialog extends StatefulWidget {
  const PrintPreviewDialog({
    super.key,
    required this.state,
    this.initialPrintArea,
    this.onPrint,
  });

  final WorkbookState state;
  final CellRange? initialPrintArea;
  final Future<bool> Function(Worksheet, PageSetupModel)? onPrint;

  static Future<void> show(
    BuildContext context,
    WorkbookState state, {
    CellRange? printArea,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) =>
          PrintPreviewDialog(state: state, initialPrintArea: printArea),
    );
  }

  @override
  State<PrintPreviewDialog> createState() => _PrintPreviewDialogState();
}

class _PrintPreviewDialogState extends State<PrintPreviewDialog> {
  late PageSetupModel _pageSetup;
  late List<PrintPageSlice> _pages;
  int _currentPageIndex = 0;

  @override
  void initState() {
    super.initState();
    _pageSetup = widget.state.activeWorksheet.pageSetup.copy();
    if (widget.initialPrintArea != null) {
      _pageSetup.printArea = widget.initialPrintArea;
      widget.state.updatePageSetup(_pageSetup);
    }
    _recalculatePages();
  }

  void _recalculatePages() {
    _pages = _pageSetup.calculatePages(widget.state.activeWorksheet);
    if (_currentPageIndex >= _pages.length) {
      _currentPageIndex = (_pages.length - 1).clamp(0, _pages.length - 1);
    }
  }

  void _updateSetup(void Function(PageSetupModel) update) {
    final next = _pageSetup.copy();
    update(next);
    try {
      next.validate();
    } on ArgumentError catch (error) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message.toString())));
      return;
    }
    widget.state.updatePageSetup(next);
    setState(() {
      _pageSetup = next;
      _recalculatePages();
    });
  }

  Future<void> _handlePrint() async {
    try {
      final printed =
          await (widget.onPrint?.call(
                widget.state.activeWorksheet,
                _pageSetup.copy(),
              ) ??
              WorksheetPrintService.printWorksheet(
                widget.state.activeWorksheet,
                _pageSetup.copy(),
              ));
      if (printed && mounted) Navigator.of(context).pop();
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Printing failed: $error')));
    }
  }

  Future<void> _showCustomMarginsDialog() async {
    final current = _pageSetup.marginInsets;
    final result = await showDialog<PageMargins>(
      context: context,
      builder: (context) => _CustomMarginsDialog(
        initialMargins: current,
        pageWidth: _pageSetup.pageWidth,
        pageHeight: _pageSetup.pageHeight,
      ),
    );
    if (result != null && mounted) {
      _updateSetup((setup) => setup.setCustomMargins(result));
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeSlice = _pages.isNotEmpty ? _pages[_currentPageIndex] : null;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      backgroundColor: AppColors.canvasWhite,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1040, maxHeight: 720),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Modal Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: AppColors.primaryContainer,
                borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.print,
                    color: AppColors.canvasWhite,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Print Preview — ${widget.state.activeWorksheet.name}',
                    style: const TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.canvasWhite,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(
                      Icons.close,
                      color: AppColors.canvasWhite,
                      size: 20,
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Close Preview',
                  ),
                ],
              ),
            ),

            // Content Area: Settings Sidebar + Page Canvas Preview
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Settings Sidebar
                  Container(
                    width: 300,
                    decoration: const BoxDecoration(
                      color: AppColors.recessedChrome,
                      border: Border(
                        right: BorderSide(color: AppColors.neutralBorder),
                      ),
                    ),
                    padding: const EdgeInsets.all(16),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Primary Print Action Button
                          ElevatedButton.icon(
                            icon: const Icon(Icons.print, size: 18),
                            label: const Text(
                              'Print Document',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.deepGreen,
                              foregroundColor: AppColors.canvasWhite,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              elevation: 1,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            onPressed: _handlePrint,
                          ),
                          const SizedBox(height: 16),
                          const Divider(height: 1),
                          const SizedBox(height: 14),

                          // Print Area Mode
                          _buildSectionTitle('Print Area:'),
                          const SizedBox(height: 4),
                          DropdownButtonFormField<bool>(
                            key: const Key('print_area_selector'),
                            isExpanded: true,
                            initialValue: _pageSetup.printArea != null,
                            decoration: _sidebarInputDecoration(),
                            items: [
                              const DropdownMenuItem(
                                value: false,
                                child: Text('Entire Active Sheet'),
                              ),
                              DropdownMenuItem(
                                value: true,
                                child: Text(
                                  'Selection (${widget.state.selection.activeRange.a1})',
                                ),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                _updateSetup(
                                  (setup) => setup.printArea = val
                                      ? widget.state.selection.activeRange
                                      : null,
                                );
                              }
                            },
                          ),
                          if (_pageSetup.printArea != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Printing ${_pageSetup.printArea!.a1}',
                              key: const Key('print_area_summary'),
                              style: const TextStyle(fontSize: 11),
                            ),
                          ],
                          const SizedBox(height: 12),

                          // Paper Size
                          _buildSectionTitle('Paper Size:'),
                          const SizedBox(height: 4),
                          DropdownButtonFormField<PaperSize>(
                            key: const Key('paper_size'),
                            isExpanded: true,
                            initialValue: _pageSetup.paperSize,
                            decoration: _sidebarInputDecoration(),
                            items: PaperSize.values.map((ps) {
                              return DropdownMenuItem(
                                value: ps,
                                child: Text(ps.label),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                _updateSetup((setup) => setup.paperSize = val);
                              }
                            },
                          ),
                          const SizedBox(height: 12),

                          // Orientation
                          _buildSectionTitle('Orientation:'),
                          const SizedBox(height: 4),
                          DropdownButtonFormField<PageOrientation>(
                            key: const Key('page_orientation'),
                            isExpanded: true,
                            initialValue: _pageSetup.orientation,
                            decoration: _sidebarInputDecoration(),
                            items: PageOrientation.values.map((po) {
                              return DropdownMenuItem(
                                value: po,
                                child: Text(po.label),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                _updateSetup(
                                  (setup) => setup.orientation = val,
                                );
                              }
                            },
                          ),
                          const SizedBox(height: 12),

                          // Margins
                          _buildSectionTitle('Margins:'),
                          const SizedBox(height: 4),
                          DropdownButtonFormField<PageMarginsPreset>(
                            key: const Key('margin_preset'),
                            isExpanded: true,
                            initialValue: _pageSetup.margins,
                            decoration: _sidebarInputDecoration(),
                            items: PageMarginsPreset.values.map((pm) {
                              return DropdownMenuItem(
                                value: pm,
                                child: Text(pm.label),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                if (val == PageMarginsPreset.custom) {
                                  _showCustomMarginsDialog();
                                } else {
                                  _updateSetup((setup) => setup.margins = val);
                                }
                              }
                            },
                          ),
                          if (_pageSetup.margins == PageMarginsPreset.custom)
                            TextButton(
                              key: const Key('edit_custom_margins'),
                              onPressed: _showCustomMarginsDialog,
                              child: const Text('Edit custom margins'),
                            ),
                          const SizedBox(height: 12),

                          _buildSectionTitle('Scale to Fit:'),
                          const SizedBox(height: 4),
                          DropdownButtonFormField<int>(
                            key: const Key('fit_to_width'),
                            isExpanded: true,
                            initialValue: _pageSetup.fitToWidthPages,
                            decoration: _sidebarInputDecoration().copyWith(
                              labelText: 'Width (pages)',
                            ),
                            items: _fitPageOptions(),
                            onChanged: (val) {
                              if (val != null) {
                                _updateSetup(
                                  (setup) => setup.setFitToWidth(val),
                                );
                              }
                            },
                          ),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<int>(
                            key: const Key('fit_to_height'),
                            isExpanded: true,
                            initialValue: _pageSetup.fitToHeightPages,
                            decoration: _sidebarInputDecoration().copyWith(
                              labelText: 'Height (pages)',
                            ),
                            items: _fitPageOptions(),
                            onChanged: (val) {
                              if (val != null) {
                                _updateSetup(
                                  (setup) => setup.setFitToHeight(val),
                                );
                              }
                            },
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _pageSetup.manualScale
                                ? 'Manual scale overrides Width and Height fit.'
                                : 'Scale: ${_pageSetup.scalePercent}%',
                            key: const Key('scale_mode_label'),
                            style: const TextStyle(fontSize: 11),
                          ),
                          Slider(
                            key: const Key('manual_scale'),
                            min: 10,
                            max: 400,
                            divisions: 390,
                            value: _pageSetup.scalePercent.toDouble(),
                            label: '${_pageSetup.scalePercent}%',
                            onChanged: (value) => _updateSetup(
                              (setup) => setup.setManualScale(value.round()),
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Checkboxes
                          Material(
                            color: Colors.transparent,
                            child: CheckboxListTile(
                              value: _pageSetup.showGridlines,
                              title: const Text(
                                'Print Gridlines',
                                style: TextStyle(fontSize: 12),
                              ),
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              onChanged: (val) {
                                _updateSetup(
                                  (setup) => setup.showGridlines = val ?? false,
                                );
                              },
                            ),
                          ),
                          Material(
                            color: Colors.transparent,
                            child: CheckboxListTile(
                              value: _pageSetup.showHeadings,
                              title: const Text(
                                'Print Row & Column Headings',
                                style: TextStyle(fontSize: 12),
                              ),
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              onChanged: (val) {
                                _updateSetup(
                                  (setup) => setup.showHeadings = val ?? false,
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 2. Page Canvas Center View
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final displayScale = math
                            .min(
                              (constraints.maxWidth - 32) /
                                  _pageSetup.pageWidth,
                              (constraints.maxHeight - 32) /
                                  _pageSetup.pageHeight,
                            )
                            .clamp(0.01, 1.0)
                            .toDouble();
                        return Container(
                          color: const Color(0xFF525659),
                          padding: const EdgeInsets.all(16),
                          child: Center(
                            child: activeSlice != null
                                ? Container(
                                    width: _pageSetup.pageWidth * displayScale,
                                    height:
                                        _pageSetup.pageHeight * displayScale,
                                    decoration: const BoxDecoration(
                                      color: AppColors.canvasWhite,
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black26,
                                          blurRadius: 10,
                                          offset: Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: ClipRect(
                                      child: CustomPaint(
                                        painter: PrintPagePainter(
                                          worksheet:
                                              widget.state.activeWorksheet,
                                          setup: _pageSetup,
                                          slice: activeSlice,
                                          totalPages: _pages.length,
                                          displayScale: displayScale,
                                        ),
                                      ),
                                    ),
                                  )
                                : const Text(
                                    'No printable data found on worksheet.',
                                    style: TextStyle(color: Colors.white70),
                                  ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

            // Bottom Navigation & Page Counter
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              decoration: const BoxDecoration(
                color: AppColors.canvasWhite,
                border: Border(top: BorderSide(color: AppColors.neutralBorder)),
              ),
              child: Row(
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.arrow_back, size: 16),
                    label: const Text('Previous'),
                    onPressed: _currentPageIndex > 0
                        ? () => setState(() => _currentPageIndex--)
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Page ${_pages.isNotEmpty ? _currentPageIndex + 1 : 0} of ${_pages.length}',
                    style: const TextStyle(
                      fontFamily: AppTypography.monoFontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.arrow_forward, size: 16),
                    label: const Text('Next'),
                    onPressed: _currentPageIndex < _pages.length - 1
                        ? () => setState(() => _currentPageIndex++)
                        : null,
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Close Preview'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontFamily: AppTypography.uiFontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
    );
  }

  InputDecoration _sidebarInputDecoration() {
    return InputDecoration(
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      filled: true,
      fillColor: AppColors.canvasWhite,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: const BorderSide(color: AppColors.neutralBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: const BorderSide(color: AppColors.neutralBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: const BorderSide(
          color: AppColors.primaryContainer,
          width: 1.5,
        ),
      ),
    );
  }

  List<DropdownMenuItem<int>> _fitPageOptions() => [
    const DropdownMenuItem(value: 0, child: Text('Automatic')),
    for (var pages = 1; pages <= 5; pages++)
      DropdownMenuItem(
        value: pages,
        child: Text('$pages page${pages == 1 ? '' : 's'}'),
      ),
  ];
}

class _CustomMarginsDialog extends StatefulWidget {
  const _CustomMarginsDialog({
    required this.initialMargins,
    required this.pageWidth,
    required this.pageHeight,
  });

  final PageMargins initialMargins;
  final double pageWidth;
  final double pageHeight;

  @override
  State<_CustomMarginsDialog> createState() => _CustomMarginsDialogState();
}

class _CustomMarginsDialogState extends State<_CustomMarginsDialog> {
  final _formKey = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _controllers;

  @override
  void initState() {
    super.initState();
    _controllers = {
      'Top': TextEditingController(text: widget.initialMargins.top.toString()),
      'Bottom': TextEditingController(
        text: widget.initialMargins.bottom.toString(),
      ),
      'Left': TextEditingController(
        text: widget.initialMargins.left.toString(),
      ),
      'Right': TextEditingController(
        text: widget.initialMargins.right.toString(),
      ),
    };
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final values = _controllers.map(
      (key, controller) => MapEntry(key, double.parse(controller.text)),
    );
    if (values['Left']! + values['Right']! >= widget.pageWidth ||
        values['Top']! + values['Bottom']! >= widget.pageHeight) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Margins must leave a printable area.')),
      );
      return;
    }
    Navigator.of(context).pop(
      PageMargins(
        top: values['Top']!,
        bottom: values['Bottom']!,
        left: values['Left']!,
        right: values['Right']!,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Custom Margins (pixels)'),
    content: Form(
      key: _formKey,
      child: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final entry in _controllers.entries)
              TextFormField(
                key: Key('margin_${entry.key.toLowerCase()}'),
                controller: entry.value,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(labelText: entry.key),
                validator: (value) {
                  final margin = double.tryParse(value ?? '');
                  return margin == null || !margin.isFinite || margin < 0
                      ? 'Enter a finite value of 0 or greater'
                      : null;
                },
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
        key: const Key('save_custom_margins'),
        onPressed: _save,
        child: const Text('Apply'),
      ),
    ],
  );
}
