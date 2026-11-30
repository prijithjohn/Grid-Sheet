import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/import_export/clipboard_manager.dart';
import '../../hyperlink/dialogs/hyperlink_dialog.dart';
import '../../import_export/dialogs/paste_special_dialog.dart';
import '../../notes/dialogs/cell_note_dialog.dart';

/// Modal bottom sheet or popup context menu for touch cell actions on mobile.
class MobileCellContextMenu {
  static void show(
    BuildContext context, {
    required WorkbookState state,
    VoidCallback? onOpenFormatting,
  }) {
    final clipboard = const ClipboardManager();
    final address = state.activeCellAddress;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.canvasWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.touch_app_outlined,
                        size: 18,
                        color: AppColors.primaryContainer,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Cell $address Actions',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 24,
                          minHeight: 24,
                        ),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppColors.neutralBorder),

                // Clipboard Action Row (Cut, Copy, Paste, Clear)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 8,
                    horizontal: 12,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _ActionChip(
                        icon: Icons.content_cut_rounded,
                        label: 'Cut',
                        onTap: () async {
                          Navigator.pop(ctx);
                          await clipboard.cutSelection(state);
                        },
                      ),
                      _ActionChip(
                        icon: Icons.content_copy_rounded,
                        label: 'Copy',
                        onTap: () async {
                          Navigator.pop(ctx);
                          await clipboard.copySelection(state);
                        },
                      ),
                      _ActionChip(
                        icon: Icons.content_paste_rounded,
                        label: 'Paste',
                        onTap: () async {
                          Navigator.pop(ctx);
                          await clipboard.pasteAtCursor(state);
                        },
                      ),
                      _ActionChip(
                        icon: Icons.clear_all_rounded,
                        label: 'Clear',
                        onTap: () {
                          Navigator.pop(ctx);
                          state.clearSelection();
                        },
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppColors.neutralBorder),

                // Paste Special
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.content_paste_go,
                    size: 20,
                    color: AppColors.primaryContainer,
                  ),
                  title: const Text(
                    'Paste Special...',
                    style: TextStyle(fontSize: 13),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final options = await PasteSpecialDialog.show(context);
                    if (options != null) {
                      await clipboard.pasteSpecialAtCursor(state, options);
                    }
                  },
                ),

                // Additional Sheet & Cell Operations
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.format_paint_outlined,
                    size: 20,
                    color: AppColors.primaryContainer,
                  ),
                  title: const Text(
                    'Format Cells...',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    onOpenFormatting?.call();
                  },
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.note_add_outlined,
                    size: 20,
                    color: AppColors.primaryContainer,
                  ),
                  title: const Text(
                    'Insert / Edit Note...',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    CellNoteDialog.show(context, state);
                  },
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.link_rounded,
                    size: 20,
                    color: AppColors.primaryContainer,
                  ),
                  title: const Text(
                    'Add Hyperlink...',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    HyperlinkDialog.show(context, state);
                  },
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.table_rows_outlined,
                    size: 20,
                    color: AppColors.primaryContainer,
                  ),
                  title: const Text(
                    'Insert Row Above',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    state.insertRowAtActive();
                  },
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.view_column_outlined,
                    size: 20,
                    color: AppColors.primaryContainer,
                  ),
                  title: const Text(
                    'Insert Column Left',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    state.insertColumnAtActive();
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ActionChip extends StatelessWidget {
  const _ActionChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: AppColors.primaryContainer),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
