import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../domain/domain.dart';
import '../dialogs/hyperlink_dialog.dart';

/// Floating hover/selection preview card for a cell hyperlink.
///
/// Provides quick actions to Open, Edit, and Remove the hyperlink without
/// requiring complex modal interactions.
class CellHyperlinkPreviewCard extends StatelessWidget {
  const CellHyperlinkPreviewCard({
    super.key,
    required this.state,
    required this.hyperlink,
    required this.cellRect,
  });

  final WorkbookState state;
  final CellHyperlink hyperlink;
  final Rect cellRect;

  Future<void> _handleOpen(BuildContext context) async {
    final success = await state.openHyperlink(hyperlink.url);
    if (!success && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not open link: ${hyperlink.url}'),
          backgroundColor: AppColors.errorRed,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  void _handleEdit(BuildContext context) {
    HyperlinkDialog.show(context, state, coordinate: hyperlink.coordinate);
  }

  void _handleRemove() {
    state.removeHyperlink(hyperlink.coordinate);
  }

  @override
  Widget build(BuildContext context) {
    // Position card directly below cell (or above if close to bottom)
    final double cardTop = cellRect.bottom + 4;
    final double cardLeft = cellRect.left.clamp(4.0, double.infinity);

    return Positioned(
      left: cardLeft,
      top: cardTop,
      child: Material(
        elevation: 4,
        borderRadius: BorderRadius.circular(6),
        color: Colors.white,
        shadowColor: Colors.black26,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 360, minHeight: 34),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: AppColors.neutralBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.link, size: 16, color: AppColors.primary),
              const SizedBox(width: 8),

              // URL & optional tooltip
              Flexible(
                child: InkWell(
                  key: const Key('hyperlink_preview_open_text'),
                  onTap: () => _handleOpen(context),
                  borderRadius: BorderRadius.circular(3),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (hyperlink.tooltip != null &&
                            hyperlink.tooltip!.isNotEmpty) ...[
                          Text(
                            hyperlink.tooltip!,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        Text(
                          hyperlink.url,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.primary,
                            decoration: TextDecoration.underline,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 8),
              Container(width: 1, height: 18, color: AppColors.neutralBorder),
              const SizedBox(width: 4),

              // Open in new tab/window button
              IconButton(
                key: const Key('hyperlink_preview_open_button'),
                icon: const Icon(
                  Icons.open_in_new,
                  size: 15,
                  color: AppColors.primary,
                ),
                tooltip: 'Open Link (Ctrl+Click)',
                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                padding: EdgeInsets.zero,
                splashRadius: 14,
                onPressed: () => _handleOpen(context),
              ),

              // Edit button
              IconButton(
                key: const Key('hyperlink_preview_edit_button'),
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 15,
                  color: AppColors.textSecondary,
                ),
                tooltip: 'Edit Link (Ctrl+K)',
                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                padding: EdgeInsets.zero,
                splashRadius: 14,
                onPressed: () => _handleEdit(context),
              ),

              // Remove button
              IconButton(
                key: const Key('hyperlink_preview_remove_button'),
                icon: const Icon(
                  Icons.link_off_outlined,
                  size: 15,
                  color: AppColors.errorRed,
                ),
                tooltip: 'Remove Link',
                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                padding: EdgeInsets.zero,
                splashRadius: 14,
                onPressed: _handleRemove,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
