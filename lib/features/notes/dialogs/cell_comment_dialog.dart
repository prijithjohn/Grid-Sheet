import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../domain/cell/cell_coordinate.dart';

class CellCommentDialog extends StatefulWidget {
  const CellCommentDialog({
    super.key,
    required this.state,
    required this.targetCoordinate,
  });

  final WorkbookState state;
  final CellCoordinate targetCoordinate;

  static Future<void> show(
    BuildContext context, {
    required WorkbookState state,
    CellCoordinate? targetCoordinate,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => CellCommentDialog(
        state: state,
        targetCoordinate: targetCoordinate ?? state.selection.primaryCell,
      ),
    );
  }

  @override
  State<CellCommentDialog> createState() => _CellCommentDialogState();
}

class _CellCommentDialogState extends State<CellCommentDialog> {
  late final TextEditingController _controller;
  late final bool _editing;
  String? _error;

  @override
  void initState() {
    super.initState();
    final comment = widget.state.getComment(widget.targetCoordinate);
    _editing = comment != null;
    _controller = TextEditingController(text: comment?.text ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    if (_controller.text.trim().isEmpty) {
      setState(() => _error = 'Comment text cannot be empty.');
      return;
    }
    widget.state.setComment(
      coordinate: widget.targetCoordinate,
      text: _controller.text,
    );
    Navigator.of(context).pop();
  }

  void _delete() {
    widget.state.removeComment(widget.targetCoordinate);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return AlertDialog(
      title: Text(_editing ? 'Edit Comment' : 'New Comment'),
      content: SizedBox(
        width: width < 560 ? width * 0.78 : 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Cell ${widget.targetCoordinate.a1} · Local user',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              autofocus: true,
              minLines: 3,
              maxLines: 8,
              maxLength: 4000,
              decoration: InputDecoration(
                hintText: 'Add a comment…',
                errorText: _error,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
          ],
        ),
      ),
      actions: [
        if (_editing)
          TextButton(
            onPressed: _delete,
            child: const Text(
              'Delete Comment',
              style: TextStyle(color: AppColors.errorRed),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
