import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';

import '../../../core/keyboard/desktop_shortcuts.dart';

import '../../../core/theme/app_colors.dart';

import '../../../data/import_export/clipboard_manager.dart';

import '../../../domain/domain.dart';

import '../../file_management/file_management.dart';

import '../../filtering/filtering.dart';

import '../../find_replace/find_replace.dart';

import '../../formula_bar/widgets/formula_bar.dart';

import '../../grid/widgets/grid_viewport.dart';

import '../../grid/widgets/status_bar.dart';

import '../../../core/commands/paste_special_command.dart';
import '../../import_export/dialogs/paste_special_dialog.dart';
import '../../import_export/dialogs/csv_import_dialog.dart';

import '../../sorting/sorting.dart';

import '../../worksheets/widgets/sheet_tab_strip.dart';

import '../widgets/ribbon_bar.dart';

import '../widgets/window_title_bar.dart';

import '../../../core/responsive/responsive_layout.dart';

import '../../mobile/widgets/mobile_action_sheet.dart';

import '../../mobile/widgets/mobile_app_bar.dart';

import '../../mobile/widgets/mobile_formula_bar.dart';

import '../../mobile/widgets/mobile_ribbon_bottom_bar.dart';

import '../../mobile/widgets/mobile_sheet_selector.dart';

import '../../print/dialogs/print_preview_dialog.dart';

/// Master desktop spreadsheet workspace screen coordinating all chrome zones, grid,

/// and file persistence workflows.

class WorkbookScreen extends StatefulWidget {
  const WorkbookScreen({super.key, required this.state, this.fileController});

  final WorkbookState state;

  final FileWorkflowController? fileController;

  @override
  State<WorkbookScreen> createState() => _WorkbookScreenState();
}

class _WorkbookScreenState extends State<WorkbookScreen> {
  late final FileWorkflowController _fileController;

  late final bool _ownsController;

  final ClipboardManager _clipboard = const ClipboardManager();

  final CsvImportWorkflow _csvImport = const CsvImportWorkflow();

  MobileTab? _activeMobileTab;

