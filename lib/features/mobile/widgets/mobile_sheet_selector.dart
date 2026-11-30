import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import 'mobile_zoom_control.dart';

/// Compact sheet navigation strip for mobile screens with a sheet manager bottom sheet.
class MobileSheetSelector extends StatelessWidget {
  const MobileSheetSelector({super.key, required this.state});

  final WorkbookState state;

  void _showSheetManager(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.canvasWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final activeIndex = state.activeSheetIndex;
            final sheets = state.sheets;

            return SafeArea(
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.5,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header
                    Row(
                      children: [
                        const Icon(
                          Icons.layers_outlined,
                          color: AppColors.primaryContainer,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Worksheets',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('Add Sheet'),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.primaryContainer,
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () {
                            state.addWorksheet();
                            state.setActiveSheetIndex(state.sheets.length - 1);
                            setModalState(() {});
                          },
                        ),
                      ],
                    ),
                    const Divider(height: 16, color: AppColors.neutralBorder),

                    // Sheet List
                    Expanded(
                      child: ListView.separated(
                        itemCount: sheets.length,
                        separatorBuilder: (_, index) =>
                            const Divider(height: 1, indent: 40),
                        itemBuilder: (context, index) {
                          final isSelected = index == activeIndex;
                          final sheet = sheets[index];

                          return ListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 4,
                            ),
                            leading: Icon(
                              isSelected
                                  ? Icons.check_circle_rounded
                                  : Icons.article_outlined,
                              color: isSelected
                                  ? AppColors.primaryContainer
                                  : AppColors.textSecondary,
                              size: 20,
                            ),
                            title: Text(
                              sheet.name,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                color: isSelected
                                    ? AppColors.primaryContainer
                                    : AppColors.textPrimary,
                              ),
                            ),
                            trailing: PopupMenuButton<String>(
                              icon: const Icon(Icons.more_horiz, size: 18),
                              onSelected: (val) {
                                if (val == 'rename') {
                                  _promptRename(context, index, sheet.name);
                                } else if (val == 'delete') {
                                  if (sheets.length <= 1) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'A workbook must contain at least one worksheet.',
                                        ),
                                        duration: Duration(seconds: 2),
                                      ),
                                    );
                                    return;
                                  }
                                  state.removeWorksheetAt(index);
                                  setModalState(() {});
                                }
                              },
                              itemBuilder: (context) => [
                                const PopupMenuItem(
                                  value: 'rename',
                                  child: Row(
                                    children: [
                                      Icon(Icons.edit_outlined, size: 16),
                                      SizedBox(width: 8),
                                      Text('Rename'),
                                    ],
                                  ),
                                ),
                                if (sheets.length > 1)
                                  const PopupMenuItem(
                                    value: 'delete',
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.delete_outline,
                                          size: 16,
                                          color: AppColors.errorRed,
                                        ),
                                        SizedBox(width: 8),
                                        Text(
                                          'Delete',
                                          style: TextStyle(
                                            color: AppColors.errorRed,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                            onTap: () {
                              state.setActiveSheetIndex(index);
                              Navigator.pop(ctx);
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _promptRename(BuildContext context, int index, String currentName) {
    final controller = TextEditingController(text: currentName);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Sheet', style: TextStyle(fontSize: 15)),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            isDense: true,
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryContainer,
            ),
            onPressed: () {
              final newName = controller.text.trim();
              if (newName.isNotEmpty) {
                state.renameWorksheet(index, newName);
              }
              Navigator.pop(ctx);
            },
            child: const Text('Rename', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final activeSheet = state.activeWorksheet;

        return Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: const BoxDecoration(
            color: Color(0xFFF9FAFB),
            border: Border(
              top: BorderSide(color: AppColors.neutralBorder, width: 1),
              bottom: BorderSide(color: AppColors.neutralBorder, width: 0.5),
            ),
          ),
          child: Row(
            children: [
              // Current Sheet Button
              InkWell(
                onTap: () => _showSheetManager(context),
                borderRadius: BorderRadius.circular(4),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: AppColors.primaryContainer.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.table_chart_rounded,
                        size: 14,
                        color: AppColors.primaryContainer,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        activeSheet.name,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryContainer,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.arrow_drop_up_rounded,
                        size: 16,
                        color: AppColors.primaryContainer,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),

              // Quick Add Sheet Button
              IconButton(
                icon: const Icon(
                  Icons.add_rounded,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
                tooltip: 'Add new worksheet',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                onPressed: () {
                  state.addWorksheet();
                  state.setActiveSheetIndex(state.sheets.length - 1);
                },
              ),
              const Spacer(),

              // Cell stats indicator on wider displays
              if (MediaQuery.sizeOf(context).width > 420) ...[
                Text(
                  '${activeSheet.populatedCells.length} cells',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 8),
              ],

              // Mobile Zoom Controls [ − ] [ 100% ] [ + ]
              MobileZoomControl(state: state),
            ],
          ),
        );
      },
    );
  }
}
