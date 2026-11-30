import '../../domain/domain.dart';
import 'commands.dart';

/// Available modes for selective clipboard pasting.
enum PasteSpecialType { all, valuesOnly, formulas, formats, columnWidths }

/// Available mathematical operations for combining clipboard data with existing cells.
enum PasteOperation { none, add, subtract, multiply, divide }

/// Configuration options for a Paste Special operation.
class PasteSpecialOptions {
  const PasteSpecialOptions({
    this.type = PasteSpecialType.all,
    this.operation = PasteOperation.none,
    this.skipBlanks = false,
    this.transpose = false,
  });

  final PasteSpecialType type;
  final PasteOperation operation;
  final bool skipBlanks;
  final bool transpose;

  PasteSpecialOptions copyWith({
    PasteSpecialType? type,
    PasteOperation? operation,
    bool? skipBlanks,
    bool? transpose,
  }) {
    return PasteSpecialOptions(
      type: type ?? this.type,
      operation: operation ?? this.operation,
      skipBlanks: skipBlanks ?? this.skipBlanks,
      transpose: transpose ?? this.transpose,
    );
  }
}

/// Reversible command that executes a selective Paste Special operation on a target worksheet.
class PasteSpecialCommand extends Command {
  PasteSpecialCommand({
    required this.worksheet,
    required this.origin,
    required this.engine,
    this.workbook,
    this.richCells,
    this.textRows,
    this.sourceOrigin,
    this.sourceColumnWidths,
    this.options = const PasteSpecialOptions(),
  });

  final Worksheet worksheet;
  final CellCoordinate origin;
  final FormulaEngine engine;
  final Workbook? workbook;
  final List<List<Cell?>>? richCells;
  final List<List<String>>? textRows;
  final CellCoordinate? sourceOrigin;
  final List<double>? sourceColumnWidths;
  final PasteSpecialOptions options;

  final Map<CellCoordinate, Cell?> _previousCells = {};
  final Map<int, double> _previousColumnWidths = {};
  bool _executedOnce = false;

  int get srcRows => richCells?.length ?? textRows?.length ?? 1;
  int get srcCols =>
      richCells?.fold<int>(0, (m, r) => r.length > m ? r.length : m) ??
      textRows?.fold<int>(0, (m, r) => r.length > m ? r.length : m) ??
      1;

  @override
  String get description =>
      'Paste Special (${options.type.name}) at ${origin.a1}';

  @override
  void execute() {
    final srcRows = richCells?.length ?? textRows?.length ?? 0;
    if (srcRows == 0 &&
        (sourceColumnWidths == null || sourceColumnWidths!.isEmpty)) {
      return;
    }

    // 1. Column Widths Only Mode
    if (options.type == PasteSpecialType.columnWidths) {
      if (sourceColumnWidths != null) {
        if (!_executedOnce) {
          for (var i = 0; i < sourceColumnWidths!.length; i++) {
            final col = origin.col + i;
            if (col < CellCoordinate.maxCols) {
              _previousColumnWidths[col] = worksheet.getColumnWidth(col);
            }
          }
          _executedOnce = true;
        }
        for (var i = 0; i < sourceColumnWidths!.length; i++) {
          final col = origin.col + i;
          if (col < CellCoordinate.maxCols) {
            worksheet.setColumnWidth(col, sourceColumnWidths![i]);
          }
        }
      }
      return;
    }

    // 2. Cell Data Pasting
    final rowCount = srcRows;

    // Snapshot target cells before initial mutation for undo
    if (!_executedOnce) {
      for (var r = 0; r < rowCount; r++) {
        final colsInRow = richCells?[r].length ?? textRows?[r].length ?? 0;
        for (var c = 0; c < colsInRow; c++) {
          final targetR = options.transpose ? origin.row + c : origin.row + r;
          final targetC = options.transpose ? origin.col + r : origin.col + c;

          if (targetR < CellCoordinate.maxRows &&
              targetC < CellCoordinate.maxCols) {
            final targetCoord = CellCoordinate(targetR, targetC);
            _previousCells[targetCoord] = worksheet.getCell(targetCoord);
          }
        }
      }
      _executedOnce = true;
    }

    final deltaRows = sourceOrigin != null ? origin.row - sourceOrigin!.row : 0;
    final deltaCols = sourceOrigin != null ? origin.col - sourceOrigin!.col : 0;

    for (var r = 0; r < rowCount; r++) {
      final colsInRow = richCells?[r].length ?? textRows?[r].length ?? 0;
      for (var c = 0; c < colsInRow; c++) {
        final targetR = options.transpose ? origin.row + c : origin.row + r;
        final targetC = options.transpose ? origin.col + r : origin.col + c;

        if (targetR >= CellCoordinate.maxRows ||
            targetC >= CellCoordinate.maxCols) {
          continue;
        }

        final targetCoord = CellCoordinate(targetR, targetC);
        final existingTarget = worksheet.getCell(targetCoord);
        final destStyle = existingTarget?.style ?? CellStyle.defaultStyle;

        // Process rich source cell or raw text row
        if (richCells != null) {
          final sourceCell = richCells![r][c];

          // Check Skip Blanks
          if (options.skipBlanks &&
              (sourceCell == null || sourceCell.isEmpty)) {
            continue;
          }

          _applyCell(
            targetCoord: targetCoord,
            existingTarget: existingTarget,
            destStyle: destStyle,
            sourceCell: sourceCell,
            rawText: sourceCell?.rawInput ?? '',
            deltaR: options.transpose
                ? (targetR - (sourceOrigin?.row ?? targetR))
                : deltaRows,
            deltaC: options.transpose
                ? (targetC - (sourceOrigin?.col ?? targetC))
                : deltaCols,
          );
        } else if (textRows != null) {
          final text = textRows![r][c];

          // Check Skip Blanks
          if (options.skipBlanks && text.trim().isEmpty) {
            continue;
          }

          _applyCell(
            targetCoord: targetCoord,
            existingTarget: existingTarget,
            destStyle: destStyle,
            sourceCell: null,
            rawText: text,
            deltaR: options.transpose ? (targetR - origin.row) : deltaRows,
            deltaC: options.transpose ? (targetC - origin.col) : deltaCols,
          );
        }
      }
    }

    engine.recalculateAll(worksheet, workbook: workbook);
  }

