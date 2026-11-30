import '../../domain/domain.dart';
import 'command.dart';

/// Reversible command that inserts a [SheetShape] onto a worksheet.
class InsertShapeCommand extends Command {
  InsertShapeCommand({required this.worksheet, required this.shape});

  final Worksheet worksheet;
  final SheetShape shape;

  @override
  String get description => 'Insert Shape "${shape.type.displayName}"';

  @override
  void execute() {
    worksheet.addShape(shape);
  }

  @override
  void undo() {
    worksheet.removeShape(shape.id);
  }
}

/// Reversible command that deletes a [SheetShape] from a worksheet.
class DeleteShapeCommand extends Command {
  DeleteShapeCommand({required this.worksheet, required this.shape});

  final Worksheet worksheet;
  final SheetShape shape;

  @override
  String get description => 'Delete Shape "${shape.type.displayName}"';

  @override
  void execute() {
    worksheet.removeShape(shape.id);
  }

  @override
  void undo() {
    worksheet.addShape(shape);
  }
}

/// Reversible command that updates an existing [SheetShape] (position, dimensions, formatting).
class UpdateShapeCommand extends Command {
  UpdateShapeCommand({
    required this.worksheet,
    required this.oldShape,
    required this.newShape,
  });

  final Worksheet worksheet;
  final SheetShape oldShape;
  final SheetShape newShape;

  @override
  String get description => 'Modify Shape "${newShape.type.displayName}"';

  @override
  void execute() {
    worksheet.updateShape(newShape);
  }

  @override
  void undo() {
    worksheet.updateShape(oldShape);
  }
}
