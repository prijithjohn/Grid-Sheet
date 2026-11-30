import '../../../core/commands/command.dart';
import '../../../domain/domain.dart';

class SetCellInputsCommand extends Command {
  SetCellInputsCommand({
    required this.worksheet,
    required this.engine,
    required this.workbook,
    required this.inputs,
    required this.sourceStyles,
    required this.description,
    this.metadataRange,
    this.rowMapping,
  });

  final Worksheet worksheet;
  final FormulaEngine engine;
  final Workbook workbook;
  final Map<CellCoordinate, String> inputs;
  final Map<int, CellStyle> sourceStyles;
  final CellRange? metadataRange;
  final Map<int, int?>? rowMapping;
  @override
  final String description;
  final Map<CellCoordinate, Cell?> _before = {};
  final Map<CellCoordinate, CellNote> _notesBefore = {};
  final Map<CellCoordinate, CellComment> _commentsBefore = {};
  final Map<CellCoordinate, CellHyperlink> _hyperlinksBefore = {};
  bool _metadataSnapshotTaken = false;

  @override
  void execute() {
    if (_before.isEmpty) {
      for (final coordinate in inputs.keys) {
        _before[coordinate] = worksheet.getCell(coordinate);
      }
    }
    if (!_metadataSnapshotTaken && metadataRange != null) {
      for (final entry in worksheet.notes.entries) {
        if (metadataRange!.contains(entry.key)) {
          _notesBefore[entry.key] = entry.value;
        }
      }
      for (final entry in worksheet.hyperlinks.entries) {
        if (metadataRange!.contains(entry.key)) {
          _hyperlinksBefore[entry.key] = entry.value;
        }
      }
      for (final entry in worksheet.comments.entries) {
        if (metadataRange!.contains(entry.key)) {
          _commentsBefore[entry.key] = entry.value;
        }
      }
      _metadataSnapshotTaken = true;
    }
    for (final entry in inputs.entries) {
      final coordinate = entry.key;
      final input = entry.value;
      final existing = worksheet.getCell(coordinate);
      if (input.isEmpty) {
        worksheet.removeCell(coordinate);
        if (engine.dependencyGraph.hasFormula(coordinate)) {
          engine.dependencyGraph.removeFormula(coordinate);
        }
      } else {
        engine.setCellInput(worksheet, coordinate, input, workbook: workbook);
        final updated = worksheet.getCell(coordinate);
        if (updated != null) {
          worksheet.setCell(
            updated.copyWith(
              style: existing?.style ?? sourceStyles[coordinate.row],
            ),
          );
        }
      }
    }
    _remapMetadata();
    _reapplyFilter();
    engine.recalculateAll(worksheet, workbook: workbook);
  }

  @override
  void undo() {
    for (final coordinate in _before.keys) {
      worksheet.removeCell(coordinate);
      if (engine.dependencyGraph.hasFormula(coordinate)) {
        engine.dependencyGraph.removeFormula(coordinate);
      }
    }
    for (final entry in _before.entries) {
      final cell = entry.value;
      if (cell == null) continue;
      if (cell.isFormula) {
        engine.setCellInput(
          worksheet,
          entry.key,
          cell.rawInput,
          workbook: workbook,
        );
        final updated = worksheet.getCell(entry.key);
        if (updated != null) {
          worksheet.setCell(updated.copyWith(style: cell.style));
        }
      } else {
        worksheet.setCell(cell);
      }
    }
    if (metadataRange != null) {
      worksheet.clearNotes(metadataRange);
      worksheet.clearComments(metadataRange);
      worksheet.clearHyperlinks(metadataRange);
      for (final note in _notesBefore.values) {
        worksheet.setNote(note);
      }
      for (final hyperlink in _hyperlinksBefore.values) {
        worksheet.setHyperlink(hyperlink);
      }
      for (final comment in _commentsBefore.values) {
        worksheet.setComment(comment);
      }
    }
    _reapplyFilter();
    engine.recalculateAll(worksheet, workbook: workbook);
  }

  void _reapplyFilter() {
    final filter = worksheet.filter;
    if (filter is WorksheetFilter) filter.apply(worksheet);
  }

  void _remapMetadata() {
    final range = metadataRange;
    final mapping = rowMapping;
    if (range == null || mapping == null) return;

    worksheet.clearNotes(range);
    worksheet.clearComments(range);
    worksheet.clearHyperlinks(range);
    for (final note in _notesBefore.values) {
      final targetRow = mapping[note.coordinate.row];
      if (targetRow != null) {
        worksheet.setNote(
          note.copyWith(
            coordinate: CellCoordinate(targetRow, note.coordinate.col),
          ),
        );
      }
    }
    for (final hyperlink in _hyperlinksBefore.values) {
      final targetRow = mapping[hyperlink.coordinate.row];
      if (targetRow != null) {
        worksheet.setHyperlink(
          hyperlink.copyWith(
            coordinate: CellCoordinate(targetRow, hyperlink.coordinate.col),
          ),
        );
      }
    }
    for (final comment in _commentsBefore.values) {
      final targetRow = mapping[comment.coordinate.row];
      if (targetRow != null) {
        worksheet.setComment(
          comment.copyWith(
            coordinate: CellCoordinate(targetRow, comment.coordinate.col),
            sheetId: worksheet.id,
          ),
        );
      }
    }
  }
}
