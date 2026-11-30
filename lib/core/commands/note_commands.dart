import '../../domain/domain.dart';
import 'command.dart';

/// Reversible command that creates, updates, or removes a cell note / comment.
class SetCellNoteCommand extends Command {
  SetCellNoteCommand({
    required this.worksheet,
    required this.coordinate,
    required this.oldNote,
    required this.newNote,
    String? description,
  }) : description =
           description ??
           (newNote != null
               ? (oldNote == null ? 'Insert Note' : 'Edit Note')
               : 'Delete Note');

  final Worksheet worksheet;
  final CellCoordinate coordinate;
  final CellNote? oldNote;
  final CellNote? newNote;

  @override
  final String description;

  @override
  void execute() {
    if (newNote != null) {
      worksheet.setNote(newNote!);
    } else {
      worksheet.removeNote(coordinate);
    }
  }

  @override
  void undo() {
    if (oldNote != null) {
      worksheet.setNote(oldNote!);
    } else {
      worksheet.removeNote(coordinate);
    }
  }
}
