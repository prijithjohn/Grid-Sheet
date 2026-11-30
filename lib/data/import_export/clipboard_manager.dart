import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../../app/state/workbook_state.dart';
import '../../core/commands/cell_commands.dart';
import '../../core/commands/paste_special_command.dart';
import '../../domain/domain.dart';
import 'csv_engine.dart';

/// In-memory payload for rich cell clipboard copy/paste within Grid Sheet.
class InternalClipboardPayload {
  final List<List<Cell?>> cells;
  final CellCoordinate origin;
  final CellRange range;
  final String text;
  final List<double>? columnWidths;

  const InternalClipboardPayload({
    required this.cells,
    required this.origin,
    required this.range,
    required this.text,
    this.columnWidths,
  });
}

/// Manages system clipboard interactions for spreadsheet copy/cut/paste in TSV format.
///
/// Uses tab-delimited text (`\t` column separator, `\n` row separator) which is
/// the standard interchange format understood by Excel, Google Sheets, etc.
class ClipboardManager {
  const ClipboardManager({CsvEngine? engine})
    : _engine = engine ?? const CsvEngine();

  final CsvEngine _engine;

  static InternalClipboardPayload? _internalPayload;

  // ---------------------------------------------------------------------------
  // Copy
  // ---------------------------------------------------------------------------

  /// Copies the active selection range from [state] to the system clipboard
  /// as tab-separated values.
  ///
  /// Returns the number of cells placed on the clipboard.
  Future<int> copySelection(WorkbookState state) async {
    final range = state.selection.activeRange;
    final sheet = state.activeWorksheet;

    final effectiveBottomRow = range.rowCount > 1000
        ? math.min(
            range.bottomRow,
            math.max(range.topRow, sheet.maxPopulatedRow),
          )
        : range.bottomRow;
    final effectiveRightCol = range.colCount > 500
        ? math.min(
            range.rightCol,
            math.max(range.leftCol, sheet.maxPopulatedCol),
          )
        : range.rightCol;

    final cells = <List<Cell?>>[];
    for (var r = range.topRow; r <= effectiveBottomRow; r++) {
      final row = <Cell?>[];
      for (var c = range.leftCol; c <= effectiveRightCol; c++) {
        row.add(sheet.getCell(CellCoordinate(r, c)));
      }
      cells.add(row);
    }

    final rows = _rangeToRows(sheet, range);
    final tsv = _engine.writeString(
      rows,
      delimiter: CsvDelimiter.tab,
      lineEnding: '\n',
    );

    final colWidths = <double>[];
    for (var c = range.leftCol; c <= effectiveRightCol; c++) {
      colWidths.add(sheet.getColumnWidth(c));
    }

    _internalPayload = InternalClipboardPayload(
      cells: cells,
      origin: CellCoordinate(range.topRow, range.leftCol),
      range: range,
      text: tsv,
      columnWidths: colWidths,
    );

    await Clipboard.setData(ClipboardData(text: tsv));
    return range.rowCount * range.colCount;
  }

  /// Cuts the active selection range: copies to clipboard and then clears the
  /// source cells. The clear is recorded as a separate undoable command so that
  /// the paste and the clear can be individually undone.
  Future<int> cutSelection(WorkbookState state) async {
    final count = await copySelection(state);
    state.clearSelection();
    return count;
  }

  // ---------------------------------------------------------------------------
  // Paste
  // ---------------------------------------------------------------------------

  /// Pastes the current system clipboard content into the active sheet starting
  /// at the active cell cursor.
  ///
  /// When pasting cells copied within Grid Sheet, the complete [Cell] objects,
  /// formatting, number format, and formulas with relative reference adjustment
  /// are preserved. When pasting external text, standard TSV format is parsed
  /// without splitting formula commas.
  ///
  /// Returns the number of cells written, or 0 if the clipboard is empty.
  Future<int> pasteAtCursor(WorkbookState state) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = (data?.text != null && data!.text!.isNotEmpty)
        ? data.text!
        : _internalPayload?.text;
    if (text == null || text.isEmpty) return 0;

    final origin = state.selection.primaryCell;

    // 1. Intra-app paste: preserve full styling, number formats, and adjusted formulas
    if (_internalPayload != null && _internalPayload!.text == text) {
      final cmd = PasteCellsCommand(
        worksheet: state.activeWorksheet,
        origin: origin,
        engine: state.formulaEngine,
        workbook: state.workbook,
        richCells: _internalPayload!.cells,
        sourceOrigin: _internalPayload!.origin,
      );
      state.executeCommand(cmd);
      final rCount = _internalPayload!.cells.length;
      final cCount = _internalPayload!.cells.isNotEmpty
          ? _internalPayload!.cells[0].length
          : 0;
      return rCount * cCount;
    }

