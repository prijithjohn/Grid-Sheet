import '../../domain/domain.dart';
import 'command.dart';

/// Reversible command that sets, updates, or removes a hyperlink on a spreadsheet cell,
/// atomically managing the cell's display text and visual styling.
class SetHyperlinkCommand extends Command {
  SetHyperlinkCommand({
    required this.worksheet,
    required this.coordinate,
    required this.oldCell,
    required this.newCell,
    required this.oldHyperlink,
    required this.newHyperlink,
    String? description,
  }) : description =
           description ??
           (newHyperlink != null
               ? (oldHyperlink == null ? 'Insert Hyperlink' : 'Edit Hyperlink')
               : 'Remove Hyperlink');

  final Worksheet worksheet;
  final CellCoordinate coordinate;
  final Cell oldCell;
  final Cell newCell;
  final CellHyperlink? oldHyperlink;
  final CellHyperlink? newHyperlink;

  @override
  final String description;

  @override
  void execute() {
    worksheet.setCell(newCell);
    if (newHyperlink != null) {
      worksheet.setHyperlink(newHyperlink!);
    } else {
      worksheet.removeHyperlink(coordinate);
    }
  }

  @override
  void undo() {
    worksheet.setCell(oldCell);
    if (oldHyperlink != null) {
      worksheet.setHyperlink(oldHyperlink!);
    } else {
      worksheet.removeHyperlink(coordinate);
    }
  }
}
