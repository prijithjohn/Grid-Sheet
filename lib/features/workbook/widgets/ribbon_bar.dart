import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/commands/commands.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/persistence/recent_functions_service.dart';
import '../../../domain/domain.dart';
import '../../charts/dialogs/chart_config_dialog.dart';
import '../../conditional_formatting/dialogs/conditional_format_dialog.dart';
import '../../data_tools/dialogs/data_cleaning_dialog.dart';
import '../../data_tools/dialogs/goal_seek_dialog.dart';
import '../../data_tools/dialogs/subtotal_dialog.dart';
import '../../data_tools/dialogs/column_profiling_dialog.dart';
import '../../pivot/dialogs/create_pivot_dialog.dart';
import '../../data_tools/dialogs/remove_duplicates_dialog.dart';
import '../../data_tools/dialogs/text_to_columns_dialog.dart';
import '../../formula/dialogs/function_assistant_dialog.dart';
import '../../formula/dialogs/defined_names_dialog.dart';
import '../../formula/dialogs/formula_auditing_dialogs.dart';
import '../../filtering/filtering.dart';
import '../../hyperlink/dialogs/hyperlink_dialog.dart';
import '../../notes/dialogs/cell_note_dialog.dart';
import '../../notes/dialogs/cell_comment_dialog.dart';
import '../../notes/dialogs/cell_comments_list_dialog.dart';
import '../../pictures/services/picture_service.dart';
import '../../symbols/dialogs/symbol_dialog.dart';
import '../../tables/dialogs/create_table_dialog.dart';
import '../../validation/dialogs/data_validation_dialog.dart';
import '../../print/dialogs/print_preview_dialog.dart';
import '../../print/dialogs/pdf_export_dialog.dart';
import '../../view/dialogs/zoom_dialog.dart';
import '../../review/dialogs/accessibility_dialog.dart';
import '../../review/dialogs/autocorrect_dialog.dart';
import '../../review/dialogs/protect_sheet_dialog.dart';
import '../../review/dialogs/protect_workbook_dialog.dart';
import '../../review/dialogs/spelling_dialog.dart';
import '../../history/dialogs/version_history_dialog.dart';
import '../../shortcuts/dialogs/keyboard_shortcuts_dialog.dart';
import '../../sorting/dialogs/sort_dialog.dart';
import '../../import_export/dialogs/paste_special_dialog.dart';

/// Authentic Excel-style multi-tab ribbon bar matching Sample.zip screenshots.
///
/// Supports Home, Insert, Page Layout, Formulas, Data, Review, View, Help tabs
/// with 2-row toolbar groups, dropdown menus, working cell styles, borders, formatting,
/// and Backstage integration on the File tab.
class RibbonBar extends StatefulWidget {
  const RibbonBar({
    super.key,
    required this.state,
    this.onFileTap,
    this.onNew,
    this.onOpen,
    this.onSave,
    this.onSaveAs,
    this.onDownload,
    this.onCopy,
    this.onCut,
    this.onPaste,
    this.onPasteSpecial,
    this.onPasteSpecialWithOptions,
    this.onImportCsv,
    this.onExportCsv,
    this.onExportTsv,
    this.onFind,
    this.onReplace,
    this.onSort,
    this.onSortAsc,
    this.onSortDesc,
    this.onToggleFilter,
    this.onColumnFilter,
    this.onClearFilter,
    this.onFillDown,
    this.onFillRight,
    this.onInsertRow,
    this.onDeleteRow,
    this.onInsertCol,
    this.onDeleteCol,
    this.onFreezePanes,
    this.onUnfreezePanes,
    this.onInsertTable,
    this.onInsertPicture,
    this.onInsertShape,
    this.recentFunctionService,
  });

  final WorkbookState state;
  final RecentFunctionsService? recentFunctionService;
  final void Function(ShapeType type)? onInsertShape;
  final VoidCallback? onFileTap;
  final VoidCallback? onNew;
  final VoidCallback? onOpen;
  final VoidCallback? onSave;
  final VoidCallback? onSaveAs;
  final VoidCallback? onDownload;
  final VoidCallback? onCopy;
  final VoidCallback? onCut;
  final VoidCallback? onPaste;
  final VoidCallback? onPasteSpecial;
  final void Function(PasteSpecialOptions)? onPasteSpecialWithOptions;
  final VoidCallback? onImportCsv;
  final VoidCallback? onExportCsv;
  final VoidCallback? onExportTsv;
  final VoidCallback? onFind;
  final VoidCallback? onReplace;
  final VoidCallback? onSort;
  final VoidCallback? onSortAsc;
  final VoidCallback? onSortDesc;
  final VoidCallback? onToggleFilter;
  final VoidCallback? onColumnFilter;
  final VoidCallback? onClearFilter;
  final VoidCallback? onFillDown;
  final VoidCallback? onFillRight;
  final VoidCallback? onInsertRow;
  final VoidCallback? onDeleteRow;
  final VoidCallback? onInsertCol;
  final VoidCallback? onDeleteCol;
  final VoidCallback? onFreezePanes;
  final VoidCallback? onUnfreezePanes;
  final VoidCallback? onInsertTable;
  final VoidCallback? onInsertPicture;

  @override
  State<RibbonBar> createState() => _RibbonBarState();
}

class _RibbonBarState extends State<RibbonBar> {
  int _activeTabIndex = 1;
  bool _isExpanded = true;
  late RecentFunctionsService _recentFunctionService;
  List<String> _recentFunctions = const [];
  CellBorderStyle _activeBorderStyle = CellBorderStyle.thin;
  int _activeBorderColor = 0xFF000000;

  final List<String> _tabs = const [
    'File',
    'Home',
    'Insert',
    'Page Layout',
    'Formulas',
    'Data',
    'Review',
    'View',
    'Help',
  ];

  @override
  void initState() {
    super.initState();
    _recentFunctionService =
        widget.recentFunctionService ?? RecentFunctionsService.shared;
    _recentFunctionService.addListener(_onRecentFunctionsChanged);
    widget.state.addListener(_onStateChanged);
    _loadRecentFunctions();
  }

  @override
  void didUpdateWidget(covariant RibbonBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      oldWidget.state.removeListener(_onStateChanged);
      widget.state.addListener(_onStateChanged);
    }
    if (oldWidget.recentFunctionService != widget.recentFunctionService) {
      _recentFunctionService.removeListener(_onRecentFunctionsChanged);
      _recentFunctionService =
          widget.recentFunctionService ?? RecentFunctionsService.shared;
      _recentFunctionService.addListener(_onRecentFunctionsChanged);
      _loadRecentFunctions();
    }
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    _recentFunctionService.removeListener(_onRecentFunctionsChanged);
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _onRecentFunctionsChanged() {
    if (mounted) {
      setState(() => _recentFunctions = _recentFunctionService.recentFunctions);
    }
  }

