import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../domain/domain.dart';
import '../../charts/dialogs/chart_config_dialog.dart';
import '../../pivot/dialogs/create_pivot_dialog.dart';
import '../../data_tools/dialogs/data_cleaning_dialog.dart';
import '../../data_tools/dialogs/goal_seek_dialog.dart';
import '../../data_tools/dialogs/subtotal_dialog.dart';
import '../../data_tools/dialogs/column_profiling_dialog.dart';
import '../../data_tools/dialogs/remove_duplicates_dialog.dart';
import '../../data_tools/dialogs/text_to_columns_dialog.dart';
import '../../filtering/filtering.dart';
import '../../formula/dialogs/defined_names_dialog.dart';
import '../../formula/dialogs/function_assistant_dialog.dart';
import '../../hyperlink/dialogs/hyperlink_dialog.dart';
import '../../notes/dialogs/cell_comment_dialog.dart';
import '../../notes/dialogs/cell_note_dialog.dart';
import '../../pictures/services/picture_service.dart';
import '../../review/dialogs/accessibility_dialog.dart';
import '../../review/dialogs/autocorrect_dialog.dart';
import '../../review/dialogs/protect_sheet_dialog.dart';
import '../../review/dialogs/protect_workbook_dialog.dart';
import '../../review/dialogs/spelling_dialog.dart';
import '../../sorting/sorting.dart';
import '../../symbols/dialogs/symbol_dialog.dart';
import '../../tables/dialogs/create_table_dialog.dart';
import '../../validation/dialogs/data_validation_dialog.dart';

/// The active tab category for mobile bottom sheet actions.
enum MobileTab { home, insert, formulas, data, review, view }

/// Expandable mobile action sheet providing genuine spreadsheet commands
/// for the active [MobileTab].
class MobileActionSheet extends StatelessWidget {
  const MobileActionSheet({
    super.key,
    required this.state,
    required this.tab,
    required this.onClose,
  });

  final WorkbookState state;
  final MobileTab tab;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final sheetHeight = (MediaQuery.sizeOf(context).height * 0.42).clamp(
      240.0,
      480.0,
    );
    return Material(
      color: AppColors.canvasWhite,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
      elevation: 8,
      child: SizedBox(
        height: sheetHeight,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header / Drag Handle
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.neutralBorder,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _getTabTitle(tab),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    onPressed: onClose,
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.neutralBorder),

            // Scrollable Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: _buildTabContent(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getTabTitle(MobileTab tab) {
    switch (tab) {
      case MobileTab.home:
        return 'Home — Formatting & Styles';
      case MobileTab.insert:
        return 'Insert — Objects & Media';
      case MobileTab.formulas:
        return 'Formulas — Functions & Calculations';
      case MobileTab.data:
        return 'Data — Sort, Filter & Tools';
      case MobileTab.review:
        return 'Review — Notes & Protection';
      case MobileTab.view:
        return 'View — Zoom & Visibility';
    }
  }

  Widget _buildTabContent(BuildContext context) {
    switch (tab) {
      case MobileTab.home:
        return _buildHomeTab(context);
      case MobileTab.insert:
        return _buildInsertTab(context);
      case MobileTab.formulas:
        return _buildFormulasTab(context);
      case MobileTab.data:
        return _buildDataTab(context);
      case MobileTab.review:
        return _buildReviewTab(context);
      case MobileTab.view:
        return _buildViewTab(context);
    }
  }

