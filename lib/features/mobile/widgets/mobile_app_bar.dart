import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';

/// Compact, touch-friendly header bar for mobile and tablet views.
class MobileAppBar extends StatelessWidget implements PreferredSizeWidget {
  const MobileAppBar({
    super.key,
    required this.state,
    this.onFileTap,
    this.onSave,
    this.onSaveAs,
    this.onExportXlsx,
    this.onExportPdf,
    this.onExportCsv,
    this.onExportTsv,
    this.onImportXlsx,
    this.onImportCsv,
    this.onFind,
    this.onNew,
    this.onOpen,
    this.onPrint,
  });

  final WorkbookState state;
  final VoidCallback? onFileTap;
  final VoidCallback? onSave;
  final VoidCallback? onSaveAs;
  final VoidCallback? onExportXlsx;
  final VoidCallback? onExportPdf;
  final VoidCallback? onExportCsv;
  final VoidCallback? onExportTsv;
  final VoidCallback? onImportXlsx;
  final VoidCallback? onImportCsv;
  final VoidCallback? onFind;
  final VoidCallback? onNew;
  final VoidCallback? onOpen;
  final VoidCallback? onPrint;

  @override
  Size get preferredSize => const Size.fromHeight(48.0);

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) => Container(
        height: 48.0,
        padding: const EdgeInsets.symmetric(horizontal: 10.0),
        decoration: const BoxDecoration(
          color: AppColors.primaryContainer,
          boxShadow: [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 3,
              offset: Offset(0, 1),
            ),
          ],
        ),
        child: SafeArea(
          bottom: false,
          child: Row(
            children: [
              // App Branding Icon -> File Screen Navigation Trigger
              Tooltip(
                message: 'File menu',
                child: InkWell(
                  key: const Key('mobile_file_menu_button'),
                  onTap: onFileTap,
                  borderRadius: BorderRadius.circular(4),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(
                      Icons.grid_on_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),

              // Workbook Title (truncated gracefully)
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        state.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.1,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),

                    // Save / Sync Status Indicator
                    if (state.isDirty)
                      Tooltip(
                        message: 'Unsaved changes',
                        child: Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: Color(0xFFFFCA28),
                            shape: BoxShape.circle,
                          ),
                        ),
                      )
                    else
                      const Tooltip(
                        message: 'Saved',
                        child: Icon(
                          Icons.cloud_done_outlined,
                          size: 15,
                          color: Colors.white70,
                        ),
                      ),
                  ],
                ),
              ),

              // Quick Actions: Undo & Redo
              IconButton(
                icon: Icon(
                  Icons.undo_rounded,
                  size: 20,
                  color: state.canUndo ? Colors.white : Colors.white38,
                ),
                tooltip: 'Undo',
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: state.canUndo ? state.undo : null,
              ),
              IconButton(
                icon: Icon(
                  Icons.redo_rounded,
                  size: 20,
                  color: state.canRedo ? Colors.white : Colors.white38,
                ),
                tooltip: 'Redo',
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: state.canRedo ? state.redo : null,
              ),

              // Find & Replace Search
              if (onFind != null)
                IconButton(
                  icon: const Icon(
                    Icons.search_rounded,
                    size: 20,
                    color: Colors.white,
                  ),
                  tooltip: 'Find and Replace',
                  padding: const EdgeInsets.all(6),
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  onPressed: onFind,
                ),

              // More Options Menu
              PopupMenuButton<String>(
                icon: const Icon(
                  Icons.more_vert_rounded,
                  size: 20,
                  color: Colors.white,
                ),
                tooltip: 'More options',
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onSelected: (value) {
                  switch (value) {
                    case 'save':
                      onSave?.call();
                      break;
                    case 'save_as':
                      onSaveAs?.call();
                      break;
                    case 'export_xlsx':
                      onExportXlsx?.call();
                      break;
                    case 'export_pdf':
                      onExportPdf?.call();
                      break;
                    case 'export_csv':
                      onExportCsv?.call();
                      break;
                    case 'export_tsv':
                      onExportTsv?.call();
                      break;
                    case 'import_xlsx':
                      onImportXlsx?.call();
                      break;
                    case 'import_csv':
                      onImportCsv?.call();
                      break;
                    case 'print':
                      onPrint?.call();
                      break;
                    case 'new':
                      onNew?.call();
                      break;
                    case 'open':
                      onOpen?.call();
                      break;
                    case 'info':
                      final cells = state.activeWorksheet.populatedCells.length;
                      final sheets = state.sheets.length;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Workbook: $sheets sheets, $cells populated cells.',
                          ),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                      break;
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'save',
                    child: Row(
                      children: [
                        Icon(Icons.save_outlined, size: 18),
                        SizedBox(width: 10),
                        Text('Save'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'save_as',
                    child: Row(
                      children: [
                        Icon(Icons.save_as_outlined, size: 18),
                        SizedBox(width: 10),
                        Text('Save As...'),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: 'export_xlsx',
                    child: Row(
                      children: [
                        Icon(
                          Icons.file_download_outlined,
                          size: 18,
                          color: AppColors.primaryContainer,
                        ),
                        SizedBox(width: 10),
                        Text('Download Excel (.xlsx)'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'export_pdf',
                    child: Row(
                      children: [
                        Icon(
                          Icons.picture_as_pdf_outlined,
                          size: 18,
                          color: AppColors.primaryContainer,
                        ),
                        SizedBox(width: 10),
                        Text('Download PDF (.pdf)'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'export_csv',
                    child: Row(
                      children: [
                        Icon(Icons.file_download_outlined, size: 18),
                        SizedBox(width: 10),
                        Text('Download CSV (.csv)'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'export_tsv',
                    child: Row(
                      children: [
                        Icon(Icons.file_download_outlined, size: 18),
                        SizedBox(width: 10),
                        Text('Download TSV (.tsv)'),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: 'import_xlsx',
                    child: Row(
                      children: [
                        Icon(Icons.file_upload_outlined, size: 18),
                        SizedBox(width: 10),
                        Text('Open / Import Excel...'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'import_csv',
                    child: Row(
                      children: [
                        Icon(Icons.file_upload_outlined, size: 18),
                        SizedBox(width: 10),
                        Text('Import CSV File...'),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: 'new',
                    child: Row(
                      children: [
                        Icon(Icons.add_box_outlined, size: 18),
                        SizedBox(width: 10),
                        Text('New Workbook'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'open',
                    child: Row(
                      children: [
                        Icon(Icons.folder_open_outlined, size: 18),
                        SizedBox(width: 10),
                        Text('Open Workbook...'),
                      ],
                    ),
                  ),
                  if (onPrint != null)
                    const PopupMenuItem(
                      value: 'print',
                      child: Row(
                        children: [
                          Icon(Icons.print_outlined, size: 18),
                          SizedBox(width: 10),
                          Text('Print / Preview...'),
                        ],
                      ),
                    ),
                  const PopupMenuItem(
                    value: 'info',
                    child: Row(
                      children: [
                        Icon(Icons.info_outline, size: 18),
                        SizedBox(width: 10),
                        Text('Workbook Info'),
                      ],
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