  Future<void> _loadRecentFunctions() async {
    try {
      final functions = await _recentFunctionService.load();
      if (mounted) setState(() => _recentFunctions = functions);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text('Could not load recent functions: $error')),
        );
      }
    }
  }

  Future<void> _recordRecentFunction(String functionName) async {
    try {
      await _recentFunctionService.record(functionName);
      if (mounted) {
        setState(
          () => _recentFunctions = _recentFunctionService.recentFunctions,
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text('Could not save recent function: $error')),
        );
      }
    }
  }

  Future<void> _openFunctionAssistant({String? initialFunction}) async {
    await FunctionLibraryWorkflow.showAndInsert(
      context,
      state: widget.state,
      recentFunctions: _recentFunctionService,
      initialFunction: initialFunction,
    );
    if (mounted) {
      setState(() => _recentFunctions = _recentFunctionService.recentFunctions);
    }
  }

  void _triggerAutoSum(String functionName) {
    widget.state.triggerAutoSum(functionName: functionName);
    unawaited(_recordRecentFunction(functionName));
  }

  Future<void> _openDefinedNames({bool openNewName = false}) {
    return DefinedNamesDialog.show(
      context,
      state: widget.state,
      openNewName: openNewName,
    );
  }

  Future<void> _useDefinedNameInFormula() async {
    final names = widget.state.workbook.definedNames
        .where(
          (definedName) =>
              definedName.scopeSheetId == null ||
              definedName.scopeSheetId == widget.state.activeWorksheet.id,
        )
        .toList(growable: false);
    final selectedName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Use in Formula'),
        content: SizedBox(
          width: 360,
          child: names.isEmpty
              ? const Text('No defined names are available in this sheet.')
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final definedName in names)
                      ListTile(
                        title: Text(definedName.name),
                        subtitle: Text(definedName.range.a1),
                        onTap: () =>
                            Navigator.of(context).pop(definedName.name),
                      ),
                  ],
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
    if (selectedName != null) {
      widget.state.insertDefinedName(selectedName);
    }
  }

  Future<void> _createNamesFromSelection() async {
    final options = await showDialog<List<bool>>(
      context: context,
      builder: (context) {
        var top = false;
        var left = false;
        var bottom = false;
        var right = false;
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Create Names from Selection'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Top row'),
                  value: top,
                  onChanged: (value) =>
                      setDialogState(() => top = value ?? false),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Left column'),
                  value: left,
                  onChanged: (value) =>
                      setDialogState(() => left = value ?? false),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Bottom row'),
                  value: bottom,
                  onChanged: (value) =>
                      setDialogState(() => bottom = value ?? false),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Right column'),
                  value: right,
                  onChanged: (value) =>
                      setDialogState(() => right = value ?? false),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () =>
                    Navigator.of(context).pop([top, left, bottom, right]),
                child: const Text('Create'),
              ),
            ],
          ),
        );
      },
    );
    if (options == null || !mounted) return;
    try {
      final created = widget.state.createNamesFromSelection(
        fromTopRow: options[0],
        fromLeftColumn: options[1],
        fromBottomRow: options[2],
        fromRightColumn: options[3],
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Created ${created.length} defined name(s).')),
      );
    } on ArgumentError catch (error) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message.toString())));
    }
  }

  Future<void> _showFormulaError() async {
    var cell = widget.state.activeCell;
    if (cell?.computedValue is! ErrorCellValue) {
      if (!widget.state.findNextFormulaError()) {
        await showDialog<void>(
          context: context,
          builder: (context) => const AlertDialog(
            title: Text('Error Checking'),
            content: Text('No formula errors were found on this worksheet.'),
          ),
        );
        return;
      }
      cell = widget.state.activeCell;
    }
    if (cell?.computedValue case ErrorCellValue(:final error)) {
      final address = widget.state.activeCellAddress;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Error at $address'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                error.code,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Text(error.description),
              if (cell!.isFormula) ...[
                const SizedBox(height: 8),
                SelectableText(cell.rawInput),
              ],
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    }
  }

  void _toggleExpanded() {
    setState(() {
      _isExpanded = !_isExpanded;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.recessedChrome,
        border: Border(
          bottom: BorderSide(color: AppColors.neutralBorder, width: 1),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Ribbon Tab Header Strip
          SizedBox(
            height: AppDimensions.ribbonTabHeight,
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (int i = 0; i < _tabs.length; i++)
                          _RibbonTabHeader(
                            label: _tabs[i],
                            isActive: _activeTabIndex == i,
                            isFile: i == 0,
                            onTap: () {
                              if (i == 0) {
                                if (widget.onFileTap != null) {
                                  widget.onFileTap!();
                                } else {
                                  setState(() {
                                    _activeTabIndex = 0;
                                    _isExpanded = true;
                                  });
                                }
                              } else if (_activeTabIndex == i) {
                                _toggleExpanded();
                              } else {
                                setState(() {
                                  _activeTabIndex = i;
                                  _isExpanded = true;
                                });
                              }
                            },
                          ),
                      ],
                    ),
                  ),
                ),

                // Collapse / Pin ribbon toggle button
                IconButton(
                  icon: Icon(
                    _isExpanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    size: 16,
                    color: AppColors.textSecondary,
                  ),
                  tooltip: _isExpanded
                      ? 'Collapse Ribbon (Ctrl+F1)'
                      : 'Pin Ribbon (Ctrl+F1)',
                  onPressed: _toggleExpanded,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                ),
                const SizedBox(width: 4),
              ],
            ),
          ),

          // 2. Ribbon Action Panel
          if (_isExpanded)
            Container(
              width: double.infinity,
              height: 64,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: const BoxDecoration(
                color: AppColors.canvasWhite,
                border: Border(
                  top: BorderSide(color: AppColors.neutralBorder, width: 0.5),
                ),
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: _activeTabIndex == 4
                    ? _buildActionPanel()
                    : SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: _buildActionPanel(),
                      ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildActionPanel() {
    switch (_activeTabIndex) {
      case 0:
        return _buildFileActions();
      case 2:
        return _buildInsertActions();
      case 3:
        return _buildPageLayoutActions();
      case 4:
        return _buildFormulasActions();
      case 5:
        return _buildDataActions();
      case 6:
        return _buildReviewActions();
      case 7:
        return _buildViewActions();
      case 8:
        return _buildHelpActions();
      default:
        return _buildHomeActions();
    }
  }

  // ---------------------------------------------------------------------------
  // HOME TAB
  // ---------------------------------------------------------------------------
  Widget _buildHomeActions() {
    final selection = widget.state.selection;
    final primaryCell = widget.state.activeWorksheet.getCell(
      selection.primaryCell,
    );
    final currentStyle = primaryCell?.style ?? CellStyle.defaultStyle;
    final commonFontFamily = widget.state.getSelectionCommonFontFamily();
    final commonFontSize = widget.state.getSelectionCommonFontSize()?.toInt();
    final isBold = widget.state.getSelectionIsBold();
    final isItalic = widget.state.getSelectionIsItalic();
    final isUnderline = widget.state.getSelectionIsUnderline();
    final isStrikethrough = widget.state.getSelectionIsStrikethrough();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Undo / Redo Quick Cluster
        _RibbonGroup(
          label: 'History',
          child: Row(
            children: [
              _RibbonSquareButton(
                icon: Icons.undo,
                label: 'Undo',
                tooltip: 'Undo (Ctrl+Z)',
                enabled: widget.state.canUndo,
                onPressed: widget.state.canUndo ? widget.state.undo : null,
              ),
              _RibbonSquareButton(
                icon: Icons.redo,
                label: 'Redo',
                tooltip: 'Redo (Ctrl+Y)',
                enabled: widget.state.canRedo,
                onPressed: widget.state.canRedo ? widget.state.redo : null,
              ),
            ],
          ),
        ),

        const _RibbonGroupDivider(),

        // Clipboard Group: Paste (Large) + Cut/Copy/Painter (Stacked)
        _RibbonGroup(
          label: 'Clipboard',
          child: Row(
            children: [
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _RibbonSmallButton(
                    icon: Icons.content_paste,
                    label: 'Paste',
                    tooltip: 'Paste (Ctrl+V)',
                    onPressed: widget.onPaste,
                  ),
                  PopupMenuButton<String>(
                    key: const Key('paste_special_menu'),
                    tooltip: 'Paste Special Options',
                    color: AppColors.canvasWhite,
                    padding: EdgeInsets.zero,
                    offset: const Offset(0, 20),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Special',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Icon(
                            Icons.arrow_drop_down,
                            size: 14,
                            color: AppColors.textPrimary,
                          ),
                        ],
                      ),
                    ),
                    itemBuilder: (ctx) => [
                      const PopupMenuItem(
                        value: 'formulas',
                        child: Text(
                          'Paste Formulas',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'values',
                        child: Text(
                          'Paste Values',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'formats',
                        child: Text(
                          'Paste Formats',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'widths',
                        child: Text(
                          'Paste Column Widths',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'transpose',
                        child: Text(
                          'Transpose',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      const PopupMenuDivider(height: 8),
                      const PopupMenuItem(
                        value: 'dialog',
                        child: Text(
                          'Paste Special... (Ctrl+Alt+V)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                    onSelected: (val) {
                      switch (val) {
                        case 'formulas':
                          widget.onPasteSpecialWithOptions?.call(
                            const PasteSpecialOptions(
                              type: PasteSpecialType.formulas,
                            ),
                          );
                          break;
                        case 'values':
                          widget.onPasteSpecialWithOptions?.call(
                            const PasteSpecialOptions(
                              type: PasteSpecialType.valuesOnly,
                            ),
                          );
                          break;
                        case 'formats':
                          widget.onPasteSpecialWithOptions?.call(
                            const PasteSpecialOptions(
                              type: PasteSpecialType.formats,
                            ),
                          );
                          break;
                        case 'widths':
                          widget.onPasteSpecialWithOptions?.call(
                            const PasteSpecialOptions(
                              type: PasteSpecialType.columnWidths,
                            ),
                          );
                          break;
                        case 'transpose':
                          widget.onPasteSpecialWithOptions?.call(
                            const PasteSpecialOptions(
                              type: PasteSpecialType.all,
                              transpose: true,
                            ),
                          );
                          break;
                        case 'dialog':
                          if (widget.onPasteSpecial != null) {
                            widget.onPasteSpecial!();
                          } else {
                            PasteSpecialDialog.show(context).then((options) {
                              if (options != null) {
                                widget.onPasteSpecialWithOptions?.call(options);
                              }
                            });
                          }
                          break;
                      }
                    },
                  ),
                ],
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _RibbonSmallButton(
                    icon: Icons.content_cut,
                    label: 'Cut',
                    tooltip: 'Cut (Ctrl+X)',
                    onPressed: widget.onCut,
                  ),
                  _RibbonSmallButton(
                    icon: Icons.content_copy,
                    label: 'Copy',
                    tooltip: 'Copy (Ctrl+C)',
                    onPressed: widget.onCopy,
                  ),
                ],
              ),
            ],
          ),
        ),

        const _RibbonGroupDivider(),

        // Font Group: 2 Rows (Family, Size, Increase, Decrease | Bold, Italic, Underline, Strikethrough, Borders, Fill, Color)
        _RibbonGroup(
          label: 'Font',
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Row 1: Font Family, Font Size, Increase/Decrease Size
              Row(
                children: [
                  _buildFontFamilyDropdown(commonFontFamily),
                  const SizedBox(width: 4),
                  _buildFontSizeDropdown(commonFontSize),
                  const SizedBox(width: 4),
                  _RibbonIconOnlyButton(
                    icon: Icons.text_increase,
                    tooltip: 'Increase Font Size',
                    onPressed: () {
                      widget.state.applyStyleToSelection(
                        (s) => s.copyWith(
                          fontSize: (s.fontSize + 1).clamp(8.0, 72.0),
                        ),
                      );
                    },
                  ),
                  _RibbonIconOnlyButton(
                    icon: Icons.text_decrease,
                    tooltip: 'Decrease Font Size',
                    onPressed: () {
                      widget.state.applyStyleToSelection(
                        (s) => s.copyWith(
                          fontSize: (s.fontSize - 1).clamp(8.0, 72.0),
                        ),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 1),
              // Row 2: Bold, Italic, Underline, Strikethrough, Border, Fill Color, Font Color
              Row(
                children: [
                  _RibbonToggleIconButton(
                    icon: Icons.format_bold,
                    label: 'Bold',
                    tooltip: 'Bold (Ctrl+B)',
                    isActive: isBold,
                    onPressed: widget.state.toggleSelectionBold,
                  ),
                  _RibbonToggleIconButton(
                    icon: Icons.format_italic,
                    label: 'Italic',
                    tooltip: 'Italic (Ctrl+I)',
                    isActive: isItalic,
                    onPressed: widget.state.toggleSelectionItalic,
                  ),
                  _RibbonToggleIconButton(
                    icon: Icons.format_underlined,
                    label: 'Underline',
                    tooltip: 'Underline (Ctrl+U)',
                    isActive: isUnderline,
                    onPressed: widget.state.toggleSelectionUnderline,
                  ),
                  _RibbonToggleIconButton(
                    icon: Icons.format_strikethrough,
                    label: 'Strikethrough',
                    tooltip: 'Strikethrough',
                    isActive: isStrikethrough,
                    onPressed: widget.state.toggleSelectionStrikethrough,
                  ),
                  const SizedBox(width: 2),
                  _buildBordersDropdown(),
                  const SizedBox(width: 2),
                  _buildFillColorDropdown(currentStyle.fillColor),
                  const SizedBox(width: 2),
                  _buildTextColorDropdown(currentStyle.textColor),
                ],
              ),
            ],
          ),
        ),

        const _RibbonGroupDivider(),

        // Alignment Group
        _RibbonGroup(
          label: 'Alignment',
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Row 1: Top, Middle, Bottom, Orientation
              Row(
                children: [
                  _RibbonToggleIconButton(
                    icon: Icons.vertical_align_top,
                    tooltip: 'Top Align',
                    isActive:
                        currentStyle.verticalAlignment ==
                        CellVerticalAlignment.top,
                    onPressed: () => widget.state.applyStyleToSelection(
                      (s) => s.copyWith(
                        verticalAlignment: CellVerticalAlignment.top,
                      ),
                    ),
                  ),
                  _RibbonToggleIconButton(
                    icon: Icons.vertical_align_center,
                    tooltip: 'Middle Align',
                    isActive:
                        currentStyle.verticalAlignment ==
                        CellVerticalAlignment.middle,
                    onPressed: () => widget.state.applyStyleToSelection(
                      (s) => s.copyWith(
                        verticalAlignment: CellVerticalAlignment.middle,
                      ),
                    ),
                  ),
                  _RibbonToggleIconButton(
                    icon: Icons.vertical_align_bottom,
                    tooltip: 'Bottom Align',
                    isActive:
                        currentStyle.verticalAlignment ==
                        CellVerticalAlignment.bottom,
                    onPressed: () => widget.state.applyStyleToSelection(
                      (s) => s.copyWith(
                        verticalAlignment: CellVerticalAlignment.bottom,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _RibbonToggleIconButton(
                    icon: Icons.wrap_text,
                    label: 'Wrap Text',
                    tooltip: 'Wrap Text',
                    isActive: currentStyle.isWrapped,
                    onPressed: () => widget.state.applyStyleToSelection(
                      (s) => s.copyWith(isWrapped: !s.isWrapped),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 1),
              // Row 2: Align Left, Center, Align Right
              Row(
                children: [
                  _RibbonToggleIconButton(
                    icon: Icons.format_align_left,
                    tooltip: 'Align Left',
                    isActive:
                        currentStyle.horizontalAlignment ==
                        CellHorizontalAlignment.left,
                    onPressed: () => widget.state.applyStyleToSelection(
                      (s) => s.copyWith(
                        horizontalAlignment: CellHorizontalAlignment.left,
                      ),
                    ),
                  ),
                  _RibbonToggleIconButton(
                    icon: Icons.format_align_center,
                    tooltip: 'Align Center',
                    isActive:
                        currentStyle.horizontalAlignment ==
                        CellHorizontalAlignment.center,
                    onPressed: () => widget.state.applyStyleToSelection(
                      (s) => s.copyWith(
                        horizontalAlignment: CellHorizontalAlignment.center,
                      ),
                    ),
                  ),
                  _RibbonToggleIconButton(
                    icon: Icons.format_align_right,
                    tooltip: 'Align Right',
                    isActive:
                        currentStyle.horizontalAlignment ==
                        CellHorizontalAlignment.right,
                    onPressed: () => widget.state.applyStyleToSelection(
                      (s) => s.copyWith(
                        horizontalAlignment: CellHorizontalAlignment.right,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _buildMergeMenu(),
                ],
              ),
            ],
          ),
        ),

        const _RibbonGroupDivider(),

        // Number Formatting Group
        _RibbonGroup(
          label: 'Number',
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildNumberFormatDropdown(currentStyle.numberFormat.type),
              const SizedBox(height: 1),
              Row(
                children: [
                  _RibbonIconOnlyButton(
                    icon: Icons.attach_money,
                    tooltip: 'Currency Format',
                    onPressed: () => widget.state.applyStyleToSelection(
                      (s) => s.copyWith(
                        numberFormat: const CellNumberFormat(
                          type: NumberFormatType.currency,
                        ),
                      ),
                    ),
                  ),
                  _RibbonIconOnlyButton(
                    icon: Icons.percent,
                    tooltip: 'Percent Format',
                    onPressed: () => widget.state.applyStyleToSelection(
                      (s) => s.copyWith(
                        numberFormat: const CellNumberFormat(
                          type: NumberFormatType.percentage,
                        ),
                      ),
                    ),
                  ),
                  _RibbonIconOnlyButton(
                    icon: Icons.format_quote,
                    tooltip: 'Comma Style (Thousands)',
                    onPressed: () => widget.state.applyStyleToSelection(
                      (s) => s.copyWith(
                        numberFormat: s.numberFormat.copyWith(
                          useThousandsSeparator: true,
                        ),
                      ),
                    ),
                  ),
                  _RibbonIconOnlyButton(
                    icon: Icons.arrow_left,
                    tooltip: 'Increase Decimal',
                    onPressed: () => widget.state.applyStyleToSelection(
                      (s) => s.copyWith(
                        numberFormat: s.numberFormat.copyWith(
                          decimalPlaces: (s.numberFormat.decimalPlaces + 1)
                              .clamp(0, 10),
                        ),
                      ),
                    ),
                  ),
                  _RibbonIconOnlyButton(
                    icon: Icons.arrow_right,
                    tooltip: 'Decrease Decimal',
                    onPressed: () => widget.state.applyStyleToSelection(
                      (s) => s.copyWith(
                        numberFormat: s.numberFormat.copyWith(
                          decimalPlaces: (s.numberFormat.decimalPlaces - 1)
                              .clamp(0, 10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const _RibbonGroupDivider(),

        // Styles Group: Conditional Formatting, Format Table, Cell Styles
        _RibbonGroup(
          label: 'Styles',
          child: Row(
            children: [
              _buildConditionalFormattingMenu(),
              _buildCellStylesMenu(),
            ],
          ),
        ),

        const _RibbonGroupDivider(),

        // Cells Group: Insert, Delete, Format
        _RibbonGroup(
          label: 'Cells',
          child: Row(
            children: [
              _buildInsertCellsMenu(),
              _buildDeleteCellsMenu(),
              _buildFormatMenu(),
            ],
          ),
        ),

        const _RibbonGroupDivider(),

        // Editing Group: AutoSum, Fill, Clear, Sort/Filter, Find/Select
        _RibbonGroup(
          label: 'Editing',
          child: Row(
            children: [
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _RibbonSmallButton(
                    icon: Icons.functions,
                    label: 'AutoSum',
                    tooltip: 'AutoSum (=SUM(...))',
                    onPressed: () => _triggerAutoSum('SUM'),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Fill Series',
                    color: AppColors.canvasWhite,
                    offset: const Offset(0, 24),
                    itemBuilder: (ctx) => [
                      const PopupMenuItem(
                        value: 'down',
                        child: Row(
                          children: [
                            Icon(
                              Icons.arrow_downward,
                              size: 16,
                              color: AppColors.textPrimary,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Fill Down (Ctrl+D)',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'right',
                        child: Row(
                          children: [
                            Icon(
                              Icons.arrow_forward,
                              size: 16,
                              color: AppColors.textPrimary,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Fill Right (Ctrl+R)',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'flash',
                        child: Row(
                          children: [
                            Icon(
                              Icons.flash_on,
                              size: 16,
                              color: AppColors.textPrimary,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Flash Fill (Ctrl+E)',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    onSelected: (val) {
                      if (val == 'down') {
                        (widget.onFillDown ?? widget.state.fillDownSelection)
                            .call();
                      } else if (val == 'right') {
                        (widget.onFillRight ?? widget.state.fillRightSelection)
                            .call();
                      } else if (val == 'flash') {
                        widget.state.flashFill();
                      }
                    },
                    child: const _RibbonSmallButton(
                      icon: Icons.arrow_downward,
                      label: 'Fill Down',
                      tooltip: 'Fill Series (Down / Right)',
                    ),
                  ),
                ],
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _RibbonSmallButton(
                    icon: Icons.clear_all,
                    label: 'Clear',
                    tooltip: 'Clear Selected Cells (Delete)',
                    onPressed: widget.state.clearSelection,
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Sort & Filter Options',
                    color: AppColors.canvasWhite,
                    offset: const Offset(0, 24),
                    itemBuilder: (ctx) => [
                      const PopupMenuItem(
                        value: 'sort_asc',
                        child: Row(
                          children: [
                            Icon(
                              Icons.arrow_upward,
                              size: 16,
                              color: AppColors.textPrimary,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Sort A to Z',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'sort_desc',
                        child: Row(
                          children: [
                            Icon(
                              Icons.arrow_downward,
                              size: 16,
                              color: AppColors.textPrimary,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Sort Z to A',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'sort_custom',
                        child: Row(
                          children: [
                            Icon(
                              Icons.sort,
                              size: 16,
                              color: AppColors.textPrimary,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Custom Sort...',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const PopupMenuDivider(height: 8),
                      PopupMenuItem(
                        value: 'filter_toggle',
                        child: Row(
                          children: [
                            Icon(
                              widget.state.activeWorksheet.filter != null
                                  ? Icons.filter_alt
                                  : Icons.filter_alt_outlined,
                              size: 16,
                              color: AppColors.textPrimary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              widget.state.activeWorksheet.filter != null
                                  ? 'Filter (Active)'
                                  : 'Filter',
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'filter_clear',
                        child: Row(
                          children: [
                            Icon(
                              Icons.filter_alt_off,
                              size: 16,
                              color: AppColors.textPrimary,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Clear Filter',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'filter_reapply',
                        child: Row(
                          children: [
                            Icon(
                              Icons.refresh,
                              size: 16,
                              color: AppColors.textPrimary,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Reapply Filter',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    onSelected: (val) {
                      switch (val) {
                        case 'sort_asc':
                          widget.onSortAsc?.call();
                          break;
                        case 'sort_desc':
                          widget.onSortDesc?.call();
                          break;
                        case 'sort_custom':
                          if (widget.onSort != null) {
                            widget.onSort!();
                          } else {
                            SortDialog.show(context, state: widget.state);
                          }
                          break;
                        case 'filter_toggle':
                          if (widget.onToggleFilter != null) {
                            widget.onToggleFilter!();
                          } else {
                            widget.state.toggleFilter();
                          }
                          break;
                        case 'filter_clear':
                          if (widget.onClearFilter != null) {
                            widget.onClearFilter!();
                          } else {
                            widget.state.clearAllFilters();
                          }
                          break;
                        case 'filter_reapply':
                          widget.state.reapplyFilters();
                          break;
                      }
                    },
                    child: const _RibbonSmallButton(
                      icon: Icons.sort,
                      label: 'Sort & Filter',
                      tooltip: 'Sort & Filter Options',
                    ),
                  ),
                ],
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _RibbonSmallButton(
                    icon: Icons.search,
                    label: 'Find',
                    tooltip: 'Find (Ctrl+F)',
                    onPressed: widget.onFind,
                  ),
                  _RibbonSmallButton(
                    icon: Icons.find_replace,
                    label: 'Replace',
                    tooltip: 'Replace (Ctrl+H)',
                    onPressed: widget.onReplace,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // INSERT TAB
  // ---------------------------------------------------------------------------
  Widget _buildInsertActions() {
    return Row(
      children: [
        _RibbonGroup(
          label: 'Tables',
          child: Row(
            children: [
              _RibbonLargeButton(
                icon: Icons.table_chart,
                label: 'Table',
                tooltip: 'Create Table from Selection',
                onPressed: widget.onInsertTable ?? _showCreateTableDialog,
              ),
              _RibbonLargeButton(
                icon: Icons.pivot_table_chart,
                label: 'PivotTable',
                tooltip: 'Insert PivotTable to summarize data',
                enabled: true,
                onPressed: () => CreatePivotDialog.show(context, widget.state),
              ),
              _RibbonLargeButton(
                icon: Icons.auto_graph,
                label: 'PivotChart',
                tooltip: 'Insert PivotTable with linked Chart',
                enabled: true,
                onPressed: () => CreatePivotDialog.show(
                  context,
                  widget.state,
                  forceIncludeChart: true,
                ),
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Illustrations',
          child: Row(
            children: [
              _RibbonSmallButton(
                icon: Icons.image_outlined,
                label: 'Pictures',
                tooltip: 'Insert Pictures',
                onPressed: widget.onInsertPicture ?? _onInsertPicture,
                enabled: true,
              ),
              _buildShapesButton(),
              const _RibbonSmallButton(
                icon: Icons.smart_toy_outlined,
                label: 'Icons',
                tooltip: 'Insert Icons',
                onPressed: null,
                enabled: false,
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Charts',
          child: Row(
            children: [
              _RibbonLargeButton(
                icon: Icons.bar_chart,
                label: 'Column',
                tooltip: 'Insert Column Chart',
                onPressed: () => _showInsertChartDialog(ChartType.column),
                enabled: true,
              ),
              _RibbonLargeButton(
                icon: Icons.view_headline,
                label: 'Bar',
                tooltip: 'Insert Bar Chart',
                onPressed: () => _showInsertChartDialog(ChartType.bar),
                enabled: true,
              ),
              _RibbonLargeButton(
                icon: Icons.show_chart,
                label: 'Line',
                tooltip: 'Insert Line Chart',
                onPressed: () => _showInsertChartDialog(ChartType.line),
                enabled: true,
              ),
              _RibbonLargeButton(
                icon: Icons.pie_chart_outline,
                label: 'Pie',
                tooltip: 'Insert Pie Chart',
                onPressed: () => _showInsertChartDialog(ChartType.pie),
                enabled: true,
              ),
              _RibbonLargeButton(
                icon: Icons.area_chart,
                label: 'Area',
                tooltip: 'Insert Area Chart',
                onPressed: () => _showInsertChartDialog(ChartType.area),
                enabled: true,
              ),
              _RibbonLargeButton(
                icon: Icons.donut_large,
                label: 'Doughnut',
                tooltip: 'Insert Doughnut Chart',
                onPressed: () => _showInsertChartDialog(ChartType.doughnut),
                enabled: true,
              ),
              _RibbonLargeButton(
                icon: Icons.scatter_plot,
                label: 'Scatter',
                tooltip: 'Insert Scatter Chart (X-Y)',
                onPressed: () => _showInsertChartDialog(ChartType.scatter),
                enabled: true,
              ),
              _RibbonLargeButton(
                icon: Icons.multiline_chart,
                label: 'Combo',
                tooltip: 'Insert Combo Chart (Column + Line)',
                onPressed: () => _showInsertChartDialog(ChartType.combo),
                enabled: true,
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Links & Notes',
          child: Row(
            children: [
              _RibbonLargeButton(
                icon: Icons.link,
                label: 'Link',
                tooltip: 'Insert Hyperlink (Ctrl+K)',
                onPressed: () => HyperlinkDialog.show(context, widget.state),
                enabled: true,
              ),
              _RibbonLargeButton(
                icon: Icons.comment_outlined,
                label: 'Note',
                tooltip: 'Insert Cell Note (Shift+F2)',
                onPressed: () => CellNoteDialog.show(context, widget.state),
                enabled: true,
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Symbols',
          child: Row(
            children: [
              _RibbonLargeButton(
                icon: Icons.emoji_symbols,
                label: 'Symbol',
                tooltip: 'Insert Symbol',
                onPressed: () => SymbolDialog.show(context, widget.state),
                enabled: true,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _showCreateTableDialog() async {
    final sheet = widget.state.activeWorksheet;
    var range = widget.state.selection.activeRange;
    if (range.isSingleCell) {
      final maxCol = sheet.maxPopulatedCol;
      final maxRow = sheet.maxPopulatedRow;
      if (maxCol >= 0 && maxRow >= 0) {
        range = CellRange.fromBounds(
          topRow: 0,
          bottomRow: maxRow,
          leftCol: 0,
          rightCol: maxCol,
        );
      }
    }

    final config = await CreateTableDialog.show(
      context,
      state: widget.state,
      initialRange: range,
      initialHasHeaders: true,
    );

    if (config != null && mounted) {
      try {
        widget.state.createTable(
          range: config.range,
          hasHeaders: config.hasHeaders,
        );
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: AppColors.errorRed,
          ),
        );
      }
    }
  }

  Future<void> _showInsertChartDialog(ChartType type) async {
    final sheet = widget.state.activeWorksheet;
    var range = widget.state.selection.activeRange;

    // If single cell, check if sheet has a contiguous populated data block
    if (range.isSingleCell) {
      final active = widget.state.selection.primaryCell;
      final maxCol = sheet.maxPopulatedCol;
      final maxRow = sheet.maxPopulatedRow;
      if (maxCol >= active.col &&
          maxRow >= active.row &&
          maxCol >= 0 &&
          maxRow >= 0) {
        range = CellRange.fromBounds(
          topRow: 0,
          bottomRow: math.max(1, maxRow),
          leftCol: 0,
          rightCol: math.max(1, maxCol),
        );
      }
    }

    await ChartConfigDialog.show(
      context,
      state: widget.state,
      initialRange: range,
      initialType: type,
    );
  }

  Future<void> _onInsertPicture() async {
    await PictureService.pickAndInsertPicture(widget.state);
  }

  // ---------------------------------------------------------------------------
  // PAGE LAYOUT TAB
  // ---------------------------------------------------------------------------
  void _updatePageSetup(void Function(PageSetupModel) update) {
    final setup = widget.state.activeWorksheet.pageSetup.copy();
    update(setup);
    widget.state.updatePageSetup(setup);
  }

  void _showPagePreview() {
    PrintPreviewDialog.show(context, widget.state);
  }

  Future<void> _showScaleDialog() async {
    final currentScale = widget.state.activeWorksheet.pageSetup.scalePercent;
    var scale = currentScale;
    final selectedScale = await showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Print scale'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$scale%'),
                Slider(
                  min: 10,
                  max: 400,
                  divisions: 390,
                  value: scale.toDouble(),
                  label: '$scale%',
                  onChanged: (value) => setDialogState(() {
                    scale = value.round();
                  }),
                ),
                const Text(
                  'Manual scale sets Width and Height to Automatic.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, scale),
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
    if (selectedScale != null) {
      _updatePageSetup((setup) => setup.setManualScale(selectedScale));
    }
  }

  void _setPrintArea(CellRange? range) {
    _updatePageSetup((setup) => setup.printArea = range);
  }

  Widget _buildPageLayoutActions() {
    final setup = widget.state.activeWorksheet.pageSetup;
    return Row(
      children: [
        _RibbonGroup(
          label: 'Page Setup',
          child: Row(
            children: [
              _RibbonLargeButton(
                icon: Icons.print_outlined,
                label: 'Print',
                tooltip: 'Preview and print the active worksheet',
                onPressed: _showPagePreview,
                enabled: true,
              ),
              _RibbonLargeButton(
                icon: Icons.picture_as_pdf,
                label: 'Export PDF',
                tooltip: 'Direct PDF Export & Report Designer',
                onPressed: () =>
                    PdfExportDialog.show(context, state: widget.state),
                enabled: true,
              ),
              _RibbonLargeButton(
                icon: Icons.aspect_ratio,
                label: 'Margins',
                tooltip: 'Set page margins',
                onPressed: _showPagePreview,
                enabled: true,
              ),
              _RibbonLargeButton(
                icon: Icons.screen_rotation,
                label: 'Orientation',
                tooltip: 'Set page orientation',
                onPressed: _showPagePreview,
                enabled: true,
              ),
              _RibbonLargeButton(
                icon: Icons.photo_size_select_actual_outlined,
                label: 'Size',
                tooltip: 'Set paper size',
                onPressed: _showPagePreview,
                enabled: true,
              ),
              PopupMenuButton<String>(
                tooltip: 'Manage print area',
                onSelected: (value) {
                  if (value == 'set') {
                    _setPrintArea(widget.state.selection.activeRange);
                  } else if (value == 'clear') {
                    _setPrintArea(null);
                  } else {
                    _showPagePreview();
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'set',
                    child: Text(
                      'Set area to ${widget.state.selection.activeRange.a1}',
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'preview',
                    child: Text('View print area'),
                  ),
                  if (setup.printArea != null)
                    const PopupMenuItem(
                      value: 'clear',
                      child: Text('Clear print area'),
                    ),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.crop, size: 18),
                      const SizedBox(height: 1),
                      Text(
                        setup.printArea == null
                            ? 'Print Area'
                            : 'Area ${setup.printArea!.a1}',
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        style: AppTypography.ribbonLargeButtonLabel,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Scale to Fit',
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildFitMenu(
                'Width',
                setup.fitToWidthPages,
                (pages) =>
                    _updatePageSetup((current) => current.setFitToWidth(pages)),
              ),
              _buildFitMenu(
                'Height',
                setup.fitToHeightPages,
                (pages) => _updatePageSetup(
                  (current) => current.setFitToHeight(pages),
                ),
              ),
              TextButton(
                key: const Key('ribbon_scale_button'),
                style: TextButton.styleFrom(
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: _showScaleDialog,
                child: Text(
                  'Scale ${setup.manualScale ? '${setup.scalePercent}%' : 'Auto'}',
                  style: const TextStyle(fontSize: 10),
                ),
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Sheet Options',
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildSheetOption(
                    'Gridlines View',
                    widget.state.activeWorksheet.showGridlines,
                    (value) => widget.state.updateViewOptions(
                      gridlines: value ?? false,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildSheetOption(
                    'Gridlines Print',
                    setup.showGridlines,
                    (value) => _updatePageSetup(
                      (current) => current.showGridlines = value ?? false,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildSheetOption(
                    'Headings View',
                    widget.state.activeWorksheet.showHeadings,
                    (value) => widget.state.updateViewOptions(
                      headings: value ?? false,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildSheetOption(
                    'Headings Print',
                    setup.showHeadings,
                    (value) => _updatePageSetup(
                      (current) => current.showHeadings = value ?? false,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSheetOption(
    String label,
    bool value,
    ValueChanged<bool?> onChanged,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: const TextStyle(fontSize: 9)),
        _buildMiniCheckbox(value, onChanged),
      ],
    );
  }

  Widget _buildFitMenu(
    String dimension,
    int currentPages,
    ValueChanged<int> onSelected,
  ) {
    return PopupMenuButton<int>(
      tooltip: 'Fit to $dimension',
      onSelected: onSelected,
      itemBuilder: (context) => [
        const PopupMenuItem(value: 0, child: Text('Automatic')),
        for (var pages = 1; pages <= 5; pages++)
          PopupMenuItem(
            value: pages,
            child: Text('$pages page${pages == 1 ? '' : 's'}'),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$dimension: ${currentPages == 0 ? 'Auto' : currentPages}',
              style: const TextStyle(fontSize: 11),
            ),
            const Icon(Icons.arrow_drop_down, size: 16),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // FORMULAS TAB
  // ---------------------------------------------------------------------------
  Widget _buildFormulasActions() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (!width.isFinite || width >= 1600) {
          return _buildFullFormulaActions();
        }
        if (width >= 1100) return _buildCompactFormulaActions();
        return _buildNarrowFormulaActions(width);
      },
    );
  }

  Widget _buildFullFormulaActions() {
    return Row(
      children: [
        _RibbonGroup(
          label: 'Function Library',
          child: Row(
            children: [
              _RibbonLargeButton(
                width: 76,
                icon: Icons.functions,
                label: 'Insert Function',
                tooltip: 'Insert Formula Function (Shift+F3)',
                onPressed: () => _openFunctionAssistant(),
              ),
              const SizedBox(width: 4),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _RibbonSmallButton(
                        icon: Icons.functions,
                        label: 'AutoSum',
                        tooltip: 'Insert a formula for the detected range',
                        onPressed: () => _triggerAutoSum('SUM'),
                      ),
                      const SizedBox(width: 2),
                      PopupMenuButton<String>(
                        key: const Key('autosum_options'),
                        tooltip: 'Choose an AutoSum function',
                        padding: EdgeInsets.zero,
                        onSelected: (value) {
                          if (value == 'MORE_FUNCTIONS') {
                            _openFunctionAssistant();
                          } else {
                            _triggerAutoSum(value);
                          }
                        },
                        itemBuilder: (context) => [
                          for (final name in const [
                            'SUM',
                            'AVERAGE',
                            'COUNT',
                            'MAX',
                            'MIN',
                          ])
                            PopupMenuItem(value: name, child: Text(name)),
                          const PopupMenuDivider(),
                          const PopupMenuItem(
                            value: 'MORE_FUNCTIONS',
                            child: Text('More Functions...'),
                          ),
                        ],
                        child: const SizedBox(
                          width: 20,
                          height: 20,
                          child: Icon(Icons.arrow_drop_down, size: 18),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  PopupMenuButton<String>(
                    key: const Key('recent_functions_menu'),
                    tooltip: 'Recently inserted functions',
                    padding: EdgeInsets.zero,
                    onSelected: (name) {
                      if (name.isNotEmpty) {
                        _openFunctionAssistant(initialFunction: name);
                      }
                    },
                    itemBuilder: (context) => _recentFunctions.isEmpty
                        ? [
                            const PopupMenuItem(
                              enabled: false,
                              value: '',
                              child: Text('No recently used functions'),
                            ),
                          ]
                        : _recentFunctions
                              .map(
                                (name) => PopupMenuItem(
                                  value: name,
                                  child: Text(name),
                                ),
                              )
                              .toList(growable: false),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.history, size: 13),
                          SizedBox(width: 4),
                          Text('Recently Used'),
                          Icon(Icons.arrow_drop_down, size: 16),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 3),
              for (final category in FormulaFunctionCategory.values) ...[
                _buildFunctionCategoryButton(category),
                const SizedBox(width: 2),
              ],
              _RibbonLargeButton(
                width: 76,
                icon: Icons.search,
                label: 'More Functions',
                tooltip: 'Search all supported formula functions',
                onPressed: () => _openFunctionAssistant(),
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Defined Names',
          child: Row(
            children: [
              _RibbonLargeButton(
                width: 76,
                icon: Icons.bookmarks_outlined,
                label: 'Name Manager',
                tooltip: 'View, edit, and remove defined names',
                onPressed: () => _openDefinedNames(),
              ),
              _RibbonLargeButton(
                width: 76,
                icon: Icons.bookmark_add_outlined,
                label: 'Define Name',
                tooltip: 'Define a name for the selected range',
                onPressed: () => _openDefinedNames(openNewName: true),
              ),
              _RibbonLargeButton(
                width: 76,
                icon: Icons.input,
                label: 'Use in Formula',
                tooltip: 'Insert a defined name into the formula being edited',
                onPressed: _useDefinedNameInFormula,
              ),
              _RibbonLargeButton(
                width: 76,
                icon: Icons.table_view_outlined,
                label: 'Create from Selection',
                tooltip: 'Create names from selected row or column labels',
                onPressed: _createNamesFromSelection,
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Calculation',
          child: Row(
            children: [
              PopupMenuButton<CalculationMode>(
                key: const Key('calculation_options'),
                tooltip: 'Calculation Options',
                onSelected: widget.state.setCalculationMode,
                itemBuilder: (context) => [
                  for (final mode in CalculationMode.values)
                    PopupMenuItem(
                      value: mode,
                      child: Row(
                        children: [
                          SizedBox(
                            width: 22,
                            child: widget.state.calculationMode == mode
                                ? const Icon(Icons.check, size: 16)
                                : null,
                          ),
                          Text(
                            mode == CalculationMode.automatic
                                ? 'Automatic'
                                : 'Manual',
                          ),
                        ],
                      ),
                    ),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.tune, size: 18),
                      const SizedBox(height: 2),
                      Text(
                        widget.state.calculationMode ==
                                CalculationMode.automatic
                            ? 'Automatic'
                            : 'Manual',
                        style: AppTypography.ribbonLargeButtonLabel,
                      ),
                    ],
                  ),
                ),
              ),
              _RibbonLargeButton(
                width: 76,
                icon: Icons.refresh,
                label: 'Calculate Now',
                tooltip: 'Recalculate all formulas (F9)',
                onPressed: widget.state.recalculate,
              ),
              _RibbonLargeButton(
                width: 76,
                icon: Icons.calculate,
                label: 'Calculate Sheet',
                tooltip: 'Recalculate formulas on the active worksheet',
                onPressed: widget.state.recalculateSheet,
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Formula Auditing',
          child: Row(
            children: [
              _RibbonLargeButton(
                width: 76,
                icon: Icons.functions,
                label: widget.state.activeWorksheet.showFormulas
                    ? 'Hide Formulas'
                    : 'Show Formulas',
                tooltip: 'Toggle formula text in the worksheet grid',
                onPressed: () => widget.state.setShowFormulas(
                  !widget.state.activeWorksheet.showFormulas,
                ),
              ),
              _RibbonLargeButton(
                width: 76,
                icon: Icons.arrow_back,
                label: 'Trace Precedents',
                tooltip: 'Show cells referenced by the selected formula',
                enabled: widget.state.activeCell?.isFormula ?? false,
                onPressed: widget.state.tracePrecedents,
              ),
              _RibbonLargeButton(
                width: 76,
                icon: Icons.arrow_forward,
                label: 'Trace Dependents',
                tooltip: 'Show formulas that depend on the selected cell',
                onPressed: widget.state.traceDependents,
              ),
              _RibbonLargeButton(
                width: 76,
                icon: Icons.clear,
                label: 'Remove Arrows',
                tooltip: 'Clear formula trace arrows',
                enabled: widget.state.formulaTraceOrigin != null,
                onPressed: widget.state.clearFormulaTraces,
              ),
              _RibbonLargeButton(
                width: 76,
                icon: Icons.error_outline,
                label: 'Error Checking',
                tooltip: 'Find the next formula error on this worksheet',
                onPressed: _showFormulaError,
              ),
              _RibbonLargeButton(
                width: 76,
                icon: Icons.fact_check_outlined,
                label: 'Evaluate Formula',
                tooltip: 'Evaluate the selected formula',
                enabled: widget.state.activeCell?.isFormula ?? false,
                onPressed: () =>
                    FormulaEvaluationDialog.show(context, state: widget.state),
              ),
              _RibbonLargeButton(
                width: 76,
                icon: Icons.add_task,
                label: 'Add to Watch',
                tooltip: 'Watch the selected cell as it changes',
                onPressed: widget.state.addActiveCellToWatch,
              ),
              _RibbonLargeButton(
                width: 76,
                icon: Icons.visibility_outlined,
                label: 'Watch Window',
                tooltip: 'View and manage watched cells',
                onPressed: () =>
                    WatchWindowDialog.show(context, state: widget.state),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCompactFormulaActions() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _RibbonGroup(
          label: 'Function Library',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _RibbonLargeButton(
                width: 76,
                icon: Icons.functions,
                label: 'Insert Function',
                tooltip: 'Insert Formula Function (Shift+F3)',
                onPressed: () => _openFunctionAssistant(),
              ),
              _RibbonSmallButton(
                icon: Icons.functions,
                label: 'AutoSum',
                tooltip: 'Insert a formula for the detected range',
                onPressed: () => _triggerAutoSum('SUM'),
              ),
              _RibbonLargeButton(
                width: 76,
                icon: Icons.search,
                label: 'More Functions',
                tooltip: 'Search all supported formula functions',
                onPressed: () => _openFunctionAssistant(),
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Defined Names',
          child: _RibbonLargeButton(
            width: 76,
            icon: Icons.bookmarks_outlined,
            label: 'Name Manager',
            tooltip: 'View, edit, and remove defined names',
            onPressed: () => _openDefinedNames(),
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Calculation',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildCalculationOptionsButton(),
              _RibbonLargeButton(
                width: 76,
                icon: Icons.refresh,
                label: 'Calculate Now',
                tooltip: 'Recalculate all formulas (F9)',
                onPressed: widget.state.recalculate,
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Formula Auditing',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildShowFormulasButton(),
              _RibbonLargeButton(
                width: 76,
                icon: Icons.error_outline,
                label: 'Error Checking',
                tooltip: 'Find the next formula error on this worksheet',
                onPressed: _showFormulaError,
              ),
              _RibbonLargeButton(
                width: 76,
                icon: Icons.visibility_outlined,
                label: 'Watch Window',
                tooltip: 'View and manage watched cells',
                onPressed: () =>
                    WatchWindowDialog.show(context, state: widget.state),
              ),
            ],
          ),
        ),
        _buildFormulaOverflowButton(),
      ],
    );
  }

  Widget _buildNarrowFormulaActions(double width) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _RibbonLargeButton(
          width: 76,
          icon: Icons.functions,
          label: 'Insert Function',
          tooltip: 'Insert Formula Function (Shift+F3)',
          onPressed: () => _openFunctionAssistant(),
        ),
        if (width >= 420) ...[
          _RibbonLargeButton(
            width: 76,
            icon: Icons.functions,
            label: 'AutoSum',
            tooltip: 'Insert a formula for the detected range',
            onPressed: () => _triggerAutoSum('SUM'),
          ),
          _buildShowFormulasButton(),
        ],
        _buildFormulaOverflowButton(),
      ],
    );
  }

  Widget _buildShowFormulasButton() {
    return _RibbonLargeButton(
      width: 76,
      icon: Icons.functions,
      label: widget.state.activeWorksheet.showFormulas
          ? 'Hide Formulas'
          : 'Show Formulas',
      tooltip: 'Toggle formula text in the worksheet grid',
      onPressed: () => widget.state.setShowFormulas(
        !widget.state.activeWorksheet.showFormulas,
      ),
    );
  }

  Widget _buildCalculationOptionsButton() {
    return PopupMenuButton<CalculationMode>(
      key: const Key('calculation_options'),
      tooltip: 'Calculation Options',
      onSelected: widget.state.setCalculationMode,
      itemBuilder: (context) => [
        for (final mode in CalculationMode.values)
          PopupMenuItem(
            value: mode,
            child: Row(
              children: [
                SizedBox(
                  width: 22,
                  child: widget.state.calculationMode == mode
                      ? const Icon(Icons.check, size: 16)
                      : null,
                ),
                Text(
                  mode == CalculationMode.automatic ? 'Automatic' : 'Manual',
                ),
              ],
            ),
          ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.tune, size: 18),
            const SizedBox(height: 2),
            Text(
              widget.state.calculationMode == CalculationMode.automatic
                  ? 'Automatic'
                  : 'Manual',
              style: AppTypography.ribbonLargeButtonLabel,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFormulaOverflowButton() {
    return PopupMenuButton<String>(
      key: const Key('formula_overflow_menu'),
      tooltip: 'More Formula Actions',
      onSelected: _handleFormulaOverflowAction,
      itemBuilder: (context) => _formulaOverflowItems(),
      child: const SizedBox(
        width: 72,
        height: 58,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.more_horiz, size: 18),
            SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('More', style: AppTypography.ribbonLargeButtonLabel),
                Icon(Icons.arrow_drop_down, size: 14),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<PopupMenuEntry<String>> _formulaOverflowItems() {
    final items = <PopupMenuEntry<String>>[];
    void addHeader(String title) {
      if (items.isNotEmpty) items.add(const PopupMenuDivider());
      items.add(
        PopupMenuItem(
          enabled: false,
          value: 'header:$title',
          child: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      );
    }

    void addAction(String value, String label, {bool enabled = true}) {
      items.add(
        PopupMenuItem(value: value, enabled: enabled, child: Text(label)),
      );
    }

    addHeader('Function Library');
    addAction('insertFunction', 'Insert Function...');
    for (final name in const ['SUM', 'AVERAGE', 'COUNT', 'MAX', 'MIN']) {
      addAction('autoSum:$name', 'AutoSum: $name');
    }
    if (_recentFunctions.isEmpty) {
      items.add(
        const PopupMenuItem(
          enabled: false,
          value: 'noRecentFunctions',
          child: Text('No recently used functions'),
        ),
      );
    } else {
      for (final name in _recentFunctions) {
        addAction('recent:$name', 'Recently Used: $name');
      }
    }
    for (final category in FormulaFunctionCategory.values) {
      final functions = FunctionRegistry.supportedMetadata.where(
        (metadata) => metadata.category == category,
      );
      for (final metadata in functions) {
        addAction(
          'function:${metadata.name}',
          '${category.label}: ${metadata.name}',
        );
      }
    }
    addAction('moreFunctions', 'More Functions...');

    addHeader('Defined Names');
    addAction('nameManager', 'Name Manager');
    addAction('defineName', 'Define Name...');
    addAction('useName', 'Use in Formula...');
    addAction('createNames', 'Create from Selection...');

    addHeader('Calculation');
    addAction(
      'mode:automatic',
      widget.state.calculationMode == CalculationMode.automatic
          ? '✓ Automatic'
          : 'Automatic',
    );
    addAction(
      'mode:manual',
      widget.state.calculationMode == CalculationMode.manual
          ? '✓ Manual'
          : 'Manual',
    );
    addAction('calculateNow', 'Calculate Now');
    addAction('calculateSheet', 'Calculate Sheet');

    addHeader('Formula Auditing');
    addAction(
      'showFormulas',
      widget.state.activeWorksheet.showFormulas
          ? 'Hide Formulas'
          : 'Show Formulas',
    );
    addAction(
      'tracePrecedents',
      'Trace Precedents',
      enabled: widget.state.activeCell?.isFormula ?? false,
    );
    addAction('traceDependents', 'Trace Dependents');
    addAction('removeArrows', 'Remove Arrows');
    addAction('errorChecking', 'Error Checking');
    addAction(
      'evaluateFormula',
      'Evaluate Formula',
      enabled: widget.state.activeCell?.isFormula ?? false,
    );
    addAction('addToWatch', 'Add to Watch');
    addAction('watchWindow', 'Watch Window');
    return items;
  }

  void _handleFormulaOverflowAction(String action) {
    if (action.startsWith('function:') || action.startsWith('recent:')) {
      _openFunctionAssistant(initialFunction: action.split(':').last);
      return;
    }
    switch (action) {
      case 'insertFunction':
      case 'moreFunctions':
        _openFunctionAssistant();
        break;
      case 'autoSum':
        _triggerAutoSum('SUM');
        break;
      case 'nameManager':
        _openDefinedNames();
        break;
      case 'defineName':
        _openDefinedNames(openNewName: true);
        break;
      case 'useName':
        _useDefinedNameInFormula();
        break;
      case 'createNames':
        _createNamesFromSelection();
        break;
      case 'mode:automatic':
        widget.state.setCalculationMode(CalculationMode.automatic);
        break;
      case 'mode:manual':
        widget.state.setCalculationMode(CalculationMode.manual);
        break;
      case 'calculateNow':
        widget.state.recalculate();
        break;
      case 'calculateSheet':
        widget.state.recalculateSheet();
        break;
      case 'showFormulas':
        widget.state.setShowFormulas(
          !widget.state.activeWorksheet.showFormulas,
        );
        break;
      case 'tracePrecedents':
        widget.state.tracePrecedents();
        break;
      case 'traceDependents':
        widget.state.traceDependents();
        break;
      case 'removeArrows':
        widget.state.clearFormulaTraces();
        break;
      case 'errorChecking':
        _showFormulaError();
        break;
      case 'evaluateFormula':
        FormulaEvaluationDialog.show(context, state: widget.state);
        break;
      case 'addToWatch':
        widget.state.addActiveCellToWatch();
        break;
      case 'watchWindow':
        WatchWindowDialog.show(context, state: widget.state);
        break;
      default:
        if (action.startsWith('autoSum:')) {
          _triggerAutoSum(action.split(':').last);
        }
    }
  }

  Widget _buildFunctionCategoryButton(FormulaFunctionCategory category) {
    final functions = FunctionRegistry.supportedMetadata
        .where((metadata) => metadata.category == category)
        .toList(growable: false);
    if (functions.isEmpty) return const SizedBox.shrink();

    final icon = switch (category) {
      FormulaFunctionCategory.logical => Icons.rule,
      FormulaFunctionCategory.mathAndTrig => Icons.calculate_outlined,
      FormulaFunctionCategory.statistical => Icons.bar_chart,
      FormulaFunctionCategory.text => Icons.text_fields,
    };

    return PopupMenuButton<String>(
      key: Key('function_category_${category.name}'),
      tooltip: '${category.label} functions',
      onSelected: (name) => _openFunctionAssistant(initialFunction: name),
      itemBuilder: (context) => functions
          .map(
            (metadata) =>
                PopupMenuItem(value: metadata.name, child: Text(metadata.name)),
          )
          .toList(growable: false),
      child: SizedBox(
        width: 72,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 18, color: AppColors.textPrimary),
                  const Icon(
                    Icons.arrow_drop_down,
                    size: 14,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                category.label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.ribbonLargeButtonLabel,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // DATA TAB
  // ---------------------------------------------------------------------------
  Widget _buildDataActions() {
    final sheet = widget.state.activeWorksheet;
    final isFiltered = sheet.filter != null;

    return Row(
      children: [
        _RibbonGroup(
          label: 'Get & Transform',
          child: Row(
            children: [
              _RibbonLargeButton(
                icon: Icons.upload_file,
                label: 'From Text/CSV',
                tooltip: 'Import CSV / TSV File',
                onPressed: widget.onImportCsv,
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Sort & Filter',
          child: Row(
            children: [
              _RibbonSquareButton(
                icon: Icons.arrow_upward,
                label: 'Sort A-Z',
                tooltip: 'Sort Range Ascending',
                onPressed: widget.onSortAsc,
              ),
              _RibbonSquareButton(
                icon: Icons.arrow_downward,
                label: 'Sort Z-A',
                tooltip: 'Sort Range Descending',
                onPressed: widget.onSortDesc,
              ),
              _RibbonSquareButton(
                icon: Icons.sort,
                label: 'Sort...',
                tooltip: 'Custom Multi-column Sort...',
                onPressed: widget.onSort,
              ),
              _RibbonSquareButton(
                icon: isFiltered ? Icons.filter_alt : Icons.filter_alt_outlined,
                label: isFiltered ? 'Filter On' : 'Filter',
                tooltip: 'Toggle Tabular Filter on Range',
                onPressed: widget.onToggleFilter ?? widget.state.toggleFilter,
              ),
              _RibbonSquareButton(
                icon: Icons.filter_list,
                label: 'Column...',
                tooltip: 'Filter the selected column by values or criteria',
                onPressed:
                    widget.onColumnFilter ??
                    () => ColumnFilterDialog.show(
                      context,
                      state: widget.state,
                      colIndex: widget.state.selection.primaryCell.col,
                    ),
              ),
              _RibbonSquareButton(
                icon: Icons.filter_alt_off,
                label: 'Clear',
                tooltip: 'Clear All Filters',
                enabled: isFiltered,
                onPressed: widget.onClearFilter ?? widget.state.clearAllFilters,
              ),
              _RibbonSquareButton(
                icon: Icons.refresh,
                label: 'Reapply',
                tooltip: 'Reapply active filter criteria',
                enabled: isFiltered,
                onPressed: widget.state.reapplyFilters,
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Data Tools',
          child: Row(
            children: [
              _RibbonLargeButton(
                icon: Icons.call_split,
                label: 'Text to Columns',
                tooltip: 'Split delimited text into adjacent columns',
                onPressed: () =>
                    TextToColumnsDialog.show(context, state: widget.state),
              ),
              _RibbonLargeButton(
                icon: Icons.filter_alt,
                label: 'Remove Duplicates',
                tooltip: 'Remove duplicate rows from the selected range',
                onPressed: () =>
                    RemoveDuplicatesDialog.show(context, state: widget.state),
              ),
              _RibbonLargeButton(
                icon: Icons.fact_check_outlined,
                label: 'Data Validation',
                tooltip: 'Configure Data Validation Rules',
                onPressed: () =>
                    DataValidationDialog.show(context, widget.state),
                enabled: true,
              ),
              _RibbonLargeButton(
                icon: Icons.flash_on,
                label: 'Flash Fill',
                tooltip: 'Automatically fill in values by pattern (Ctrl+E)',
                onPressed: () => widget.state.flashFill(),
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Data Cleaning',
          child: Row(
            children: [
              _RibbonLargeButton(
                icon: Icons.cleaning_services_outlined,
                label: 'Clean Data...',
                tooltip: 'Trim spaces, remove control characters, or convert numbers',
                onPressed: () =>
                    DataCleaningDialog.show(context, state: widget.state),
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Forecast',
          child: Row(
            children: [
              _RibbonLargeButton(
                icon: Icons.tune,
                label: 'Goal Seek...',
                tooltip: 'What-If Analysis: Find the right input for the value you want',
                onPressed: () => GoalSeekDialog.show(context, widget.state),
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Outline',
          child: Row(
            children: [
              PopupMenuButton<String>(
                tooltip: 'Group selected rows or columns',
                onSelected: (val) {
                  final sel = widget.state.selection.activeRange;
                  if (val == 'rows') {
                    widget.state.executeCommand(
                      GroupRowsCommand(
                        worksheet: widget.state.activeWorksheet,
                        startRow: sel.topRow,
                        endRow: sel.bottomRow,
                      ),
                    );
                  } else {
                    widget.state.executeCommand(
                      GroupColumnsCommand(
                        worksheet: widget.state.activeWorksheet,
                        startCol: sel.leftCol,
                        endCol: sel.rightCol,
                      ),
                    );
                  }
                  widget.state.recalculateSheet();
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'rows', child: Text('Group Rows')),
                  PopupMenuItem(value: 'cols', child: Text('Group Columns')),
                ],
                child: const _RibbonLargeButton(
                  icon: Icons.unfold_more,
                  label: 'Group',
                  tooltip: 'Group rows or columns into outline hierarchy',
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Ungroup rows or columns',
                onSelected: (val) {
                  final sel = widget.state.selection.activeRange;
                  if (val == 'rows') {
                    widget.state.executeCommand(
                      UngroupRowsCommand(
                        worksheet: widget.state.activeWorksheet,
                        startRow: sel.topRow,
                        endRow: sel.bottomRow,
                      ),
                    );
                  } else if (val == 'cols') {
                    widget.state.executeCommand(
                      UngroupColumnsCommand(
                        worksheet: widget.state.activeWorksheet,
                        startCol: sel.leftCol,
                        endCol: sel.rightCol,
                      ),
                    );
                  } else {
                    widget.state.activeWorksheet.outline.clear();
                  }
                  widget.state.recalculateSheet();
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'rows', child: Text('Ungroup Rows')),
                  PopupMenuItem(value: 'cols', child: Text('Ungroup Columns')),
                  PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'clear',
                    child: Text('Clear All Outline'),
                  ),
                ],
                child: const _RibbonLargeButton(
                  icon: Icons.unfold_less,
                  label: 'Ungroup',
                  tooltip: 'Ungroup rows or columns from outline',
                ),
              ),
              _RibbonLargeButton(
                icon: Icons.functions,
                label: 'Subtotal...',
                tooltip: 'Insert category subtotals and outline groups',
                onPressed: () => SubtotalDialog.show(context, widget.state),
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Analysis',
          child: Row(
            children: [
              _RibbonLargeButton(
                icon: Icons.analytics_outlined,
                label: 'Data\nProfile',
                tooltip: 'Data Profiling & Column Statistics',
                onPressed: () =>
                    ColumnProfilingDialog.show(context, widget.state),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // REVIEW TAB
  // ---------------------------------------------------------------------------
  Widget _buildReviewActions() {
    final worksheet = widget.state.activeWorksheet;
    final coordinate = widget.state.selection.primaryCell;
    final activeComment = worksheet.getComment(coordinate);
    final activeNote = worksheet.getNote(coordinate);
    final hasWorkbookComments = widget.state.workbook.sheets.any(
      (sheet) => sheet.comments.isNotEmpty,
    );
    final hasActiveComment = activeComment != null;
    final hasActiveNote = activeNote != null;
    final isSheetProtected = widget.state.isCurrentSheetProtected;
    final isWbProtected = widget.state.isWorkbookProtected;

    return Row(
      children: [
        _RibbonGroup(
          label: 'Proofing',
          child: Row(
            children: [
              _RibbonLargeButton(
                icon: Icons.spellcheck,
                label: 'Spelling',
                tooltip: 'Check Spelling (F7)',
                onPressed: () => SpellingDialog.show(context, widget.state),
              ),
              _RibbonLargeButton(
                icon: Icons.auto_fix_high,
                label: 'AutoCorrect',
                tooltip: 'AutoCorrect Options',
                onPressed: () => AutoCorrectDialog.show(context, widget.state),
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Accessibility',
          child: Row(
            children: [
              _RibbonLargeButton(
                icon: Icons.accessibility_new,
                label: 'Check\nAccessibility',
                tooltip: 'Check workbook for accessibility issues',
                onPressed: () =>
                    AccessibilityDialog.show(context, widget.state),
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Workbook Stats',
          child: Row(
            children: [
              _RibbonLargeButton(
                icon: Icons.analytics_outlined,
                label: 'Statistics',
                tooltip: 'Workbook Statistics',
                onPressed: () {
                  final cells =
                      widget.state.activeWorksheet.populatedCells.length;
                  final sheets = widget.state.sheets.length;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Workbook: $sheets sheets, $cells populated cells.',
                      ),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Comments',
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _RibbonSmallButton(
                    icon: Icons.add_comment_outlined,
                    label: 'New Comment',
                    tooltip: 'Add or edit a comment on the selected cell',
                    onPressed: () =>
                        CellCommentDialog.show(context, state: widget.state),
                  ),
                  _RibbonSmallButton(
                    icon: Icons.delete_outline,
                    label: 'Delete Comment',
                    tooltip: 'Delete the selected cell comment',
                    enabled: hasActiveComment,
                    onPressed: hasActiveComment
                        ? () => widget.state.removeComment(coordinate)
                        : null,
                  ),
                  _RibbonSmallButton(
                    icon: Icons.arrow_upward,
                    label: 'Previous Comment',
                    tooltip: 'Select the previous comment in this workbook',
                    enabled: hasWorkbookComments,
                    onPressed: hasWorkbookComments
                        ? () => widget.state.navigateComment(next: false)
                        : null,
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _RibbonSmallButton(
                    icon: Icons.arrow_downward,
                    label: 'Next Comment',
                    tooltip: 'Select the next comment in this workbook',
                    enabled: hasWorkbookComments,
                    onPressed: hasWorkbookComments
                        ? () => widget.state.navigateComment(next: true)
                        : null,
                  ),
                  _RibbonSmallButton(
                    icon: Icons.visibility,
                    label: 'Show All Comments',
                    tooltip: 'Open the list of all workbook comments',
                    enabled: hasWorkbookComments,
                    onPressed: hasWorkbookComments
                        ? () =>
                              CellCommentsListDialog.show(context, widget.state)
                        : null,
                  ),
                  _RibbonSmallButton(
                    icon:
                        widget.state.isCommentVisible(worksheet.id, coordinate)
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    label:
                        widget.state.isCommentVisible(worksheet.id, coordinate)
                        ? 'Hide Comment'
                        : 'Show Comment',
                    tooltip: 'Show or hide the selected cell comment',
                    enabled: hasActiveComment,
                    onPressed: hasActiveComment
                        ? () => widget.state.toggleCommentVisibility(
                            worksheet.id,
                            coordinate,
                          )
                        : null,
                  ),
                ],
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Notes',
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _RibbonSmallButton(
                    icon: Icons.note_add_outlined,
                    label: 'Insert Note',
                    tooltip: 'Insert or edit a note on the selected cell',
                    onPressed: () => CellNoteDialog.show(context, widget.state),
                  ),
                  _RibbonSmallButton(
                    icon: Icons.edit_note,
                    label: 'Edit Note',
                    tooltip: 'Edit the selected cell note',
                    enabled: hasActiveNote,
                    onPressed: hasActiveNote
                        ? () => CellNoteDialog.show(context, widget.state)
                        : null,
                  ),
                  _RibbonSmallButton(
                    icon: Icons.delete_outline,
                    label: 'Delete Note',
                    tooltip: 'Delete the selected cell note',
                    enabled: hasActiveNote,
                    onPressed: hasActiveNote
                        ? () => widget.state.removeNote(coordinate)
                        : null,
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _RibbonSmallButton(
                    icon: widget.state.isNoteVisible(worksheet.id, coordinate)
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    label: widget.state.isNoteVisible(worksheet.id, coordinate)
                        ? 'Hide Note'
                        : 'Show Note',
                    tooltip: 'Show or hide the selected cell note',
                    enabled: hasActiveNote,
                    onPressed: hasActiveNote
                        ? () => widget.state.toggleNoteVisibility(
                            worksheet.id,
                            coordinate,
                          )
                        : null,
                  ),
                ],
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Protect',
          child: Row(
            children: [
              _RibbonLargeButton(
                icon: isSheetProtected ? Icons.lock : Icons.lock_open_outlined,
                label: isSheetProtected ? 'Unprotect\nSheet' : 'Protect\nSheet',
                tooltip: 'Protect or unprotect the active sheet',
                onPressed: () => ProtectSheetDialog.show(context, widget.state),
              ),
              _RibbonLargeButton(
                icon: isWbProtected ? Icons.security : Icons.security_outlined,
                label: isWbProtected
                    ? 'Unprotect\nWorkbook'
                    : 'Protect\nWorkbook',
                tooltip: 'Protect or unprotect the workbook structure',
                onPressed: () =>
                    ProtectWorkbookDialog.show(context, widget.state),
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'History',
          child: Row(
            children: [
              _RibbonLargeButton(
                icon: Icons.history,
                label: 'Version\nHistory',
                tooltip: 'Inspect workbook versions, diffs, and auto-recovery',
                onPressed: () =>
                    VersionHistoryDialog.show(context, widget.state),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // VIEW TAB
  // ---------------------------------------------------------------------------
  Widget _buildViewActions() {
    final sheet = widget.state.activeWorksheet;
    final isFrozen = sheet.frozenRows > 0 || sheet.frozenCols > 0;

    return Row(
      children: [
        _RibbonGroup(
          label: 'Window',
          child: Row(
            children: [
              _RibbonLargeButton(
                icon: Icons.grid_on,
                label: 'Freeze Panes',
                tooltip: 'Freeze rows above and columns left of the selection',
                onPressed:
                    widget.onFreezePanes ??
                    () {
                      final curr = widget.state.selection.primaryCell;
                      widget.state.setFreezePanes(
                        rows: curr.row,
                        cols: curr.col,
                      );
                    },
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _RibbonSmallButton(
                    icon: Icons.horizontal_split,
                    label: 'Freeze Top Row',
                    tooltip: 'Keep top row visible while scrolling',
                    onPressed: () =>
                        widget.state.setFreezePanes(rows: 1, cols: 0),
                  ),
                  _RibbonSmallButton(
                    icon: Icons.view_week_outlined,
                    label: 'Freeze First Column',
                    tooltip: 'Keep first column visible while scrolling',
                    onPressed: () =>
                        widget.state.setFreezePanes(rows: 0, cols: 1),
                  ),
                ],
              ),
              _RibbonLargeButton(
                icon: Icons.grid_off,
                label: 'Unfreeze Panes',
                tooltip: 'Unfreeze all rows and columns',
                enabled: isFrozen,
                onPressed: widget.onUnfreezePanes ?? widget.state.unfreezePanes,
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Show',
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _RibbonSmallButton(
                    icon: sheet.showGridlines ? Icons.grid_on : Icons.grid_off,
                    label: 'Gridlines',
                    tooltip: sheet.showGridlines
                        ? 'Hide worksheet gridlines'
                        : 'Show worksheet gridlines',
                    onPressed: () => widget.state.updateViewOptions(
                      gridlines: !sheet.showGridlines,
                    ),
                  ),
                  _RibbonSmallButton(
                    icon: sheet.showHeadings
                        ? Icons.view_week_outlined
                        : Icons.view_week,
                    label: 'Headings',
                    tooltip: sheet.showHeadings
                        ? 'Hide row and column headings'
                        : 'Show row and column headings',
                    onPressed: () => widget.state.updateViewOptions(
                      headings: !sheet.showHeadings,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _RibbonSmallButton(
                    icon: sheet.showFormulaBar
                        ? Icons.functions
                        : Icons.functions_outlined,
                    label: 'Formula Bar',
                    tooltip: sheet.showFormulaBar
                        ? 'Hide formula bar'
                        : 'Show formula bar',
                    onPressed: () => widget.state.updateViewOptions(
                      formulaBar: !sheet.showFormulaBar,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const _RibbonGroupDivider(),
        _RibbonGroup(
          label: 'Zoom',
          child: Row(
            children: [
              _RibbonLargeButton(
                icon: Icons.zoom_in,
                label: 'Zoom',
                tooltip: 'Choose a zoom level',
                onPressed: () => ZoomDialog.show(context, widget.state),
              ),
              _RibbonLargeButton(
                icon: Icons.zoom_out_map,
                label: '100%',
                tooltip: 'Zoom to 100%',
                onPressed: widget.state.resetZoom,
              ),
              _RibbonLargeButton(
                icon: Icons.fit_screen,
                label: 'Zoom to Selection',
                tooltip: 'Fit the selected range to the grid viewport',
                onPressed: widget.state.zoomToSelection,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // HELP TAB
  // ---------------------------------------------------------------------------
  Widget _buildHelpActions() {
    return Row(
      children: [
        _RibbonGroup(
          label: 'Help & Support',
          child: Row(
            children: [
              _RibbonLargeButton(
                icon: Icons.help_outline,
                label: 'Help',
                tooltip: 'Grid Sheet Documentation',
                onPressed: () {},
              ),
              _RibbonLargeButton(
                icon: Icons.keyboard,
                label: 'Shortcuts',
                tooltip: 'Customize Keyboard Shortcuts',
                onPressed: () => KeyboardShortcutsDialog.show(context),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // FILE TAB (Fallback in ribbon for tests and quick file actions)
  // ---------------------------------------------------------------------------
  Widget _buildFileActions() {
    return Row(
      children: [
        _RibbonActionButton(
          key: const Key('ribbon_file_new_button'),
          icon: Icons.note_add_outlined,
          label: 'New',
          tooltip: 'New Workbook (Ctrl+N)',
          onPressed: widget.onNew,
        ),
        _RibbonActionButton(
          key: const Key('ribbon_file_open_button'),
          icon: Icons.folder_open_outlined,
          label: 'Open',
          tooltip: 'Open Workbook (Ctrl+O)',
          onPressed: widget.onOpen,
        ),
        const _RibbonGroupDivider(),
        _RibbonActionButton(
          key: const Key('ribbon_file_save_button'),
          icon: Icons.save_outlined,
          label: 'Save',
          tooltip: 'Save (Ctrl+S)',
          onPressed: widget.onSave,
        ),
        _RibbonActionButton(
          key: const Key('ribbon_file_save_as_button'),
          icon: Icons.save_as_outlined,
          label: 'Save As',
          tooltip: 'Save As (Ctrl+Shift+S)',
          onPressed: widget.onSaveAs,
        ),
        _RibbonActionButton(
          key: const Key('ribbon_file_download_action_button'),
          icon: Icons.download_outlined,
          label: 'Download',
          tooltip: 'Download Workbook (.xlsx / .gsheet)',
          onPressed: widget.onDownload,
        ),
        const _RibbonGroupDivider(),
        _RibbonActionButton(
          key: const Key('ribbon_file_import_csv_button'),
          icon: Icons.upload_file_outlined,
          label: 'Import CSV',
          tooltip: 'Import CSV / TSV File',
          onPressed: widget.onImportCsv,
        ),
        _RibbonActionButton(
          key: const Key('ribbon_file_export_csv_button'),
          icon: Icons.download_outlined,
          label: 'Export CSV',
          tooltip: 'Export Active Sheet as CSV',
          onPressed: widget.onExportCsv,
        ),
        _RibbonActionButton(
          key: const Key('ribbon_file_export_tsv_button'),
          icon: Icons.table_rows_outlined,
          label: 'Export TSV',
          tooltip: 'Export Active Sheet as TSV',
          onPressed: widget.onExportTsv,
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // HELPER DROPDOWNS & MENUS
  // ---------------------------------------------------------------------------
  Widget _buildFontFamilyDropdown(String? currentFamily) {
    final families = AppTypography.supportedFontFamilies;
    final displayFamily =
        currentFamily != null && families.contains(currentFamily)
        ? currentFamily
        : (currentFamily == null
              ? null
              : (families.contains(currentFamily)
                    ? currentFamily
                    : families.first));

    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: AppColors.canvasWhite,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: AppColors.neutralBorder, width: 0.5),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: displayFamily,
          hint: const Text(
            '',
            style: TextStyle(
              fontFamily: AppTypography.uiFontFamily,
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
          dropdownColor: AppColors.canvasWhite,
          isDense: true,
          icon: const Icon(
            Icons.arrow_drop_down,
            size: 14,
            color: AppColors.textSecondary,
          ),
          style: TextStyle(
            fontFamily: displayFamily ?? AppTypography.uiFontFamily,
            fontFamilyFallback: displayFamily != null
                ? AppTypography.getFallbacksForFamily(displayFamily)
                : AppTypography.uiFontFallbacks,
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
          items: [
            for (final f in families)
              DropdownMenuItem(
                value: f,
                child: Text(
                  f,
                  style: TextStyle(
                    fontFamily: f,
                    fontFamilyFallback: AppTypography.getFallbacksForFamily(f),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
          ],
          onChanged: (val) {
            if (val != null) {
              widget.state.applyStyleToSelection(
                (s) => s.copyWith(fontFamily: val),
                description: 'Change Font Family to $val',
              );
            }
          },
        ),
      ),
    );
  }

  Widget _buildFontSizeDropdown(int? currentSize) {
    const sizes = [8, 9, 10, 11, 12, 14, 16, 18, 20, 24, 28, 36, 48, 72];
    final displaySize = currentSize != null && sizes.contains(currentSize)
        ? currentSize
        : (currentSize == null
              ? null
              : (sizes.contains(currentSize) ? currentSize : 11));

    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: AppColors.canvasWhite,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: AppColors.neutralBorder, width: 0.5),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: displaySize,
          hint: const Text(
            '',
            style: TextStyle(
              fontFamily: AppTypography.uiFontFamily,
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
          dropdownColor: AppColors.canvasWhite,
          isDense: true,
          icon: const Icon(
            Icons.arrow_drop_down,
            size: 14,
            color: AppColors.textSecondary,
          ),
          style: const TextStyle(
            fontFamily: AppTypography.uiFontFamily,
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
          items: [
            for (final s in sizes)
              DropdownMenuItem(
                value: s,
                child: Text(
                  '$s',
                  style: const TextStyle(
                    fontFamily: AppTypography.uiFontFamily,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
          ],
          onChanged: (val) {
            if (val != null) {
              widget.state.applyStyleToSelection(
                (s) => s.copyWith(fontSize: val.toDouble()),
                description: 'Change Font Size to $val',
              );
            }
          },
        ),
      ),
    );
  }

  Widget _buildNumberFormatDropdown(NumberFormatType currentType) {
    return Container(
      height: 22,
      width: 100,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: AppColors.canvasWhite,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: AppColors.neutralBorder, width: 0.5),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<NumberFormatType>(
          value: currentType,
          isExpanded: true,
          dropdownColor: AppColors.canvasWhite,
          isDense: true,
          icon: const Icon(
            Icons.arrow_drop_down,
            size: 14,
            color: AppColors.textSecondary,
          ),
          style: const TextStyle(
            fontFamily: AppTypography.uiFontFamily,
            fontSize: 10,
            color: AppColors.textPrimary,
          ),
          items: const [
            DropdownMenuItem(
              value: NumberFormatType.general,
              child: Text(
                'General',
                style: TextStyle(
                  fontFamily: AppTypography.uiFontFamily,
                  fontSize: 10,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            DropdownMenuItem(
              value: NumberFormatType.number,
              child: Text(
                'Number',
                style: TextStyle(
                  fontFamily: AppTypography.uiFontFamily,
                  fontSize: 10,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            DropdownMenuItem(
              value: NumberFormatType.currency,
              child: Text(
                'Currency',
                style: TextStyle(
                  fontFamily: AppTypography.uiFontFamily,
                  fontSize: 10,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            DropdownMenuItem(
              value: NumberFormatType.accounting,
              child: Text('Accounting'),
            ),
            DropdownMenuItem(
              value: NumberFormatType.percentage,
              child: Text('Percentage'),
            ),
            DropdownMenuItem(
              value: NumberFormatType.dateShort,
              child: Text('Short Date'),
            ),
            DropdownMenuItem(value: NumberFormatType.text, child: Text('Text')),
          ],
          onChanged: (val) {
            if (val != null) {
              widget.state.applyStyleToSelection(
                (s) => s.copyWith(numberFormat: CellNumberFormat(type: val)),
              );
            }
          },
        ),
      ),
    );
  }

  Widget _buildBordersDropdown() {
    return PopupMenuButton<String>(
      tooltip: 'Borders',
      color: AppColors.canvasWhite,
      offset: const Offset(0, 24),
      itemBuilder: (ctx) => [
        const PopupMenuItem(
          value: 'bottom',
          child: Text(
            'Bottom Border',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuItem(
          value: 'top',
          child: Text(
            'Top Border',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuItem(
          value: 'left',
          child: Text(
            'Left Border',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuItem(
          value: 'right',
          child: Text(
            'Right Border',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuDivider(height: 8),
        const PopupMenuItem(
          value: 'none',
          child: Text(
            'No Border',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuItem(
          value: 'all',
          child: Text(
            'All Borders',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuItem(
          value: 'outside',
          child: Text(
            'Outside Borders',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuItem(
          value: 'thick_outside',
          child: Text(
            'Thick Outside Border',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const PopupMenuItem(
          value: 'bottom_double',
          child: Text(
            'Bottom Double Border',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuItem(
          value: 'bottom_thick',
          child: Text(
            'Thick Bottom Border',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuItem(
          value: 'top_bottom',
          child: Text(
            'Top and Bottom Border',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuItem(
          value: 'top_thick_bottom',
          child: Text(
            'Top and Thick Bottom Border',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuItem(
          value: 'top_double_bottom',
          child: Text(
            'Top and Double Bottom Border',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuDivider(height: 8),
        const PopupMenuItem(
          value: 'style_thin',
          child: Text(
            'Line Style: Thin',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuItem(
          value: 'style_medium',
          child: Text(
            'Line Style: Medium',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuItem(
          value: 'style_thick',
          child: Text(
            'Line Style: Thick',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuItem(
          value: 'style_dashed',
          child: Text(
            'Line Style: Dashed',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuItem(
          value: 'style_double',
          child: Text(
            'Line Style: Double',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuDivider(height: 8),
        const PopupMenuItem(
          value: 'color_black',
          child: Text(
            'Line Color: Black',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuItem(
          value: 'color_gray',
          child: Text(
            'Line Color: Gray',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuItem(
          value: 'color_blue',
          child: Text(
            'Line Color: Blue',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuItem(
          value: 'color_red',
          child: Text(
            'Line Color: Red',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
      ],
      onSelected: (val) {
        if (val.startsWith('style_')) {
          setState(() {
            switch (val) {
              case 'style_thin':
                _activeBorderStyle = CellBorderStyle.thin;
                break;
              case 'style_medium':
                _activeBorderStyle = CellBorderStyle.medium;
                break;
              case 'style_thick':
                _activeBorderStyle = CellBorderStyle.thick;
                break;
              case 'style_dashed':
                _activeBorderStyle = CellBorderStyle.dashed;
                break;
              case 'style_double':
                _activeBorderStyle = CellBorderStyle.doubleBorder;
                break;
            }
          });
          return;
        }

        if (val.startsWith('color_')) {
          setState(() {
            switch (val) {
              case 'color_black':
                _activeBorderColor = 0xFF000000;
                break;
              case 'color_gray':
                _activeBorderColor = 0xFF595959;
                break;
              case 'color_blue':
                _activeBorderColor = 0xFF1F4E79;
                break;
              case 'color_red':
                _activeBorderColor = 0xFFC00000;
                break;
            }
          });
          return;
        }

        final currentSide = CellBorderSide(
          style: _activeBorderStyle,
          color: _activeBorderColor,
        );

        switch (val) {
          case 'bottom':
            widget.state.applyBordersToSelection(bottom: currentSide);
            break;
          case 'top':
            widget.state.applyBordersToSelection(top: currentSide);
            break;
          case 'left':
            widget.state.applyBordersToSelection(left: currentSide);
            break;
          case 'right':
            widget.state.applyBordersToSelection(right: currentSide);
            break;
          case 'none':
            widget.state.applyBordersToSelection(clearExisting: true);
            break;
          case 'all':
            widget.state.applyBordersToSelection(
              top: currentSide,
              bottom: currentSide,
              left: currentSide,
              right: currentSide,
              isOutsideOnly: false,
            );
            break;
          case 'outside':
            widget.state.applyBordersToSelection(
              top: currentSide,
              bottom: currentSide,
              left: currentSide,
              right: currentSide,
              isOutsideOnly: true,
            );
            break;
          case 'thick_outside':
            final thick = CellBorderSide(
              style: CellBorderStyle.thick,
              color: _activeBorderColor,
            );
            widget.state.applyBordersToSelection(
              top: thick,
              bottom: thick,
              left: thick,
              right: thick,
              isOutsideOnly: true,
            );
            break;
          case 'bottom_double':
            final dbl = CellBorderSide(
              style: CellBorderStyle.doubleBorder,
              color: _activeBorderColor,
            );
            widget.state.applyBordersToSelection(bottom: dbl);
            break;
          case 'bottom_thick':
            final thick = CellBorderSide(
              style: CellBorderStyle.thick,
              color: _activeBorderColor,
            );
            widget.state.applyBordersToSelection(bottom: thick);
            break;
          case 'top_bottom':
            final thin = CellBorderSide(
              style: CellBorderStyle.thin,
              color: _activeBorderColor,
            );
            widget.state.applyBordersToSelection(top: thin, bottom: thin);
            break;
          case 'top_thick_bottom':
            final thin = CellBorderSide(
              style: CellBorderStyle.thin,
              color: _activeBorderColor,
            );
            final thick = CellBorderSide(
              style: CellBorderStyle.thick,
              color: _activeBorderColor,
            );
            widget.state.applyBordersToSelection(top: thin, bottom: thick);
            break;
          case 'top_double_bottom':
            final thin = CellBorderSide(
              style: CellBorderStyle.thin,
              color: _activeBorderColor,
            );
            final dbl = CellBorderSide(
              style: CellBorderStyle.doubleBorder,
              color: _activeBorderColor,
            );
            widget.state.applyBordersToSelection(top: thin, bottom: dbl);
            break;
        }
      },
      child: const _RibbonIconOnlyButton(
        icon: Icons.border_all,
        tooltip: 'Borders',
      ),
    );
  }

  Widget _buildFillColorDropdown(int? currentFill) {
    return PopupMenuButton<int?>(
      tooltip: 'Fill Color',
      color: AppColors.canvasWhite,
      offset: const Offset(0, 24),
      itemBuilder: (ctx) => [
        const PopupMenuItem(
          value: null,
          child: Text(
            'No Fill',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        PopupMenuItem(
          value: 0xFFFFF2CC,
          child: Row(
            children: [
              Container(width: 14, height: 14, color: const Color(0xFFFFF2CC)),
              const SizedBox(width: 8),
              const Text(
                'Light Yellow',
                style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 0xFFE2EFDA,
          child: Row(
            children: [
              Container(width: 14, height: 14, color: const Color(0xFFE2EFDA)),
              const SizedBox(width: 8),
              const Text(
                'Soft Green (Good)',
                style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 0xFFFCE4D6,
          child: Row(
            children: [
              Container(width: 14, height: 14, color: const Color(0xFFFCE4D6)),
              const SizedBox(width: 8),
              const Text(
                'Light Red (Bad)',
                style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 0xFFD9E1F2,
          child: Row(
            children: [
              Container(width: 14, height: 14, color: const Color(0xFFD9E1F2)),
              const SizedBox(width: 8),
              const Text(
                'Soft Blue',
                style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 0xFFF2F2F2,
          child: Row(
            children: [
              Container(width: 14, height: 14, color: const Color(0xFFF2F2F2)),
              const SizedBox(width: 8),
              const Text(
                'Light Gray',
                style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
              ),
            ],
          ),
        ),
      ],
      onSelected: (val) {
        if (val == null) {
          widget.state.applyStyleToSelection(
            (s) => s.copyWith(clearFillColor: true),
          );
        } else {
          widget.state.applyStyleToSelection((s) => s.copyWith(fillColor: val));
        }
      },
      child: _RibbonIconOnlyButton(
        icon: Icons.format_color_fill,
        tooltip: 'Fill Color',
        bottomColor: currentFill != null
            ? Color(currentFill)
            : const Color(0xFFFFF2CC),
      ),
    );
  }

  Widget _buildTextColorDropdown(int currentText) {
    return PopupMenuButton<int>(
      tooltip: 'Font Color',
      color: AppColors.canvasWhite,
      offset: const Offset(0, 24),
      itemBuilder: (ctx) => [
        PopupMenuItem(
          value: 0xFF000000,
          child: Row(
            children: [
              Container(width: 14, height: 14, color: Colors.black),
              const SizedBox(width: 8),
              const Text(
                'Black (Automatic)',
                style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 0xFFC00000,
          child: Row(
            children: [
              Container(width: 14, height: 14, color: const Color(0xFFC00000)),
              const SizedBox(width: 8),
              const Text(
                'Dark Red',
                style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 0xFF107C41,
          child: Row(
            children: [
              Container(width: 14, height: 14, color: const Color(0xFF107C41)),
              const SizedBox(width: 8),
              const Text(
                'Grid Green',
                style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 0xFF1F4E79,
          child: Row(
            children: [
              Container(width: 14, height: 14, color: const Color(0xFF1F4E79)),
              const SizedBox(width: 8),
              const Text(
                'Navy Blue',
                style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 0xFF7030A0,
          child: Row(
            children: [
              Container(width: 14, height: 14, color: const Color(0xFF7030A0)),
              const SizedBox(width: 8),
              const Text(
                'Purple',
                style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
              ),
            ],
          ),
        ),
      ],
      onSelected: (val) {
        widget.state.applyStyleToSelection((s) => s.copyWith(textColor: val));
      },
      child: _RibbonIconOnlyButton(
        icon: Icons.format_color_text,
        tooltip: 'Font Color',
        bottomColor: Color(currentText),
      ),
    );
  }

  Widget _buildMergeMenu() {
    final range = widget.state.selection.activeRange;
    final isMerged = widget.state.isSelectionMerged;
    final canMerge = range.cellCount > 1 || isMerged;

    void handleMerge(VoidCallback mergeAction) {
      if (widget.state.rangeHasMultiplePopulatedCells(range)) {
        showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Merge Cells Warning'),
            content: const Text(
              'Merging cells only keeps the upper-left value and discards other values. Continue?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('OK'),
              ),
            ],
          ),
        ).then((confirmed) {
          if (confirmed == true) {
            mergeAction();
          }
        });
      } else {
        mergeAction();
      }
    }

    final effectiveColor = canMerge
        ? (isMerged ? AppColors.primaryContainer : AppColors.textPrimary)
        : AppColors.textSecondary.withValues(alpha: 0.4);

    return PopupMenuButton<String>(
      tooltip: 'Merge & Center',
      enabled: canMerge,
      offset: const Offset(0, 26),
      onSelected: (value) {
        switch (value) {
          case 'mergeCenter':
            handleMerge(() => widget.state.mergeAndCenterSelection());
            break;
          case 'mergeAcross':
            handleMerge(() => widget.state.mergeAcrossSelection());
            break;
          case 'mergeCells':
            handleMerge(() => widget.state.mergeCellsSelection());
            break;
          case 'unmerge':
            widget.state.unmergeSelection();
            break;
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'mergeCenter',
          enabled: range.cellCount > 1,
          child: const Row(
            children: [
              Icon(Icons.merge, size: 16, color: AppColors.textPrimary),
              SizedBox(width: 8),
              Text('Merge & Center', style: TextStyle(fontSize: 12)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'mergeAcross',
          enabled: range.cellCount > 1 && range.colCount > 1,
          child: const Row(
            children: [
              Icon(Icons.table_rows, size: 16, color: AppColors.textPrimary),
              SizedBox(width: 8),
              Text('Merge Across', style: TextStyle(fontSize: 12)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'mergeCells',
          enabled: range.cellCount > 1,
          child: const Row(
            children: [
              Icon(Icons.crop_square, size: 16, color: AppColors.textPrimary),
              SizedBox(width: 8),
              Text('Merge Cells', style: TextStyle(fontSize: 12)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'unmerge',
          enabled: isMerged,
          child: const Row(
            children: [
              Icon(Icons.call_split, size: 16, color: AppColors.textPrimary),
              SizedBox(width: 8),
              Text('Unmerge Cells', style: TextStyle(fontSize: 12)),
            ],
          ),
        ),
      ],
      child: Container(
        height: 22,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: isMerged ? AppColors.selectionFill : Colors.transparent,
          border: isMerged
              ? Border.all(color: AppColors.primaryContainer, width: 1)
              : null,
          borderRadius: BorderRadius.circular(2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: canMerge
                  ? () => handleMerge(
                      () => widget.state.mergeAndCenterSelection(),
                    )
                  : null,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.merge, size: 14, color: effectiveColor),
                  const SizedBox(width: 3),
                  Text(
                    'Merge & Center',
                    style: AppTypography.ribbonButtonLabel.copyWith(
                      color: effectiveColor,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.arrow_drop_down, size: 14, color: effectiveColor),
          ],
        ),
      ),
    );
  }

  Widget _buildConditionalFormattingMenu() {
    return PopupMenuButton<String>(
      tooltip: 'Conditional Formatting',
      color: AppColors.canvasWhite,
      offset: const Offset(0, 36),
      itemBuilder: (ctx) => const [
        PopupMenuItem(
          value: 'gt',
          child: Text(
            'Highlight: Greater Than...',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        PopupMenuItem(
          value: 'lt',
          child: Text(
            'Highlight: Less Than...',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        PopupMenuItem(
          value: 'between',
          child: Text(
            'Highlight: Between...',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        PopupMenuItem(
          value: 'equal',
          child: Text(
            'Highlight: Equal To...',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        PopupMenuItem(
          value: 'text',
          child: Text(
            'Highlight: Text That Contains...',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        PopupMenuItem(
          value: 'duplicate',
          child: Text(
            'Highlight: Duplicate Values...',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        PopupMenuDivider(),
        PopupMenuItem(
          value: 'clear_selection',
          child: Text(
            'Clear Rules from Selected Cells',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        PopupMenuItem(
          value: 'clear_sheet',
          child: Text(
            'Clear Rules from Entire Sheet',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
      ],
      onSelected: (val) {
        if (val == 'clear_selection') {
          widget.state.clearConditionalRules(
            widget.state.selection.activeRange,
          );
        } else if (val == 'clear_sheet') {
          widget.state.clearAllConditionalRulesOnSheet();
        } else {
          ConditionalRuleType type;
          switch (val) {
            case 'lt':
              type = ConditionalRuleType.lessThan;
              break;
            case 'between':
              type = ConditionalRuleType.between;
              break;
            case 'equal':
              type = ConditionalRuleType.equalTo;
              break;
            case 'text':
              type = ConditionalRuleType.textContains;
              break;
            case 'duplicate':
              type = ConditionalRuleType.duplicateValues;
              break;
            case 'gt':
            default:
              type = ConditionalRuleType.greaterThan;
              break;
          }
          ConditionalFormatDialog.show(
            context,
            state: widget.state,
            type: type,
          );
        }
      },
      child: const _RibbonLargeButton(
        icon: Icons.auto_awesome,
        label: 'Conditional\nFormatting',
        tooltip: 'Conditional Formatting Rules',
      ),
    );
  }

  Widget _buildCellStylesMenu() {
    return PopupMenuButton<String>(
      tooltip: 'Cell Styles (Good, Bad, Neutral, Headings)',
      color: AppColors.canvasWhite,
      offset: const Offset(0, 36),
      itemBuilder: (ctx) => [
        PopupMenuItem(
          value: 'good',
          child: Row(
            children: [
              Container(width: 16, height: 16, color: const Color(0xFFC6EFCE)),
              const SizedBox(width: 8),
              const Text(
                'Good (Green)',
                style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'bad',
          child: Row(
            children: [
              Container(width: 16, height: 16, color: const Color(0xFFFFC7CE)),
              const SizedBox(width: 8),
              const Text(
                'Bad (Light Red)',
                style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'neutral',
          child: Row(
            children: [
              Container(width: 16, height: 16, color: const Color(0xFFFFEB9C)),
              const SizedBox(width: 8),
              const Text(
                'Neutral (Yellow)',
                style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
              ),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'heading1',
          child: Text(
            'Heading 1 (14pt Bold)',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const PopupMenuItem(
          value: 'total',
          child: Text(
            'Total (Top / Double Bottom)',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const PopupMenuItem(
          value: 'normal',
          child: Text(
            'Normal (Clear styles)',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
      ],
      onSelected: (val) {
        switch (val) {
          case 'good':
            widget.state.applyStyleToSelection(
              (s) => s.copyWith(fillColor: 0xFFC6EFCE, textColor: 0xFF006100),
            );
            break;
          case 'bad':
            widget.state.applyStyleToSelection(
              (s) => s.copyWith(fillColor: 0xFFFFC7CE, textColor: 0xFF9C0006),
            );
            break;
          case 'neutral':
            widget.state.applyStyleToSelection(
              (s) => s.copyWith(fillColor: 0xFFFFEB9C, textColor: 0xFF9C6500),
            );
            break;
          case 'heading1':
            widget.state.applyStyleToSelection(
              (s) =>
                  s.copyWith(fontSize: 14, isBold: true, textColor: 0xFF1F4E79),
            );
            break;
          case 'total':
            const thin = CellBorderSide(
              style: CellBorderStyle.thin,
              color: 0xFF000000,
            );
            const dbl = CellBorderSide(
              style: CellBorderStyle.doubleBorder,
              color: 0xFF000000,
            );
            widget.state.applyStyleToSelection(
              (s) => s.copyWith(
                isBold: true,
                borders: const CellBorders(top: thin, bottom: dbl),
              ),
            );
            break;
          case 'normal':
            widget.state.applyStyleToSelection((s) => CellStyle.defaultStyle);
            break;
        }
      },
      child: const _RibbonLargeButton(
        icon: Icons.style_outlined,
        label: 'Cell\nStyles',
        tooltip: 'Preset Cell Styles',
      ),
    );
  }

  Widget _buildInsertCellsMenu() {
    return PopupMenuButton<String>(
      tooltip: 'Insert Rows or Columns',
      color: AppColors.canvasWhite,
      offset: const Offset(0, 36),
      itemBuilder: (ctx) => [
        const PopupMenuItem(
          value: 'row_above',
          child: Text(
            'Insert Sheet Rows Above',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuItem(
          value: 'row_below',
          child: Text(
            'Insert Sheet Rows Below',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuDivider(height: 8),
        const PopupMenuItem(
          value: 'col_left',
          child: Text(
            'Insert Sheet Columns Left',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuItem(
          value: 'col_right',
          child: Text(
            'Insert Sheet Columns Right',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
      ],
      onSelected: (val) {
        switch (val) {
          case 'row_above':
            widget.state.insertRowsAbove();
            break;
          case 'row_below':
            widget.state.insertRowsBelow();
            break;
          case 'col_left':
            widget.state.insertColumnsLeft();
            break;
          case 'col_right':
            widget.state.insertColumnsRight();
            break;
        }
      },
      child: const _RibbonLargeButton(
        icon: Icons.add_box_outlined,
        label: 'Insert\nCells',
        tooltip: 'Insert Rows or Columns',
      ),
    );
  }

  Widget _buildDeleteCellsMenu() {
    return PopupMenuButton<String>(
      tooltip: 'Delete Rows or Columns',
      color: AppColors.canvasWhite,
      offset: const Offset(0, 36),
      itemBuilder: (ctx) => [
        const PopupMenuItem(
          value: 'delete_rows',
          child: Text(
            'Delete Sheet Rows',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuItem(
          value: 'delete_cols',
          child: Text(
            'Delete Sheet Columns',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
      ],
      onSelected: (val) {
        if (val == 'delete_rows') {
          widget.state.deleteSelectedRows();
        } else if (val == 'delete_cols') {
          widget.state.deleteSelectedColumns();
        }
      },
      child: const _RibbonLargeButton(
        icon: Icons.indeterminate_check_box_outlined,
        label: 'Delete\nCells',
        tooltip: 'Delete Rows or Columns',
      ),
    );
  }

  Widget _buildFormatMenu() {
    final activeCell = widget.state.activeWorksheet.getCell(
      widget.state.selection.primaryCell,
    );
    final isLocked = activeCell == null ? true : activeCell.style.isLocked;

    return PopupMenuButton<String>(
      tooltip: 'Row and Column Dimensions',
      color: AppColors.canvasWhite,
      offset: const Offset(0, 36),
      itemBuilder: (ctx) => [
        const PopupMenuItem(
          value: 'autofit_col',
          child: Text(
            'AutoFit Column Width',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuItem(
          value: 'autofit_row',
          child: Text(
            'AutoFit Row Height',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuItem(
          value: 'autofit_all',
          child: Text(
            'AutoFit All Selected',
            style: TextStyle(color: AppColors.textPrimary, fontSize: 11),
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'toggle_lock',
          child: Row(
            children: [
              Icon(isLocked ? Icons.lock : Icons.lock_open_outlined, size: 16),
              const SizedBox(width: 8),
              Text(
                isLocked ? 'Unlock Cell' : 'Lock Cell',
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ],
      onSelected: (val) {
        if (val == 'toggle_lock') {
          widget.state.setSelectionLocked(!isLocked);
        } else if (val == 'autofit_col') {
          for (
            int c = widget.state.selection.activeRange.leftCol;
            c <= widget.state.selection.activeRange.rightCol;
            c++
          ) {
            widget.state.autoFitColumn(c);
          }
        } else if (val == 'autofit_row') {
          for (
            int r = widget.state.selection.activeRange.topRow;
            r <= widget.state.selection.activeRange.bottomRow;
            r++
          ) {
            widget.state.autoFitRow(r);
          }
        } else if (val == 'autofit_all') {
          widget.state.autoFitSelection();
        }
      },
      child: const _RibbonLargeButton(
        icon: Icons.table_rows_outlined,
        label: 'Format\nCells',
        tooltip: 'Row Height and Column Width',
      ),
    );
  }

  Widget _buildMiniCheckbox(bool value, ValueChanged<bool?> onChanged) {
    return SizedBox(
      width: 14,
      height: 14,
      child: Checkbox(
        value: value,
        onChanged: onChanged,
        activeColor: AppColors.primary,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }

  Widget _buildShapesButton() {
    return PopupMenuButton<ShapeType>(
      key: const Key('insert_shapes_button'),
      tooltip: 'Insert Shapes',
      offset: const Offset(0, 24),
      onSelected: (ShapeType type) {
        if (widget.onInsertShape != null) {
          widget.onInsertShape!(type);
        } else {
          widget.state.setDrawingShapeType(type);
        }
      },
      itemBuilder: (ctx) => [
        const PopupMenuItem(
          key: Key('shape_item_rectangle'),
          value: ShapeType.rectangle,
          child: Row(
            children: [
              Icon(Icons.crop_square, size: 18, color: AppColors.textPrimary),
              SizedBox(width: 8),
              Text('Rectangle', style: TextStyle(fontSize: 12)),
            ],
          ),
        ),
        const PopupMenuItem(
          key: Key('shape_item_roundedRectangle'),
          value: ShapeType.roundedRectangle,
          child: Row(
            children: [
              Icon(
                Icons.crop_square_rounded,
                size: 18,
                color: AppColors.textPrimary,
              ),
              SizedBox(width: 8),
              Text('Rounded Rectangle', style: TextStyle(fontSize: 12)),
            ],
          ),
        ),
        const PopupMenuItem(
          key: Key('shape_item_ellipse'),
          value: ShapeType.ellipse,
          child: Row(
            children: [
              Icon(
                Icons.circle_outlined,
                size: 18,
                color: AppColors.textPrimary,
              ),
              SizedBox(width: 8),
              Text('Ellipse', style: TextStyle(fontSize: 12)),
            ],
          ),
        ),
        const PopupMenuItem(
          key: Key('shape_item_line'),
          value: ShapeType.line,
          child: Row(
            children: [
              Icon(
                Icons.horizontal_rule,
                size: 18,
                color: AppColors.textPrimary,
              ),
              SizedBox(width: 8),
              Text('Straight Line', style: TextStyle(fontSize: 12)),
            ],
          ),
        ),
        const PopupMenuItem(
          key: Key('shape_item_arrow'),
          value: ShapeType.arrow,
          child: Row(
            children: [
              Icon(
                Icons.arrow_right_alt,
                size: 18,
                color: AppColors.textPrimary,
              ),
              SizedBox(width: 8),
              Text('Arrow', style: TextStyle(fontSize: 12)),
            ],
          ),
        ),
      ],
      child: const IgnorePointer(
        child: _RibbonSmallButton(
          icon: Icons.category_outlined,
          label: 'Shapes',
          tooltip: 'Insert Shapes',
          enabled: true,
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// REUSABLE RIBBON UI COMPONENTS
// -----------------------------------------------------------------------------
class _RibbonTabHeader extends StatelessWidget {
  const _RibbonTabHeader({
    required this.label,
    required this.isActive,
    required this.onTap,
    this.isFile = false,
  });

  final String label;
  final bool isActive;
  final VoidCallback onTap;
  final bool isFile;

  @override
  Widget build(BuildContext context) {
    Color bg = Colors.transparent;
    Color fg = AppColors.textPrimary;

    if (isFile) {
      bg = AppColors.primary;
      fg = AppColors.canvasWhite;
    } else if (isActive) {
      bg = AppColors.canvasWhite;
      fg = AppColors.primary;
    }

    return InkWell(
      onTap: onTap,
      child: Container(
        height: AppDimensions.ribbonTabHeight,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          border: isActive && !isFile
              ? const Border(
                  top: BorderSide(color: AppColors.primary, width: 2),
                  left: BorderSide(color: AppColors.neutralBorder, width: 0.5),
                  right: BorderSide(color: AppColors.neutralBorder, width: 0.5),
                )
              : null,
        ),
        child: Text(
          label,
          style: isFile
              ? AppTypography.ribbonTab.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.canvasWhite,
                )
              : (isActive
                    ? AppTypography.ribbonTabActive
                    : AppTypography.ribbonTab.copyWith(color: fg)),
        ),
      ),
    );
  }
}

class _RibbonGroup extends StatelessWidget {
  const _RibbonGroup({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        children: [
          Expanded(child: child),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: AppTypography.ribbonGroupLabel),
              const SizedBox(width: 2),
              const Icon(
                Icons.arrow_drop_down,
                size: 10,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RibbonGroupDivider extends StatelessWidget {
  const _RibbonGroupDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      width: 1,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      color: AppColors.neutralBorder,
    );
  }
}

class _RibbonLargeButton extends StatelessWidget {
  const _RibbonLargeButton({
    required this.icon,
    required this.label,
    required this.tooltip,
    this.width,
    this.onPressed,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final double? width;
  final VoidCallback? onPressed;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = enabled
        ? AppColors.textPrimary
        : AppColors.textSecondary.withValues(alpha: 0.4);

    final button = Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: enabled ? onPressed : null,
        borderRadius: BorderRadius.circular(3),
        child: Container(
          constraints: const BoxConstraints(minWidth: 50),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: effectiveColor),
              const SizedBox(height: 1),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: AppTypography.ribbonLargeButtonLabel.copyWith(
                  color: effectiveColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return width == null ? button : SizedBox(width: width, child: button);
  }
}

class _RibbonSmallButton extends StatelessWidget {
  const _RibbonSmallButton({
    required this.icon,
    required this.label,
    required this.tooltip,
    this.onPressed,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = enabled
        ? AppColors.textPrimary
        : AppColors.textSecondary.withValues(alpha: 0.4);

    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: enabled ? onPressed : null,
        borderRadius: BorderRadius.circular(2),
        child: Container(
          height: 20,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: effectiveColor),
              const SizedBox(width: 4),
              Text(
                label,
                style: AppTypography.ribbonButtonLabel.copyWith(
                  color: effectiveColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RibbonSquareButton extends StatelessWidget {
  const _RibbonSquareButton({
    required this.icon,
    required this.label,
    required this.tooltip,
    this.onPressed,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = enabled
        ? AppColors.textPrimary
        : AppColors.textSecondary.withValues(alpha: 0.4);

    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: enabled ? onPressed : null,
        borderRadius: BorderRadius.circular(2),
        child: Container(
          width: 38,
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: effectiveColor),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.ribbonButtonLabel.copyWith(
                  color: effectiveColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RibbonToggleIconButton extends StatelessWidget {
  const _RibbonToggleIconButton({
    required this.icon,
    this.label,
    required this.tooltip,
    this.isActive = false,
    this.onPressed,
  });

  final IconData icon;
  final String? label;
  final String tooltip;
  final bool isActive;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = isActive
        ? AppColors.primaryContainer
        : AppColors.textPrimary;

    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(2),
        child: Container(
          height: 22,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: isActive ? AppColors.selectionFill : Colors.transparent,
            border: isActive
                ? Border.all(color: AppColors.primaryContainer, width: 1)
                : null,
            borderRadius: BorderRadius.circular(2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: effectiveColor),
              if (label != null) ...[
                const SizedBox(width: 3),
                Text(
                  label!,
                  style: AppTypography.ribbonButtonLabel.copyWith(
                    color: effectiveColor,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RibbonIconOnlyButton extends StatelessWidget {
  const _RibbonIconOnlyButton({
    required this.icon,
    required this.tooltip,
    this.bottomColor,
    this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final Color? bottomColor;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(2),
        child: Container(
          height: 22,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.center,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: AppColors.textPrimary),
              if (bottomColor != null)
                Container(
                  height: 2.5,
                  width: 14,
                  margin: const EdgeInsets.only(top: 1),
                  color: bottomColor,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RibbonActionButton extends StatelessWidget {
  const _RibbonActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    const effectiveColor = AppColors.textPrimary;

    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(2),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: effectiveColor),
              const SizedBox(height: 2),
              Text(
                label,
                style: const TextStyle(
                  fontFamily: AppTypography.uiFontFamily,
                  fontSize: 10,
                  color: effectiveColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
