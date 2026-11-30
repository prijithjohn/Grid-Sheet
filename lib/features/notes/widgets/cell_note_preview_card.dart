import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/domain.dart';
import '../dialogs/cell_note_dialog.dart';

/// Floating note preview card displayed when a cell with an attached note is selected.
class CellNotePreviewCard extends StatelessWidget {
  const CellNotePreviewCard({
    super.key,
    required this.state,
    required this.note,
    required this.cellRect,
  });

  final WorkbookState state;
  final CellNote note;
  final Rect cellRect;

  void _handleEdit(BuildContext context) {
    CellNoteDialog.show(context, state);
  }

  void _handleDelete() {
    state.removeNote(note.coordinate);
  }

  @override
  Widget build(BuildContext context) {
    // Position card to the right of the cell or below if narrow
    final double cardTop = cellRect.top;
    final double cardLeft = cellRect.right + 6;

    return Positioned(
      left: cardLeft,
      top: cardTop,
      child: Material(
        elevation: 4,
        borderRadius: BorderRadius.circular(6),
        color: const Color(0xFFFFFFE1), // Post-it note soft yellow
        shadowColor: Colors.black26,
        child: Container(
          constraints: const BoxConstraints(
            maxWidth: 240,
            minWidth: 160,
            maxHeight: 200,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFFE1),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: const Color(0xFFD4D47A), width: 1),
          ),
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.comment_outlined,
                    size: 14,
                    color: Color(0xFF8A8A20),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Note (${note.coordinate.a1})',
                    style: const TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF6B6B10),
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    onTap: () => _handleEdit(context),
                    borderRadius: BorderRadius.circular(3),
                    child: const Padding(
                      padding: EdgeInsets.all(2),
                      child: Icon(
                        Icons.edit_outlined,
                        size: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  InkWell(
                    onTap: _handleDelete,
                    borderRadius: BorderRadius.circular(3),
                    child: const Padding(
                      padding: EdgeInsets.all(2),
                      child: Icon(
                        Icons.delete_outline,
                        size: 14,
                        color: AppColors.errorRed,
                      ),
                    ),
                  ),
                ],
              ),
              const Divider(color: Color(0xFFE8E89C), height: 10, thickness: 1),

              // Note text
              Flexible(
                child: SingleChildScrollView(
                  child: Text(
                    note.text,
                    style: const TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 12,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
