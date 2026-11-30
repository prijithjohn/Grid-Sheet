import '../../domain/domain.dart';
import 'command.dart';

/// Reversible command that inserts a [SheetPicture] onto a worksheet.
class InsertPictureCommand extends Command {
  InsertPictureCommand({required this.worksheet, required this.picture});

  final Worksheet worksheet;
  final SheetPicture picture;

  @override
  String get description => 'Insert Picture "${picture.name}"';

  @override
  void execute() {
    worksheet.addPicture(picture);
  }

  @override
  void undo() {
    worksheet.removePicture(picture.id);
  }
}

/// Reversible command that deletes a [SheetPicture] from a worksheet.
class DeletePictureCommand extends Command {
  DeletePictureCommand({required this.worksheet, required this.picture});

  final Worksheet worksheet;
  final SheetPicture picture;

  @override
  String get description => 'Delete Picture "${picture.name}"';

  @override
  void execute() {
    worksheet.removePicture(picture.id);
  }

  @override
  void undo() {
    worksheet.addPicture(picture);
  }
}

/// Reversible command that updates an existing [SheetPicture] (position, dimensions).
class UpdatePictureCommand extends Command {
  UpdatePictureCommand({
    required this.worksheet,
    required this.oldPicture,
    required this.newPicture,
  });

  final Worksheet worksheet;
  final SheetPicture oldPicture;
  final SheetPicture newPicture;

  @override
  String get description => 'Modify Picture "${newPicture.name}"';

  @override
  void execute() {
    worksheet.updatePicture(newPicture);
  }

  @override
  void undo() {
    worksheet.updatePicture(oldPicture);
  }
}
