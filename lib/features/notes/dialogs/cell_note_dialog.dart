import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/cell/cell_coordinate.dart';
import '../../../domain/note/cell_note.dart';

/// Modal dialog for inserting, editing, or deleting a cell note.
class CellNoteDialog extends StatefulWidget {
  const CellNoteDialog({
    super.key,
    required this.state,
    required this.targetCoordinate,
  });

  final WorkbookState state;
  final CellCoordinate targetCoordinate;

  /// Shows the note dialog for the selected cell in [state].
  static Future<void> show(BuildContext context, WorkbookState state) {
    final targetCoord = state.selection.primaryCell;
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) =>
          CellNoteDialog(state: state, targetCoordinate: targetCoord),
    );
  }

  @override
  State<CellNoteDialog> createState() => _CellNoteDialogState();
}

class _CellNoteDialogState extends State<CellNoteDialog> {
  late final TextEditingController _textController;
  late final CellNote? _existingNote;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _existingNote = widget.state.getNote(widget.targetCoordinate);
    _textController = TextEditingController(text: _existingNote?.text ?? '');
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _handleSave() {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      setState(() {
        _errorMessage = 'Note text cannot be empty.';
      });
      return;
    }

    widget.state.setNote(coordinate: widget.targetCoordinate, text: text);
    Navigator.of(context).pop();
  }

  void _handleDelete() {
    widget.state.removeNote(widget.targetCoordinate);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = _existingNote != null;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      backgroundColor: AppColors.canvasWhite,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 400),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  const Icon(
                    Icons.comment_outlined,
                    color: AppColors.primaryContainer,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    isEditing ? 'Edit Note' : 'New Note',
                    style: const TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.recessedChrome,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: AppColors.neutralBorder),
                    ),
                    child: Text(
                      'Cell: ${widget.targetCoordinate.a1}',
                      style: const TextStyle(
                        fontFamily: AppTypography.monoFontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    splashRadius: 18,
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Cancel',
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Text Field
              Expanded(
                child: TextField(
                  controller: _textController,
                  autofocus: true,
                  maxLines: null,
                  expands: true,
                  textAlignVertical: TextAlignVertical.top,
                  onChanged: (_) {
                    if (_errorMessage != null) {
                      setState(() {
                        _errorMessage = null;
                      });
                    }
                  },
                  style: const TextStyle(
                    fontFamily: AppTypography.uiFontFamily,
                    fontSize: 14,
                    color: AppColors.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Enter your note here...',
                    hintStyle: const TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                    filled: true,
                    fillColor: const Color(
                      0xFFFFFFE1,
                    ), // Classic pale yellow post-it note color
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6),
                      borderSide: const BorderSide(
                        color: AppColors.neutralBorder,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6),
                      borderSide: const BorderSide(
                        color: AppColors.neutralBorder,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6),
                      borderSide: const BorderSide(
                        color: AppColors.primaryContainer,
                        width: 1.5,
                      ),
                    ),
                    contentPadding: const EdgeInsets.all(12),
                  ),
                ),
              ),

              if (_errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorMessage!,
                  style: const TextStyle(
                    fontFamily: AppTypography.uiFontFamily,
                    fontSize: 12,
                    color: AppColors.errorRed,
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // Action Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (isEditing) ...[
                    TextButton.icon(
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 16,
                        color: AppColors.errorRed,
                      ),
                      label: const Text(
                        'Delete Note',
                        style: TextStyle(
                          color: AppColors.errorRed,
                          fontSize: 13,
                        ),
                      ),
                      onPressed: _handleDelete,
                    ),
                    const Spacer(),
                  ],
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textPrimary,
                      side: const BorderSide(color: AppColors.neutralBorder),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _handleSave,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryContainer,
                      foregroundColor: AppColors.canvasWhite,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    child: const Text('Save Note'),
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
