import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../domain/note/cell_comment.dart';
import '../dialogs/cell_comment_dialog.dart';

class CellCommentPreviewCard extends StatelessWidget {
  const CellCommentPreviewCard({
    super.key,
    required this.state,
    required this.comment,
    required this.cellRect,
    this.topOffset = 0,
  });

  final WorkbookState state;
  final CellComment comment;
  final Rect cellRect;
  final double topOffset;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: cellRect.right + 6,
      top: cellRect.top + topOffset,
      child: Material(
        elevation: 4,
        borderRadius: BorderRadius.circular(6),
        color: const Color(0xFFEAF2FF),
        child: Container(
          constraints: const BoxConstraints(
            minWidth: 180,
            maxWidth: 260,
            maxHeight: 220,
          ),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFF9BBCEB)),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Comment · ${comment.coordinate.a1}',
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Edit Comment',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => CellCommentDialog.show(
                      context,
                      state: state,
                      targetCoordinate: comment.coordinate,
                    ),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                  ),
                  IconButton(
                    tooltip: 'Hide Comment',
                    visualDensity: VisualDensity.compact,
                    onPressed: () =>
                        state.hideComment(comment.sheetId, comment.coordinate),
                    icon: const Icon(Icons.visibility_off_outlined, size: 16),
                  ),
                ],
              ),
              Flexible(child: SingleChildScrollView(child: Text(comment.text))),
            ],
          ),
        ),
      ),
    );
  }
}