  @override
  void initState() {
    super.initState();

    widget.state.addListener(_onStateChanged);

    if (widget.fileController != null) {
      _fileController = widget.fileController!;

      _ownsController = false;
    } else {
      _fileController = FileWorkflowController(state: widget.state);

      _ownsController = true;
    }

    // Check for crash recovery journals on startup

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !kIsWeb) {
        _fileController.checkRecoveryOnStartup(context);
      }
    });
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);

    if (_ownsController) {
      _fileController.dispose();
    }

    super.dispose();
  }

  void _onStateChanged() {
    final alert = widget.state.protectionAlert;

    if (alert != null && mounted) {
      widget.state.clearProtectionAlert();

      ScaffoldMessenger.of(context).hideCurrentSnackBar();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.lock_outline, color: Colors.white, size: 20),

              const SizedBox(width: 8),

              Expanded(child: Text(alert)),
            ],
          ),

          backgroundColor: const Color(0xFFC00000),

          duration: const Duration(seconds: 3),

          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _handleClose() async {
    if (widget.state.isDirty) {
      final action = await UnsavedChangesDialog.show(
        context,

        fileName: widget.state.filePath ?? widget.state.title,
      );

      if (action == UnsavedChangesAction.cancel || action == null) {
        return;
      }

      if (action == UnsavedChangesAction.save) {
        if (!mounted) return;

        final saved = await _fileController.save(context: context);

        if (!saved) return;
      }
    }
  }

  Future<void> _handleCopy() async {
    await _clipboard.copySelection(widget.state);
  }

  Future<void> _handleCut() async {
    await _clipboard.cutSelection(widget.state);
  }

  Future<void> _handlePaste() async {
    await _clipboard.pasteAtCursor(widget.state);
  }

  Future<void> _handlePasteSpecial() async {
    final options = await PasteSpecialDialog.show(context);
    if (options != null && mounted) {
      await _clipboard.pasteSpecialAtCursor(widget.state, options);
    }
  }

  Future<void> _handlePasteSpecialWithOptions(
    PasteSpecialOptions options,
  ) async {
    await _clipboard.pasteSpecialAtCursor(widget.state, options);
  }

  Future<void> _handleImportCsv() async {
    if (!mounted) return;

    await _csvImport.run(context, widget.state);
  }

  Future<void> _handleExportCsv() async {
    if (!mounted) return;

    await _fileController.exportCsv(context: context);
  }

  Future<void> _handleExportTsv() async {
    if (!mounted) return;

    await _fileController.exportTsv(context: context);
  }

  Future<void> _handleExportXlsx() async {
    if (!mounted) return;

    await _fileController.exportXlsx(context: context);
  }

  Future<void> _handleImportXlsx() async {
    if (!mounted) return;

    await _fileController.importXlsx(context: context);
  }

  Future<void> _handleFind() async {
    if (!mounted) return;

    await FindReplaceDialog.show(context, state: widget.state, initialTab: 0);
  }

  Future<void> _handleReplace() async {
    if (!mounted) return;

    await FindReplaceDialog.show(context, state: widget.state, initialTab: 1);
  }

  Future<void> _handleSort() async {
    if (!mounted) return;

    await SortDialog.show(context, state: widget.state);
  }

  void _handleQuickSort({required bool ascending}) {
    final curr = widget.state.selection.primaryCell;

    var range = widget.state.selection.activeRange;

    if (range.isSingleCell) {
      final maxCol = widget.state.activeWorksheet.maxPopulatedCol;

      final maxRow = widget.state.activeWorksheet.maxPopulatedRow;

      if (maxCol >= 0 && maxRow >= 0) {
        range = CellRange(
          const CellCoordinate(0, 0),

          CellCoordinate(maxRow, maxCol),
        );
      }
    }

    final cmd = SortRangeCommand(
      worksheet: widget.state.activeWorksheet,

      options: SortOptions(
        range: range,

        sortColumn: curr.col.clamp(range.leftCol, range.rightCol),

        ascending: ascending,
      ),

      engine: widget.state.formulaEngine,

      workbook: widget.state.workbook,
    );

    widget.state.executeCommand(cmd);
  }

  bool _isBackstageOpen = false;

  Future<void> _handleColumnFilter() async {
    if (!mounted) return;

    await ColumnFilterDialog.show(
      context,

      state: widget.state,

      colIndex: widget.state.selection.primaryCell.col,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,

      builder: (context, _) {
        if (_isBackstageOpen) {
          return BackstageScreen(
            state: widget.state,

            onBack: () => setState(() => _isBackstageOpen = false),

            onNew: () async {
              await _fileController.newWorkbook(context: context);

              if (mounted) setState(() => _isBackstageOpen = false);
            },

            onOpen: () async {
              final ok = await _fileController.open(context: context);

              if (ok && mounted) setState(() => _isBackstageOpen = false);
            },

            onImportXlsx: () async {
              await _handleImportXlsx();

              if (mounted) setState(() => _isBackstageOpen = false);
            },

            onImportCsv: () {
              setState(() => _isBackstageOpen = false);

              _handleImportCsv();
            },

            onSave: () => _fileController.save(context: context),

            onSaveAs: () => _fileController.saveAs(context: context),

            onDownloadGsheet: () =>
                _fileController.downloadGsheet(context: context),

            onDownloadXlsx: () =>
                _fileController.downloadXlsx(context: context),

            onExportXlsx: _handleExportXlsx,
            onExportPdf: () => _fileController.exportPdf(context: context),
            onExportCsv: _handleExportCsv,

            onExportTsv: _handleExportTsv,

            onClose: _handleClose,

            onOpenPath: (path) async {
              final ok = await _fileController.openFromPath(
                path,

                context: context,
              );

              if (ok && mounted) setState(() => _isBackstageOpen = false);
            },

            recentFilesService: _fileController.recentFilesService,
          );
        }

        return ResponsiveLayout(
          mobile: (context) => _buildMobileLayout(context),

          tablet: (context) => _buildTabletLayout(context),

          desktop: (context) => _buildDesktopLayout(context),
        );
      },
    );
  }

  Widget _buildDesktopLayout(BuildContext context) {
    return DesktopShortcuts(
      state: widget.state,

      onSave: () => _fileController.save(context: context),

      onSaveAs: () => _fileController.saveAs(context: context),

      onOpen: () => _fileController.open(context: context),

      onNew: () => _fileController.newWorkbook(context: context),

      onCopy: _handleCopy,

      onCut: _handleCut,

      onPaste: _handlePaste,
      onPasteSpecial: _handlePasteSpecial,

      onFind: _handleFind,

      onReplace: _handleReplace,

      onFillDown: widget.state.fillDownSelection,

      onFillRight: widget.state.fillRightSelection,

      child: Scaffold(
        backgroundColor: AppColors.canvasWhite,

        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            // 1. Title Command Bar (36px)

            WindowTitleBar(
              state: widget.state,

              onSave: () => _fileController.save(context: context),

              onClose: _handleClose,
            ),

            // 2. Ribbon Command Bar (88px / 32px)
            RibbonBar(
              state: widget.state,

              onFileTap: () => setState(() => _isBackstageOpen = true),

              onNew: () => _fileController.newWorkbook(context: context),

              onOpen: () => _fileController.open(context: context),

              onSave: () => _fileController.save(context: context),

              onSaveAs: () => _fileController.saveAs(context: context),

              onDownload: () => _fileController.showDownloadDialog(context),

              onCopy: _handleCopy,

              onCut: _handleCut,

              onPaste: _handlePaste,
              onPasteSpecial: _handlePasteSpecial,
              onPasteSpecialWithOptions: _handlePasteSpecialWithOptions,

              onImportCsv: _handleImportCsv,

              onExportCsv: _handleExportCsv,

              onExportTsv: _handleExportTsv,

              onFind: _handleFind,

              onReplace: _handleReplace,

              onSort: _handleSort,

              onSortAsc: () => _handleQuickSort(ascending: true),

              onSortDesc: () => _handleQuickSort(ascending: false),

              onToggleFilter: widget.state.toggleFilter,

              onColumnFilter: _handleColumnFilter,

              onClearFilter: widget.state.clearAllFilters,

              onFillDown: widget.state.fillDownSelection,

              onFillRight: widget.state.fillRightSelection,

              onInsertRow: widget.state.insertRowAtActive,

              onDeleteRow: widget.state.deleteRowAtActive,

              onInsertCol: widget.state.insertColumnAtActive,

              onDeleteCol: widget.state.deleteColumnAtActive,

              onFreezePanes: () {
                final curr = widget.state.selection.primaryCell;

                widget.state.setFreezePanes(rows: curr.row, cols: curr.col);
              },

              onUnfreezePanes: widget.state.unfreezePanes,
            ),

            // 3. Formula Bar (28px)
            AnimatedBuilder(
              animation: widget.state,

              builder: (context, _) =>
                  widget.state.activeWorksheet.showFormulaBar
                  ? FormulaBar(state: widget.state)
                  : const SizedBox.shrink(),
            ),

            // 4. Main Spreadsheet Grid Canvas (Expanded)
            Expanded(child: GridViewport(state: widget.state)),

            // 5. Sheet Tab Strip (28px)
            SheetTabStrip(state: widget.state),

            // 6. Status Bar (22px)
            StatusBar(state: widget.state),
          ],
        ),
      ),
    );
  }

  Widget _buildTabletLayout(BuildContext context) {
    // Tablet layout: High-productivity interface combining desktop-grade RibbonBar
    // and FormulaBar with touch gestures (pinch-to-zoom, touch handles, long-press menu).
    return _buildDesktopLayout(context);
  }

  Widget _buildMobileLayout(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvasWhite,

      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          // 1. Mobile App Bar (48px)
          MobileAppBar(
            state: widget.state,
            onFileTap: () => setState(() => _isBackstageOpen = true),
            onSave: () => _fileController.save(context: context),

            onSaveAs: () => _fileController.saveAs(context: context),

            onExportXlsx: _handleExportXlsx,
            onExportPdf: () => _fileController.exportPdf(context: context),
            onExportCsv: _handleExportCsv,

            onExportTsv: _handleExportTsv,

            onImportXlsx: () => _handleImportXlsx(),

            onImportCsv: _handleImportCsv,

            onFind: _handleFind,

            onNew: () => _fileController.newWorkbook(context: context),

            onOpen: () => _fileController.open(context: context),

            onPrint: () => PrintPreviewDialog.show(context, widget.state),
          ),

          // 2. Mobile Formula Bar (Compact, expandable with helper chips)
          AnimatedBuilder(
            animation: widget.state,

            builder: (context, _) => widget.state.activeWorksheet.showFormulaBar
                ? MobileFormulaBar(state: widget.state)
                : const SizedBox.shrink(),
          ),

          // 3. Main Grid Viewport (occupies maximum available screen)
          Expanded(child: GridViewport(state: widget.state)),

          // 4. Mobile Action Sheet (opened when tab is tapped)
          if (_activeMobileTab != null)
            MobileActionSheet(
              state: widget.state,

              tab: _activeMobileTab!,

              onClose: () => setState(() => _activeMobileTab = null),
            ),

          // 5. Mobile Sheet Selector Strip (34px)
          MobileSheetSelector(state: widget.state),

          // 6. Mobile Ribbon Bottom Navigation Bar (48px)
          MobileRibbonBottomBar(
            activeTab: _activeMobileTab,

            onTabSelected: (tab) => setState(() => _activeMobileTab = tab),
          ),
        ],
      ),
    );
  }
}
