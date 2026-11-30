import '../../domain/domain.dart';
import 'command.dart';

/// Command to add a conditional formatting rule to a worksheet with full undo/redo.
class AddConditionalRuleCommand extends Command {
  AddConditionalRuleCommand({required this.worksheet, required this.rule});

  final Worksheet worksheet;
  final ConditionalFormatRule rule;

  @override
  String get description => 'Apply Conditional Formatting (${rule.type.name})';

  @override
  void execute() {
    worksheet.addConditionalRule(rule);
  }

  @override
  void undo() {
    worksheet.removeConditionalRule(rule.id);
  }
}

/// Command to clear conditional formatting rules with full undo/redo.
class ClearConditionalRulesCommand extends Command {
  ClearConditionalRulesCommand({required this.worksheet, this.range});

  final Worksheet worksheet;
  final CellRange? range;

  late final List<ConditionalFormatRule> _removedRules;
  bool _executedOnce = false;

  @override
  String get description => range != null
      ? 'Clear Conditional Formatting from Selection'
      : 'Clear Conditional Formatting from Sheet';

  @override
  void execute() {
    if (!_executedOnce) {
      if (range == null) {
        _removedRules = List.of(worksheet.conditionalRules);
      } else {
        _removedRules = worksheet.conditionalRules
            .where((r) => r.range.intersects(range!))
            .toList();
      }
      _executedOnce = true;
    }

    worksheet.clearConditionalRules(range);
  }

  @override
  void undo() {
    for (final rule in _removedRules) {
      worksheet.addConditionalRule(rule);
    }
  }
}
