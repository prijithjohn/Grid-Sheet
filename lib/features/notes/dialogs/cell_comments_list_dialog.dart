import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';

class CellCommentsListDialog extends StatelessWidget {
  const CellCommentsListDialog({super.key, required this.state});

  final WorkbookState state;

  static Future<void> show(BuildContext context, WorkbookState state) async {
    state.setShowAllComments(true);
    await showDialog<void>(
      context: context,
      builder: (_) => CellCommentsListDialog(state: state),
    );
    state.setShowAllComments(false);
  }

  @override
  Widget build(BuildContext context) {
    final entries =
        [
          for (
            var sheetIndex = 0;
            sheetIndex < state.workbook.sheets.length;
            sheetIndex++
          )
            for (final comment
                in state.workbook.sheets[sheetIndex].comments.values)
              (sheetIndex: sheetIndex, comment: comment),
        ]..sort((left, right) {
          final sheetOrder = left.sheetIndex.compareTo(right.sheetIndex);
          if (sheetOrder != 0) return sheetOrder;
          final rowOrder = left.comment.coordinate.row.compareTo(
            right.comment.coordinate.row,
          );
          return rowOrder != 0
              ? rowOrder
              : left.comment.coordinate.col.compareTo(
                  right.comment.coordinate.col,
                );
        });

    return AlertDialog(
      title: const Text('Workbook Comments'),
      content: SizedBox(
        width: 520,
        height: 360,
        child: entries.isEmpty
            ? const Center(
                child: Text('There are no comments in this workbook.'),
              )
            : ListView.separated(
                itemCount: entries.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final entry = entries[index];
                  final sheet = state.workbook.sheets[entry.sheetIndex];
                  final comment = entry.comment;
                  return ListTile(
                    title: Text('${sheet.name}!${comment.coordinate.a1}'),
                    subtitle: Text(
                      comment.text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.arrow_forward),
                    onTap: () {
                      state.setActiveSheetIndex(entry.sheetIndex);
                      state.selectCell(comment.coordinate);
                      state.showComment(sheet.id, comment.coordinate);
                      Navigator.of(context).pop();
                    },
                  );
                },
              ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            state.setShowAllComments(false);
            Navigator.of(context).pop();
          },
          child: const Text('Hide All Comments'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
