import '../../domain/domain.dart';
import 'command.dart';

/// Reversible command that creates, edits, or removes a cell comment.
class SetCellCommentCommand extends Command {
  SetCellCommentCommand({
    required this.worksheet,
    required this.coordinate,
    required this.oldComment,
    required this.newComment,
  });

  final Worksheet worksheet;
  final CellCoordinate coordinate;
  final CellComment? oldComment;
  final CellComment? newComment;

  @override
  String get description => newComment == null
      ? 'Delete Comment'
      : oldComment == null
      ? 'New Comment'
      : 'Edit Comment';

  @override
  void execute() {
    if (newComment == null) {
      worksheet.removeComment(coordinate);
    } else {
      worksheet.setComment(newComment!);
    }
  }

  @override
  void undo() {
    if (oldComment == null) {
      worksheet.removeComment(coordinate);
    } else {
      worksheet.setComment(oldComment!);
    }
  }
}