  // ---------------------------------------------------------------------------
  // 1. HOME TAB
  // ---------------------------------------------------------------------------
  Widget _buildHomeTab(BuildContext context) {
    final isBold = state.getSelectionIsBold();
    final isItalic = state.getSelectionIsItalic();
    final isUnderline = state.getSelectionIsUnderline();
    final isStrike = state.getSelectionIsStrikethrough();
    final fontSize = state.getSelectionCommonFontSize()?.toDouble() ?? 11.0;
    final fontFamily = state.getSelectionCommonFontFamily() ?? 'JetBrains Mono';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Text Style row: B, I, U, S + Font Size Stepper
        Row(
          children: [
            _MobileToggleButton(
              icon: Icons.format_bold_rounded,
              isSelected: isBold,
              onTap: state.toggleSelectionBold,
              tooltip: 'Bold',
            ),
            const SizedBox(width: 4),
            _MobileToggleButton(
              icon: Icons.format_italic_rounded,
              isSelected: isItalic,
              onTap: state.toggleSelectionItalic,
              tooltip: 'Italic',
            ),
            const SizedBox(width: 4),
            _MobileToggleButton(
              icon: Icons.format_underlined_rounded,
              isSelected: isUnderline,
              onTap: state.toggleSelectionUnderline,
              tooltip: 'Underline',
            ),
            const SizedBox(width: 4),
            _MobileToggleButton(
              icon: Icons.format_strikethrough_rounded,
              isSelected: isStrike,
              onTap: state.toggleSelectionStrikethrough,
              tooltip: 'Strikethrough',
            ),
            const Spacer(),

            // Font Size Stepper
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.neutralBorder),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.remove, size: 14),
                    padding: const EdgeInsets.all(4),
                    constraints: const BoxConstraints(
                      minWidth: 26,
                      minHeight: 26,
                    ),
                    onPressed: () => state.applyStyleToSelection(
                      (s) => s.copyWith(
                        fontSize: (s.fontSize - 1).clamp(8.0, 72.0),
                      ),
                    ),
                  ),
                  Text(
                    '${fontSize.toInt()}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add, size: 14),
                    padding: const EdgeInsets.all(4),
                    constraints: const BoxConstraints(
                      minWidth: 26,
                      minHeight: 26,
                    ),
                    onPressed: () => state.applyStyleToSelection(
                      (s) => s.copyWith(
                        fontSize: (s.fontSize + 1).clamp(8.0, 72.0),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Font Family Dropdown
        Row(
          children: [
            const Text(
              'Font: ',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.neutralBorder),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: fontFamily,
                    isDense: true,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textPrimary,
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'JetBrains Mono',
                        child: Text('JetBrains Mono'),
                      ),
                      DropdownMenuItem(value: 'Arial', child: Text('Arial')),
                      DropdownMenuItem(
                        value: 'Calibri',
                        child: Text('Calibri'),
                      ),
                      DropdownMenuItem(
                        value: 'Times New Roman',
                        child: Text('Times New Roman'),
                      ),
                      DropdownMenuItem(
                        value: 'Courier New',
                        child: Text('Courier New'),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        state.applyStyleToSelection(
                          (s) => s.copyWith(fontFamily: val),
                        );
                      }
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Alignment Row
        Row(
          children: [
            const Text(
              'Align: ',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(width: 6),
            _MobileIconButton(
              icon: Icons.format_align_left_rounded,
              onTap: () => state.applyStyleToSelection(
                (s) => s.copyWith(
                  horizontalAlignment: CellHorizontalAlignment.left,
                ),
              ),
              tooltip: 'Align Left',
            ),
            const SizedBox(width: 4),
            _MobileIconButton(
              icon: Icons.format_align_center_rounded,
              onTap: () => state.applyStyleToSelection(
                (s) => s.copyWith(
                  horizontalAlignment: CellHorizontalAlignment.center,
                ),
              ),
              tooltip: 'Align Center',
            ),
            const SizedBox(width: 4),
            _MobileIconButton(
              icon: Icons.format_align_right_rounded,
              onTap: () => state.applyStyleToSelection(
                (s) => s.copyWith(
                  horizontalAlignment: CellHorizontalAlignment.right,
                ),
              ),
              tooltip: 'Align Right',
            ),
            const SizedBox(width: 8),
            _MobileIconButton(
              icon: Icons.vertical_align_top_rounded,
              onTap: () => state.applyStyleToSelection(
                (s) => s.copyWith(verticalAlignment: CellVerticalAlignment.top),
              ),
              tooltip: 'Align Top',
            ),
            const SizedBox(width: 4),
            _MobileIconButton(
              icon: Icons.vertical_align_center_rounded,
              onTap: () => state.applyStyleToSelection(
                (s) =>
                    s.copyWith(verticalAlignment: CellVerticalAlignment.middle),
              ),
              tooltip: 'Align Middle',
            ),
            const SizedBox(width: 4),
            _MobileIconButton(
              icon: Icons.vertical_align_bottom_rounded,
              onTap: () => state.applyStyleToSelection(
                (s) =>
                    s.copyWith(verticalAlignment: CellVerticalAlignment.bottom),
              ),
              tooltip: 'Align Bottom',
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Color & Borders Row
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.format_color_text, size: 16),
                label: const Text('Text Color', style: TextStyle(fontSize: 11)),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 8,
                  ),
                ),
                onPressed: () => _showColorPicker(context, isTextColor: true),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.format_color_fill, size: 16),
                label: const Text('Fill Color', style: TextStyle(fontSize: 11)),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 8,
                  ),
                ),
                onPressed: () => _showColorPicker(context, isTextColor: false),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Merge & Wrap Row
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.call_merge_rounded, size: 16),
                label: const Text(
                  'Merge & Center',
                  style: TextStyle(fontSize: 11),
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 8,
                  ),
                ),
                onPressed: state.mergeAndCenterSelection,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.wrap_text_rounded, size: 16),
                label: const Text('Wrap Text', style: TextStyle(fontSize: 11)),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 8,
                  ),
                ),
                onPressed: () => state.applyStyleToSelection(
                  (s) => s.copyWith(isWrapped: !s.isWrapped),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Borders Row
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _MobileBorderChip(
              label: 'All Borders',
              onTap: () {
                const side = CellBorderSide(
                  style: CellBorderStyle.thin,
                  color: 0xFFD4D4D4,
                );
                state.applyBordersToSelection(
                  top: side,
                  bottom: side,
                  left: side,
                  right: side,
                );
              },
            ),
            _MobileBorderChip(
              label: 'Outside Box',
              onTap: () {
                const side = CellBorderSide(
                  style: CellBorderStyle.thin,
                  color: 0xFFD4D4D4,
                );
                state.applyBordersToSelection(
                  top: side,
                  bottom: side,
                  left: side,
                  right: side,
                  isOutsideOnly: true,
                );
              },
            ),
            _MobileBorderChip(
              label: 'Thick Box',
              onTap: () {
                const side = CellBorderSide(
                  style: CellBorderStyle.thick,
                  color: 0xFF000000,
                );
                state.applyBordersToSelection(
                  top: side,
                  bottom: side,
                  left: side,
                  right: side,
                  isOutsideOnly: true,
                );
              },
            ),
            _MobileBorderChip(
              label: 'Clear Borders',
              onTap: () => state.applyBordersToSelection(clearExisting: true),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Row & Column Operations
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.add, size: 15),
                label: const Text('Insert Row', style: TextStyle(fontSize: 11)),
                onPressed: state.insertRowAtActive,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.remove, size: 15),
                label: const Text('Delete Row', style: TextStyle(fontSize: 11)),
                onPressed: state.deleteRowAtActive,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.add, size: 15),
                label: const Text('Insert Col', style: TextStyle(fontSize: 11)),
                onPressed: state.insertColumnAtActive,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.remove, size: 15),
                label: const Text('Delete Col', style: TextStyle(fontSize: 11)),
                onPressed: state.deleteColumnAtActive,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 2. INSERT TAB
  // ---------------------------------------------------------------------------
  Widget _buildInsertTab(BuildContext context) {
    return Column(
      children: [
        _MobileActionTile(
          icon: Icons.table_chart_outlined,
          title: 'Insert Table',
          subtitle: 'Create a formatted spreadsheet table',
          onTap: () {
            onClose();
            CreateTableDialog.show(
              context,
              state: state,
              initialRange: state.selection.activeRange,
            );
          },
        ),
        _MobileActionTile(
          icon: Icons.bar_chart_rounded,
          title: 'Insert Chart',
          subtitle: 'Bar, Column, Line, or Pie charts',
          onTap: () {
            onClose();
            ChartConfigDialog.show(
              context,
              state: state,
              initialRange: state.selection.activeRange,
            );
          },
        ),
        _MobileActionTile(
          icon: Icons.pivot_table_chart,
          title: 'Insert PivotTable',
          subtitle: 'Summarize data with cross-tabulation',
          onTap: () {
            onClose();
            CreatePivotDialog.show(
              context,
              state,
              initialRange: state.selection.activeRange,
            );
          },
        ),
        _MobileActionTile(
          icon: Icons.image_outlined,
          title: 'Insert Picture',
          subtitle: 'Pick image from device or storage',
          onTap: () async {
            onClose();
            await PictureService.pickAndInsertPicture(state);
          },
        ),
        _MobileActionTile(
          icon: Icons.category_outlined,
          title: 'Insert Shape',
          subtitle: 'Rectangle, Oval, Arrow, or Line',
          onTap: () => _showShapePicker(context),
        ),
        _MobileActionTile(
          icon: Icons.link_rounded,
          title: 'Insert Hyperlink',
          subtitle: 'Link cell to URL or email',
          onTap: () {
            onClose();
            HyperlinkDialog.show(context, state);
          },
        ),
        _MobileActionTile(
          icon: Icons.emoji_symbols_outlined,
          title: 'Insert Symbol',
          subtitle: 'Math, Greek, currency, and special symbols',
          onTap: () {
            onClose();
            SymbolDialog.show(context, state);
          },
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 3. FORMULAS TAB
  // ---------------------------------------------------------------------------
  Widget _buildFormulasTab(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Quick AutoSum Actions
        const Text(
          'Quick AutoSum:',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _MobileBorderChip(
              label: '∑ SUM',
              onTap: () {
                onClose();
                state.triggerAutoSum(functionName: 'SUM');
              },
            ),
            _MobileBorderChip(
              label: 'AVERAGE',
              onTap: () {
                onClose();
                state.triggerAutoSum(functionName: 'AVERAGE');
              },
            ),
            _MobileBorderChip(
              label: 'COUNT',
              onTap: () {
                onClose();
                state.triggerAutoSum(functionName: 'COUNT');
              },
            ),
            _MobileBorderChip(
              label: 'MAX',
              onTap: () {
                onClose();
                state.triggerAutoSum(functionName: 'MAX');
              },
            ),
            _MobileBorderChip(
              label: 'MIN',
              onTap: () {
                onClose();
                state.triggerAutoSum(functionName: 'MIN');
              },
            ),
          ],
        ),
        const SizedBox(height: 12),

        _MobileActionTile(
          icon: Icons.functions,
          title: 'Function Assistant (fx)',
          subtitle: 'Browse all 100+ functions with parameter guidance',
          onTap: () {
            onClose();
            FunctionAssistantDialog.show(
              context,
              state: state,
              recentFunctions: const [],
            );
          },
        ),
        _MobileActionTile(
          icon: Icons.bookmark_border_rounded,
          title: 'Defined Names',
          subtitle: 'Manage named ranges and formula references',
          onTap: () {
            onClose();
            DefinedNamesDialog.show(context, state: state);
          },
        ),
        _MobileActionTile(
          icon: Icons.alt_route_rounded,
          title: 'Trace Precedents',
          subtitle: 'Highlight dependent cells',
          onTap: () {
            onClose();
            state.tracePrecedents();
          },
        ),
        _MobileActionTile(
          icon: Icons.layers_clear_outlined,
          title: 'Remove Arrows',
          subtitle: 'Clear formula auditing indicators',
          onTap: () {
            onClose();
            state.clearFormulaTraces();
          },
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 4. DATA TAB
  // ---------------------------------------------------------------------------
  Widget _buildDataTab(BuildContext context) {
    void handleQuickSort({required bool ascending}) {
      final curr = state.selection.primaryCell;
      var range = state.selection.activeRange;
      if (range.isSingleCell) {
        final maxCol = state.activeWorksheet.maxPopulatedCol;
        final maxRow = state.activeWorksheet.maxPopulatedRow;
        if (maxCol >= 0 && maxRow >= 0) {
          range = CellRange(
            const CellCoordinate(0, 0),
            CellCoordinate(maxRow, maxCol),
          );
        }
      }
      final cmd = SortRangeCommand(
        worksheet: state.activeWorksheet,
        engine: state.formulaEngine,
        options: SortOptions(
          range: range,
          sortColumn: curr.col.clamp(range.leftCol, range.rightCol),
          ascending: ascending,
        ),
      );
      state.executeCommand(cmd);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.arrow_upward_rounded, size: 16),
                label: const Text(
                  'Sort A to Z',
                  style: TextStyle(fontSize: 11),
                ),
                onPressed: () {
                  onClose();
                  handleQuickSort(ascending: true);
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.arrow_downward_rounded, size: 16),
                label: const Text(
                  'Sort Z to A',
                  style: TextStyle(fontSize: 11),
                ),
                onPressed: () {
                  onClose();
                  handleQuickSort(ascending: false);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        _MobileActionTile(
          icon: Icons.sort_rounded,
          title: 'Advanced Sort...',
          subtitle: 'Multi-column tie-breaker sorting',
          onTap: () {
            onClose();
            SortDialog.show(context, state: state);
          },
        ),
        _MobileActionTile(
          icon: Icons.filter_alt_outlined,
          title: state.activeWorksheet.filter != null
              ? 'Disable Filter'
              : 'Enable AutoFilter',
          subtitle: 'Toggle dropdown filter on header row',
          onTap: () {
            onClose();
            state.toggleFilter();
          },
        ),
        _MobileActionTile(
          icon: Icons.filter_list_rounded,
          title: 'Column Filter...',
          subtitle: 'Filter active column by values or search',
          onTap: () {
            onClose();
            ColumnFilterDialog.show(
              context,
              state: state,
              colIndex: state.selection.primaryCell.col,
            );
          },
        ),
        _MobileActionTile(
          icon: Icons.cleaning_services_outlined,
          title: 'Text to Columns...',
          subtitle: 'Split cell contents across columns',
          onTap: () {
            onClose();
            TextToColumnsDialog.show(context, state: state);
          },
        ),
        _MobileActionTile(
          icon: Icons.content_copy_outlined,
          title: 'Remove Duplicates...',
          subtitle: 'Deduplicate rows by selected columns',
          onTap: () {
            onClose();
            RemoveDuplicatesDialog.show(context, state: state);
          },
        ),
        _MobileActionTile(
          icon: Icons.check_circle_outline_rounded,
          title: 'Data Validation...',
          subtitle: 'Dropdown lists, numbers, and input limits',
          onTap: () {
            onClose();
            DataValidationDialog.show(context, state);
          },
        ),
        _MobileActionTile(
          icon: Icons.auto_fix_normal_outlined,
          title: 'Data Cleaning...',
          subtitle: 'Trim whitespace, fix casing, and convert numbers',
          onTap: () {
            onClose();
            DataCleaningDialog.show(context, state: state);
          },
        ),
        _MobileActionTile(
          icon: Icons.tune,
          title: 'Goal Seek (What-If)...',
          subtitle: 'Find the required input value to achieve a formula target',
          onTap: () {
            onClose();
            GoalSeekDialog.show(context, state);
          },
        ),
        _MobileActionTile(
          icon: Icons.flash_on,
          title: 'Flash Fill (Ctrl+E)',
          subtitle: 'Automatically detect and fill pattern from adjacent data',
          onTap: () {
            onClose();
            state.flashFill();
          },
        ),
        _MobileActionTile(
          icon: Icons.functions,
          title: 'Subtotal & Outline...',
          subtitle: 'Insert summary totals and hierarchical outlines',
          onTap: () {
            onClose();
            SubtotalDialog.show(context, state);
          },
        ),
        _MobileActionTile(
          icon: Icons.analytics_outlined,
          title: 'Column Statistics / Profiling',
          subtitle: 'Cardinality, distribution, outliers, and metrics',
          onTap: () {
            onClose();
            ColumnProfilingDialog.show(context, state);
          },
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 5. REVIEW TAB
  // ---------------------------------------------------------------------------
  Widget _buildReviewTab(BuildContext context) {
    final coord = state.selection.primaryCell;
    final comment = state.activeWorksheet.getComment(coord);
    final note = state.activeWorksheet.getNote(coord);

    return Column(
      children: [
        _MobileActionTile(
          icon: Icons.comment_outlined,
          title: comment != null ? 'Edit Comment' : 'New Comment',
          subtitle: 'Threaded cell comment with author',
          onTap: () {
            onClose();
            CellCommentDialog.show(context, state: state);
          },
        ),
        if (comment != null)
          _MobileActionTile(
            icon: Icons.delete_outline_rounded,
            title: 'Delete Comment',
            subtitle: 'Remove comment on selected cell',
            onTap: () {
              onClose();
              state.removeComment(coord);
            },
          ),
        _MobileActionTile(
          icon: Icons.note_outlined,
          title: note != null ? 'Edit Note' : 'New Note',
          subtitle: 'Static pop-up cell note',
          onTap: () {
            onClose();
            CellNoteDialog.show(context, state);
          },
        ),
        if (note != null)
          _MobileActionTile(
            icon: Icons.delete_outline_rounded,
            title: 'Delete Note',
            subtitle: 'Remove note on selected cell',
            onTap: () {
              onClose();
              state.removeNote(coord);
            },
          ),
        _MobileActionTile(
          icon: Icons.spellcheck_rounded,
          title: 'Spelling (F7)',
          subtitle: 'Check spelling across populated cells',
          onTap: () {
            onClose();
            SpellingDialog.show(context, state);
          },
        ),
        _MobileActionTile(
          icon: Icons.auto_fix_high_rounded,
          title: 'AutoCorrect Options...',
          subtitle: 'Manage symbol and typo substitutions',
          onTap: () {
            onClose();
            AutoCorrectDialog.show(context, state);
          },
        ),
        _MobileActionTile(
          icon: state.isCurrentSheetProtected
              ? Icons.lock_open_rounded
              : Icons.lock_outline_rounded,
          title: state.isCurrentSheetProtected
              ? 'Unprotect Sheet'
              : 'Protect Sheet...',
          subtitle: 'Password protection for worksheet cells',
          onTap: () {
            onClose();
            ProtectSheetDialog.show(context, state);
          },
        ),
        _MobileActionTile(
          icon: state.isWorkbookProtected
              ? Icons.lock_open_rounded
              : Icons.security_rounded,
          title: state.isWorkbookProtected
              ? 'Unprotect Workbook'
              : 'Protect Workbook...',
          subtitle: 'Prevent tab deletion, rename, and structural edits',
          onTap: () {
            onClose();
            ProtectWorkbookDialog.show(context, state);
          },
        ),
        _MobileActionTile(
          icon: Icons.accessibility_new_rounded,
          title: 'Check Accessibility',
          subtitle: 'Audit tables, headers, and readability',
          onTap: () {
            onClose();
            AccessibilityDialog.show(context, state);
          },
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 6. VIEW TAB
  // ---------------------------------------------------------------------------
  Widget _buildViewTab(BuildContext context) {
    final sheet = state.activeWorksheet;
    final isFrozen = sheet.frozenRows > 0 || sheet.frozenCols > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Zoom presets
        const Text(
          'Zoom Level:',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final z in [0.75, 1.0, 1.25, 1.5])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      backgroundColor: (sheet.zoomFactor - z).abs() < 0.05
                          ? const Color(0xFFE2F0D9)
                          : null,
                    ),
                    onPressed: () => state.setZoomFactor(z),
                    child: Text(
                      '${(z * 100).toInt()}%',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),

        // Freeze Panes
        _MobileActionTile(
          icon: isFrozen ? Icons.lock_open : Icons.ac_unit_rounded,
          title: isFrozen ? 'Unfreeze Panes' : 'Freeze Panes at Active Cell',
          subtitle: isFrozen
              ? 'Allow all rows and columns to scroll'
              : 'Keep top rows and left columns pinned',
          onTap: () {
            onClose();
            if (isFrozen) {
              state.unfreezePanes();
            } else {
              final cell = state.selection.primaryCell;
              state.setFreezePanes(rows: cell.row, cols: cell.col);
            }
          },
        ),

        // Toggle Gridlines
        SwitchListTile.adaptive(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: const Text('Show Gridlines', style: TextStyle(fontSize: 13)),
          value: sheet.showGridlines,
          onChanged: (val) => state.updateViewOptions(gridlines: val),
        ),

        // Toggle Headings
        SwitchListTile.adaptive(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: const Text(
            'Show Row & Column Headings',
            style: TextStyle(fontSize: 13),
          ),
          value: sheet.showHeadings,
          onChanged: (val) => state.updateViewOptions(headings: val),
        ),

        // Toggle Formula Bar
        SwitchListTile.adaptive(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: const Text('Show Formula Bar', style: TextStyle(fontSize: 13)),
          value: sheet.showFormulaBar,
          onChanged: (val) => state.updateViewOptions(formulaBar: val),
        ),
      ],
    );
  }

  void _showColorPicker(BuildContext context, {required bool isTextColor}) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      ),
      builder: (ctx) {
        final colors = [
          0xFF000000,
          0xFFFFFFFF,
          0xFFC00000,
          0xFFED7D31,
          0xFFFFC000,
          0xFF70AD47,
          0xFF4472C4,
          0xFF7030A0,
          0xFF202124,
          0xFF5F6368,
          0xFFFCE4D6,
          0xFFFFF2CC,
          0xFFE2F0D9,
          0xFFDDEBF7,
          0xFFEDEDED,
        ];

        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isTextColor ? 'Select Text Color' : 'Select Fill Color',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final c in colors)
                    InkWell(
                      onTap: () {
                        if (isTextColor) {
                          state.applyStyleToSelection(
                            (s) => s.copyWith(textColor: c),
                          );
                        } else {
                          state.applyStyleToSelection(
                            (s) => s.copyWith(fillColor: c),
                          );
                        }
                        Navigator.pop(ctx);
                      },
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Color(c),
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.neutralBorder),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (!isTextColor)
                TextButton.icon(
                  icon: const Icon(Icons.format_color_reset, size: 16),
                  label: const Text('No Fill'),
                  onPressed: () {
                    state.applyStyleToSelection(
                      (s) => s.copyWith(fillColor: null),
                    );
                    Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  void _showShapePicker(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.crop_square),
                title: const Text('Rectangle'),
                onTap: () {
                  Navigator.pop(ctx);
                  onClose();
                  state.setDrawingShapeType(ShapeType.rectangle);
                },
              ),
              ListTile(
                leading: const Icon(Icons.crop_square_sharp),
                title: const Text('Rounded Rectangle'),
                onTap: () {
                  Navigator.pop(ctx);
                  onClose();
                  state.setDrawingShapeType(ShapeType.roundedRectangle);
                },
              ),
              ListTile(
                leading: const Icon(Icons.circle_outlined),
                title: const Text('Oval / Circle'),
                onTap: () {
                  Navigator.pop(ctx);
                  onClose();
                  state.setDrawingShapeType(ShapeType.ellipse);
                },
              ),
              ListTile(
                leading: const Icon(Icons.horizontal_rule),
                title: const Text('Line'),
                onTap: () {
                  Navigator.pop(ctx);
                  onClose();
                  state.setDrawingShapeType(ShapeType.line);
                },
              ),
              ListTile(
                leading: const Icon(Icons.arrow_right_alt),
                title: const Text('Arrow'),
                onTap: () {
                  Navigator.pop(ctx);
                  onClose();
                  state.setDrawingShapeType(ShapeType.arrow);
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MobileToggleButton extends StatelessWidget {
  const _MobileToggleButton({
    required this.icon,
    required this.isSelected,
    required this.onTap,
    required this.tooltip,
  });

  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? const Color(0xFFE2F0D9) : Colors.transparent,
      borderRadius: BorderRadius.circular(4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: isSelected
                  ? AppColors.primaryContainer
                  : AppColors.neutralBorder,
              width: 0.8,
            ),
          ),
          child: Icon(
            icon,
            size: 18,
            color: isSelected
                ? AppColors.primaryContainer
                : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _MobileIconButton extends StatelessWidget {
  const _MobileIconButton({
    required this.icon,
    required this.onTap,
    required this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: AppColors.neutralBorder, width: 0.8),
        ),
        child: Icon(icon, size: 16, color: AppColors.textPrimary),
      ),
    );
  }
}

class _MobileBorderChip extends StatelessWidget {
  const _MobileBorderChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: onTap,
      child: Text(label, style: const TextStyle(fontSize: 11)),
    );
  }
}

class _MobileActionTile extends StatelessWidget {
  const _MobileActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
      leading: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(icon, size: 18, color: AppColors.primaryContainer),
      ),
      title: Text(
        title,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
      ),
      trailing: const Icon(
        Icons.chevron_right,
        size: 16,
        color: AppColors.textSecondary,
      ),
      onTap: onTap,
    );
  }
}
