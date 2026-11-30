import 'dart:math' as math;

import '../../../core/commands/command.dart';
import '../../../domain/domain.dart';
import '../models/sort_options.dart';
import '../services/sort_engine.dart';

/// Reversible command that sorts rows within a bounding range as a single atomic operation.
class SortRangeCommand extends Command {
  SortRangeCommand({
    required this.worksheet,
    required this.options,
    required this.engine,
    this.workbook,
  });

  final Worksheet worksheet;
  final SortOptions options;
  final FormulaEngine engine;
  final Workbook? workbook;

  final Map<CellCoordinate, Cell?> _snapshotBefore = {};
  final Map<CellCoordinate, CellNote> _notesBefore = {};
  final Map<CellCoordinate, CellComment> _commentsBefore = {};
  final Map<int, int> _rowMapping = {};
  bool _executedOnce = false;

  @override
  String get description =>
      'Sort Range ${options.range.a1} (${options.ascending ? "Ascending" : "Descending"})';

  @override
  void execute() {
    final range = options.range;
    final effectiveBottomRow = math.min(
      range.bottomRow,
      math.max(range.topRow, worksheet.maxPopulatedRow),
    );
    final effectiveRightCol = math.min(
      range.rightCol,
      math.max(range.leftCol, worksheet.maxPopulatedCol),
    );

    if (!_executedOnce) {
      for (var r = range.topRow; r <= effectiveBottomRow; r++) {
        for (var c = range.leftCol; c <= effectiveRightCol; c++) {
          final coord = CellCoordinate(r, c);
          _snapshotBefore[coord] = worksheet.getCell(coord);
        }
      }
      for (final entry in worksheet.notes.entries) {
        if (range.contains(entry.key)) _notesBefore[entry.key] = entry.value;
      }
      for (final entry in worksheet.comments.entries) {
        if (range.contains(entry.key)) {
          _commentsBefore[entry.key] = entry.value;
        }
      }
      final startRow = options.hasHeader ? range.topRow + 1 : range.topRow;
      if (options.hasHeader) _rowMapping[range.topRow] = range.topRow;
      final sourceRows = const SortEngine().sortedSourceRows(
        worksheet,
        options,
      );
      for (var offset = 0; offset < sourceRows.length; offset++) {
        _rowMapping[sourceRows[offset]] = startRow + offset;
      }
      _executedOnce = true;
    }

    // Compute sorted layout
    final sortedCells = const SortEngine().sortRange(worksheet, options);
    if (sortedCells.isEmpty) return;

    // Apply sorted cells to worksheet
    for (final entry in sortedCells.entries) {
      final coord = entry.key;
      final cell = entry.value;

      if (cell == null) {
        worksheet.removeCell(coord);
        if (engine.dependencyGraph.hasFormula(coord)) {
          engine.dependencyGraph.removeFormula(coord);
        }
      } else {
        if (cell.isFormula) {
          engine.setCellInput(
            worksheet,
            coord,
            cell.rawInput,
            workbook: workbook,
          );
          // Preserve styling
          final updated = worksheet.getCell(coord);
          if (updated != null) {
            worksheet.setCell(updated.copyWith(style: cell.style));
          }
        } else {
          if (engine.dependencyGraph.hasFormula(coord)) {
            engine.dependencyGraph.removeFormula(coord);
          }
          worksheet.setCell(cell);
        }
      }
    }
    _remapAnnotations();

    engine.recalculateAll(worksheet, workbook: workbook);
  }

  @override
  void undo() {
    final range = options.range;

    // Clear previously affected cells
    for (final coord in _snapshotBefore.keys) {
      worksheet.removeCell(coord);
      if (engine.dependencyGraph.hasFormula(coord)) {
        engine.dependencyGraph.removeFormula(coord);
      }
    }

    // Restore from snapshot
    for (final entry in _snapshotBefore.entries) {
      final coord = entry.key;
      final cell = entry.value;
      if (cell != null) {
        if (cell.isFormula) {
          engine.setCellInput(
            worksheet,
            coord,
            cell.rawInput,
            workbook: workbook,
          );
          final updated = worksheet.getCell(coord);
          if (updated != null) {
            worksheet.setCell(updated.copyWith(style: cell.style));
          }
        } else {
          worksheet.setCell(cell);
        }
      }
    }
    worksheet.clearNotes(range);
    worksheet.clearComments(range);
    for (final note in _notesBefore.values) {
      worksheet.setNote(note);
    }
    for (final comment in _commentsBefore.values) {
      worksheet.setComment(comment);
    }

    engine.recalculateAll(worksheet, workbook: workbook);
  }

  void _remapAnnotations() {
    final range = options.range;
    worksheet.clearNotes(range);
    worksheet.clearComments(range);
    for (final note in _notesBefore.values) {
      final row = _rowMapping[note.coordinate.row];
      if (row != null) {
        worksheet.setNote(
          note.copyWith(coordinate: CellCoordinate(row, note.coordinate.col)),
        );
      }
    }
    for (final comment in _commentsBefore.values) {
      final row = _rowMapping[comment.coordinate.row];
      if (row != null) {
        worksheet.setComment(
          comment.copyWith(
            coordinate: CellCoordinate(row, comment.coordinate.col),
            sheetId: worksheet.id,
          ),
        );
      }
    }
  }
}