  void _applyCell({
    required CellCoordinate targetCoord,
    required Cell? existingTarget,
    required CellStyle destStyle,
    required Cell? sourceCell,
    required String rawText,
    required int deltaR,
    required int deltaC,
  }) {
    // 1. FORMATS ONLY
    if (options.type == PasteSpecialType.formats) {
      final srcStyle = sourceCell?.style;
      if (srcStyle != null) {
        if (existingTarget != null) {
          worksheet.setCell(existingTarget.copyWith(style: srcStyle));
        } else {
          worksheet.setCell(Cell.empty(targetCoord, style: srcStyle));
        }
      }
      return;
    }

    // Determine value to paste
    String valueToSet = rawText;
    final bool isSourceFormula = sourceCell != null
        ? sourceCell.isFormula
        : rawText.startsWith('=');

    // 2. VALUES ONLY
    if (options.type == PasteSpecialType.valuesOnly) {
      if (sourceCell != null) {
        final val = sourceCell.computedValue;
        if (val is NumberCellValue) {
          valueToSet = val.value.toString();
        } else if (val is TextCellValue) {
          valueToSet = val.text;
        } else if (val is BooleanCellValue) {
          valueToSet = val.value ? 'TRUE' : 'FALSE';
        } else {
          valueToSet = sourceCell.displayValue;
        }
      } else {
        // External text: already a literal string
        valueToSet = rawText.startsWith('=') ? rawText.substring(1) : rawText;
      }
    } else if (options.type == PasteSpecialType.formulas ||
        options.type == PasteSpecialType.all) {
      if (isSourceFormula) {
        valueToSet = FormulaReferenceAdjuster.adjustReferences(
          rawText,
          deltaRows: deltaR,
          deltaCols: deltaC,
        );
      }
    }

    // 3. MATHEMATICAL OPERATIONS (Add, Subtract, Multiply, Divide)
    if (options.operation != PasteOperation.none) {
      final targetNum = _extractNumeric(existingTarget);
      final sourceNum = num.tryParse(valueToSet) ?? _extractNumeric(sourceCell);

      if (targetNum != null && sourceNum != null) {
        num res = 0;
        switch (options.operation) {
          case PasteOperation.add:
            res = targetNum + sourceNum;
            break;
          case PasteOperation.subtract:
            res = targetNum - sourceNum;
            break;
          case PasteOperation.multiply:
            res = targetNum * sourceNum;
            break;
          case PasteOperation.divide:
            if (sourceNum == 0) {
              valueToSet = '#DIV/0!';
              res = double.nan;
            } else {
              res = targetNum / sourceNum;
            }
            break;
          case PasteOperation.none:
            break;
        }
        if (!res.isNaN) {
          // Format integer cleanly if whole number
          valueToSet = (res == res.toInt() && !res.isInfinite)
              ? res.toInt().toString()
              : res.toString();
        }
      }
    }

    // Target styling decision
    final finalStyle = options.type == PasteSpecialType.all
        ? (sourceCell?.style ?? destStyle)
        : destStyle;

    // Remove old formula registration if overwritten
    if (engine.dependencyGraph.hasFormula(targetCoord)) {
      engine.dependencyGraph.removeFormula(targetCoord);
    }

    // Apply mutation
    if (valueToSet.isEmpty) {
      if (finalStyle != CellStyle.defaultStyle) {
        worksheet.setCell(Cell.empty(targetCoord, style: finalStyle));
      } else {
        worksheet.removeCell(targetCoord);
      }
    } else if (valueToSet.startsWith('=')) {
      engine.setCellInput(
        worksheet,
        targetCoord,
        valueToSet,
        workbook: workbook,
      );
      final updated = worksheet.getCell(targetCoord);
      if (updated != null && finalStyle != CellStyle.defaultStyle) {
        worksheet.setCell(updated.copyWith(style: finalStyle));
      }
    } else {
      final newCell = Cell.fromInput(
        targetCoord,
        valueToSet,
        style: finalStyle,
      );
      worksheet.setCell(newCell);
    }
  }

  num? _extractNumeric(Cell? cell) {
    if (cell == null || cell.isEmpty) return null;
    final val = cell.computedValue;
    if (val is NumberCellValue) return val.value;
    return num.tryParse(cell.rawInput.trim().replaceAll(',', ''));
  }

  @override
  void undo() {
    // Revert column widths if modified
    for (final entry in _previousColumnWidths.entries) {
      worksheet.setColumnWidth(entry.key, entry.value);
    }

    // Revert cells
    for (final entry in _previousCells.entries) {
      final coord = entry.key;
      final prev = entry.value;
      if (prev == null) {
        worksheet.removeCell(coord);
        if (engine.dependencyGraph.hasFormula(coord)) {
          engine.dependencyGraph.removeFormula(coord);
        }
      } else {
        if (prev.isFormula) {
          engine.setCellInput(
            worksheet,
            coord,
            prev.rawInput,
            workbook: workbook,
          );
        } else {
          if (engine.dependencyGraph.hasFormula(coord)) {
            engine.dependencyGraph.removeFormula(coord);
          }
          worksheet.setCell(prev);
        }
      }
    }

    engine.recalculateAll(worksheet, workbook: workbook);
  }
}
