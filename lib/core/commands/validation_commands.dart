import '../../domain/domain.dart';
import 'command.dart';

/// Reversible command for adding, updating, or removing a [DataValidationRule] on a [Worksheet].
class SetDataValidationCommand extends Command {
  final Worksheet worksheet;
  final DataValidationRule? oldRule;
  final DataValidationRule? newRule;
  @override
  final String description;

  SetDataValidationCommand({
    required this.worksheet,
    this.oldRule,
    this.newRule,
    this.description = 'Configure Data Validation',
  });

  @override
  void execute() {
    if (oldRule != null) {
      worksheet.removeValidationRule(oldRule!.id);
    }
    if (newRule != null) {
      worksheet.addValidationRule(newRule!);
    }
  }

  @override
  void undo() {
    if (newRule != null) {
      worksheet.removeValidationRule(newRule!.id);
    }
    if (oldRule != null) {
      worksheet.addValidationRule(oldRule!);
    }
  }
}
