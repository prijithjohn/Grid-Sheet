import '../../domain/domain.dart';
import '../../features/data_tools/services/subtotal_service.dart';
import 'command.dart';

/// Reversible command that groups a range of rows into an outline level.
class GroupRowsCommand extends Command {
  GroupRowsCommand({
    required this.worksheet,
    required this.startRow,
    required this.endRow,
  });

  final Worksheet worksheet;
  final int startRow;
  final int endRow;

  @override
  String get description => 'Group Rows ${startRow + 1}:${endRow + 1}';

  @override
  void execute() {
    worksheet.outline.groupRows(startRow, endRow);
  }

  @override
  void undo() {
    worksheet.outline.ungroupRows(startRow, endRow);
  }
}

/// Reversible command that ungroups a range of rows.
class UngroupRowsCommand extends Command {
  UngroupRowsCommand({
    required this.worksheet,
    required this.startRow,
    required this.endRow,
  });

  final Worksheet worksheet;
  final int startRow;
  final int endRow;

  @override
  String get description => 'Ungroup Rows ${startRow + 1}:${endRow + 1}';

  @override
  void execute() {
    worksheet.outline.ungroupRows(startRow, endRow);
  }

  @override
  void undo() {
    worksheet.outline.groupRows(startRow, endRow);
  }
}

/// Reversible command that groups a range of columns into an outline level.
class GroupColumnsCommand extends Command {
  GroupColumnsCommand({
    required this.worksheet,
    required this.startCol,
    required this.endCol,
  });

  final Worksheet worksheet;
  final int startCol;
  final int endCol;

  @override
  String get description => 'Group Columns ${startCol + 1}:${endCol + 1}';

  @override
  void execute() {
    worksheet.outline.groupCols(startCol, endCol);
  }

  @override
  void undo() {
    worksheet.outline.ungroupCols(startCol, endCol);
  }
}

/// Reversible command that ungroups a range of columns.
class UngroupColumnsCommand extends Command {
  UngroupColumnsCommand({
    required this.worksheet,
    required this.startCol,
    required this.endCol,
  });

  final Worksheet worksheet;
  final int startCol;
  final int endCol;

  @override
  String get description => 'Ungroup Columns ${startCol + 1}:${endCol + 1}';

  @override
  void execute() {
    worksheet.outline.ungroupCols(startCol, endCol);
  }

  @override
  void undo() {
    worksheet.outline.groupCols(startCol, endCol);
  }
}

/// Reversible command that toggles expansion of a row outline group.
class ToggleOutlineRowCommand extends Command {
  ToggleOutlineRowCommand({required this.worksheet, required this.groupIndex});

  final Worksheet worksheet;
  final int groupIndex;

  @override
  String get description => 'Toggle Row Outline';

  @override
  void execute() {
    worksheet.outline.toggleRowGroup(groupIndex);
  }

  @override
  void undo() {
    worksheet.outline.toggleRowGroup(groupIndex);
  }
}

/// Reversible command that applies automatic Subtotals to a range.
class ApplySubtotalsCommand extends Command {
  ApplySubtotalsCommand({required this.worksheet, required this.params});

  final Worksheet worksheet;
  final SubtotalParams params;

  SubtotalResult? _result;

  @override
  String get description => 'Apply Subtotals';

  @override
  void execute() {
    _result = SubtotalService.apply(worksheet, params);
  }

  @override
  void undo() {
    if (_result == null) return;

    // Restore outline
    worksheet.outline.clear();
    for (final g in _result!.previousOutline) {
      worksheet.outline.rowGroups.add(g);
    }

    // Remove inserted cells
    for (final cell in _result!.insertedCells) {
      worksheet.removeCell(cell.coordinate);
    }

    // Restore previous overwritten cells
    for (final entry in _result!.previousCells.entries) {
      if (entry.value != null) {
        worksheet.setCell(entry.value!);
      } else {
        worksheet.removeCell(entry.key);
      }
    }
  }
}
