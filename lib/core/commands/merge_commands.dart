import '../../domain/domain.dart';
import 'command.dart';

/// Reversible command to merge a rectangular cell range into a single unified cell.
///
/// Features:
/// - Preserves the top-left anchor cell's value and formatting.
/// - Sets horizontal alignment to center when [centerHorizontal] is true.
/// - Safely stores all non-anchor cell data in undo history so no data is permanently lost.
/// - Restores any previous overlapping merged ranges and cell contents upon undo.
class MergeCellsCommand extends Command {
  MergeCellsCommand({
    required this.worksheet,
    required this.range,
    this.centerHorizontal = true,
    required this.engine,
    this.workbook,
  });

  final Worksheet worksheet;
  final CellRange range;
  final bool centerHorizontal;
  final FormulaEngine engine;
  final Workbook? workbook;

  final Map<CellCoordinate, Cell?> _previousCells = {};
  CellStyle? _previousAnchorStyle;
  List<CellRange> _previousMergedRanges = [];
  bool _initialized = false;

  @override
  String get description => 'Merge & Center ${range.a1}';

  @override
  void execute() {
    if (range.isSingleCell) return;

    final anchor = CellCoordinate(range.topRow, range.leftCol);

    if (!_initialized) {
      // 1. Record anchor original style
      final anchorCell = worksheet.getCell(anchor);
      _previousAnchorStyle = anchorCell?.style;

      // 2. Record non-anchor cells to preserve their data for undo
      for (int r = range.topRow; r <= range.bottomRow; r++) {
        for (int c = range.leftCol; c <= range.rightCol; c++) {
          final coord = CellCoordinate(r, c);
          if (coord != anchor) {
            _previousCells[coord] = worksheet.getCell(coord);
          }
        }
      }

      // 3. Unmerge and record any previously overlapping merged ranges
      _previousMergedRanges = worksheet.unmergeIntersections(range);
      _initialized = true;
    } else {
      worksheet.unmergeIntersections(range);
    }

    // Apply center alignment to anchor if requested
    if (centerHorizontal) {
      final anchorCell = worksheet.getCellOrEmpty(anchor);
      final updatedStyle = anchorCell.style.copyWith(
        horizontalAlignment: CellHorizontalAlignment.center,
      );
      worksheet.setCell(anchorCell.copyWith(style: updatedStyle));
    }

    // Clear non-anchor cells from the sheet model
    for (final coord in _previousCells.keys) {
      worksheet.removeCell(coord);
      if (engine.dependencyGraph.hasFormula(coord)) {
        engine.dependencyGraph.removeFormula(coord);
      }
    }

    // Add the merged range to the worksheet
    worksheet.addMergedRange(range);

    engine.recalculateAll(worksheet, workbook: workbook);
  }

  @override
  void undo() {
    // 1. Remove the merged range
    worksheet.removeMergedRange(range);

    // 2. Restore previous overlapping merged ranges
    for (final prevRange in _previousMergedRanges) {
      worksheet.addMergedRange(prevRange);
    }

    // 3. Restore non-anchor cells exactly as they were
    for (final entry in _previousCells.entries) {
      final coord = entry.key;
      final cell = entry.value;
      if (cell != null) {
        worksheet.setCell(cell);
        if (cell.isFormula) {
          engine.setCellInput(
            worksheet,
            coord,
            cell.rawInput,
            workbook: workbook,
          );
        }
      } else {
        worksheet.removeCell(coord);
      }
    }

    // 4. Restore anchor style
    if (_previousAnchorStyle != null) {
      final anchor = CellCoordinate(range.topRow, range.leftCol);
      final anchorCell = worksheet.getCell(anchor);
      if (anchorCell != null) {
        worksheet.setCell(anchorCell.copyWith(style: _previousAnchorStyle));
      }
    }

    engine.recalculateAll(worksheet, workbook: workbook);
  }
}

/// Reversible command to unmerge any merged ranges intersecting [range].
class UnmergeCellsCommand extends Command {
  UnmergeCellsCommand({
    required this.worksheet,
    required this.range,
    required this.engine,
    this.workbook,
  });

  final Worksheet worksheet;
  final CellRange range;
  final FormulaEngine engine;
  final Workbook? workbook;

  List<CellRange> _unmergedRanges = [];

  @override
  String get description => 'Unmerge Cells ${range.a1}';

  @override
  void execute() {
    _unmergedRanges = worksheet.unmergeIntersections(range);
    engine.recalculateAll(worksheet, workbook: workbook);
  }

  @override
  void undo() {
    for (final m in _unmergedRanges) {
      worksheet.addMergedRange(m);
    }
    engine.recalculateAll(worksheet, workbook: workbook);
  }
}

/// Reversible command to merge each row of a rectangular range horizontally.
class MergeAcrossCommand extends Command {
  MergeAcrossCommand({
    required this.worksheet,
    required this.range,
    required this.engine,
    this.workbook,
  });

  final Worksheet worksheet;
  final CellRange range;
  final FormulaEngine engine;
  final Workbook? workbook;

  final List<MergeCellsCommand> _commands = [];

  @override
  String get description => 'Merge Across ${range.a1}';

  @override
  void execute() {
    if (_commands.isEmpty) {
      for (int r = range.topRow; r <= range.bottomRow; r++) {
        final rowRange = CellRange.fromBounds(
          topRow: r,
          bottomRow: r,
          leftCol: range.leftCol,
          rightCol: range.rightCol,
        );
        _commands.add(
          MergeCellsCommand(
            worksheet: worksheet,
            range: rowRange,
            centerHorizontal: false,
            engine: engine,
            workbook: workbook,
          ),
        );
      }
    }
    for (final cmd in _commands) {
      cmd.execute();
    }
  }

  @override
  void undo() {
    for (final cmd in _commands.reversed) {
      cmd.undo();
    }
  }
}