    // 2. External paste:
    // Standard spreadsheet clipboard format ALWAYS uses tab as column delimiter.
    // Never fall back to comma when lines contain formulas or commas in text,
    // which would corrupt formulas like =IFERROR(1/0,0) or split 1,000 into two cells.
    final rows = _engine.parseString(text, delimiter: CsvDelimiter.tab);
    if (rows.isEmpty) return 0;

    if (!state.validateBatchImport(rows, origin)) return 0;

    final cmd = PasteCellsCommand(
      worksheet: state.activeWorksheet,
      origin: origin,
      engine: state.formulaEngine,
      workbook: state.workbook,
      textRows: rows,
    );
    state.executeCommand(cmd);

    final maxCols = rows.fold<int>(0, (m, r) => r.length > m ? r.length : m);
    return rows.length * maxCols;
  }

  /// Executes a Paste Special operation using the current clipboard content.
  ///
  /// Supports values-only, formulas-only, formats-only, column widths, transpose,
  /// skipping blanks, and arithmetic operations (Add, Subtract, Multiply, Divide).
  Future<int> pasteSpecialAtCursor(
    WorkbookState state,
    PasteSpecialOptions options,
  ) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = (data?.text != null && data!.text!.isNotEmpty)
        ? data.text!
        : _internalPayload?.text;
    if (text == null || text.isEmpty) return 0;

    final origin = state.selection.primaryCell;

    // 1. Column widths only mode: can run directly from internal payload
    if (options.type == PasteSpecialType.columnWidths) {
      if (_internalPayload?.columnWidths != null) {
        final cmd = PasteSpecialCommand(
          worksheet: state.activeWorksheet,
          origin: origin,
          engine: state.formulaEngine,
          workbook: state.workbook,
          sourceColumnWidths: _internalPayload!.columnWidths,
          options: options,
        );
        state.executeCommand(cmd);
        return _internalPayload!.columnWidths!.length;
      }
      return 0;
    }

    // 2. Intra-app paste special
    if (_internalPayload != null && _internalPayload!.text == text) {
      final cmd = PasteSpecialCommand(
        worksheet: state.activeWorksheet,
        origin: origin,
        engine: state.formulaEngine,
        workbook: state.workbook,
        richCells: _internalPayload!.cells,
        sourceOrigin: _internalPayload!.origin,
        sourceColumnWidths: _internalPayload!.columnWidths,
        options: options,
      );
      state.executeCommand(cmd);
      final rCount = _internalPayload!.cells.length;
      final cCount = _internalPayload!.cells.isNotEmpty
          ? _internalPayload!.cells[0].length
          : 0;
      return options.transpose ? (rCount * cCount) : (rCount * cCount);
    }

    // 3. External TSV paste special
    final rows = _engine.parseString(text, delimiter: CsvDelimiter.tab);
    if (rows.isEmpty) return 0;

    if (!state.validateBatchImport(rows, origin)) return 0;

    final cmd = PasteSpecialCommand(
      worksheet: state.activeWorksheet,
      origin: origin,
      engine: state.formulaEngine,
      workbook: state.workbook,
      textRows: rows,
      options: options,
    );
    state.executeCommand(cmd);

    final maxCols = rows.fold<int>(0, (m, r) => r.length > m ? r.length : m);
    return rows.length * maxCols;
  }

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------

  List<List<String>> _rangeToRows(Worksheet sheet, CellRange range) {
    final effectiveBottomRow = range.rowCount > 1000
        ? math.min(
            range.bottomRow,
            math.max(range.topRow, sheet.maxPopulatedRow),
          )
        : range.bottomRow;
    final effectiveRightCol = range.colCount > 500
        ? math.min(
            range.rightCol,
            math.max(range.leftCol, sheet.maxPopulatedCol),
          )
        : range.rightCol;

    final rows = <List<String>>[];
    for (var r = range.topRow; r <= effectiveBottomRow; r++) {
      final row = <String>[];
      for (var c = range.leftCol; c <= effectiveRightCol; c++) {
        final cell = sheet.getCell(CellCoordinate(r, c));
        if (cell == null || cell.isEmpty) {
          row.add('');
        } else if (cell.isFormula) {
          // Preserve formula with leading '=' for spreadsheet interoperability
          row.add(cell.rawInput);
        } else if (cell.style.numberFormat.type == NumberFormatType.general &&
            cell.rawInput.contains('.')) {
          // Preserve user-typed decimal precision (e.g. "8.00")
          row.add(cell.rawInput);
        } else {
          row.add(cell.formattedText);
        }
      }
      rows.add(row);
    }
    return rows;
  }
}
