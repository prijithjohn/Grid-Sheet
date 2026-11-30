import '../../domain/domain.dart';
import 'command.dart';

/// Reversible command that edits the raw text and calculated value of a single cell.
class SetCellTextCommand extends Command {
  /// Creates a [SetCellTextCommand] targeting [coordinate] on [worksheet].
  SetCellTextCommand({
    required this.worksheet,
    required this.coordinate,
    required this.newText,
  });

  /// The worksheet containing the target cell.
  final Worksheet worksheet;

  /// The coordinate of the cell to update.
  final CellCoordinate coordinate;

  /// The new raw text string to assign.
  final String newText;

  CellModel? _oldCell;
  bool _executedOnce = false;

  @override
  String get description => 'Edit Cell ${coordinate.a1}';

  @override
  void execute() {
    if (!_executedOnce) {
      _oldCell = worksheet.getCell(coordinate);
      _executedOnce = true;
    }

    if (newText.trim().isEmpty) {
      worksheet.removeCell(coordinate);
    } else {
      final style = _oldCell?.style ?? CellStyle.defaultStyle;
      final newCell = CellModel.fromInput(coordinate, newText, style: style);
      worksheet.setCell(newCell);
    }
  }

  @override
  void undo() {
    if (_oldCell == null) {
      worksheet.removeCell(coordinate);
    } else {
      worksheet.setCell(_oldCell!);
    }
  }
}

/// Reversible command that clears all cells within a bounding [CellRange].
class ClearRangeCommand extends Command {
  /// Creates a [ClearRangeCommand] targeting [range] on [worksheet].
  ClearRangeCommand({required this.worksheet, required this.range});

  /// The worksheet containing the range.
  final Worksheet worksheet;

  /// The bounding rectangular range to clear.
  final CellRange range;

  final Map<CellCoordinate, CellModel> _previousCells = {};
  bool _executedOnce = false;

  @override
  String get description => 'Clear Range ${range.a1}';

  @override
  void execute() {
    if (!_executedOnce) {
      if (range.cellCount <= 1000) {
        for (final coord in range.coordinates) {
          final cell = worksheet.getCell(coord);
          if (cell != null) {
            _previousCells[coord] = cell;
          }
        }
      } else {
        for (final cell in worksheet.populatedCells) {
          if (range.contains(cell.coordinate)) {
            _previousCells[cell.coordinate] = cell;
          }
        }
      }
      _executedOnce = true;
    }

    worksheet.clearRange(range);
  }

  @override
  void undo() {
    for (final entry in _previousCells.entries) {
      worksheet.setCell(entry.value);
    }
  }
}

/// Reversible command that applies formatting updates across a [CellRange].
class FormatRangeCommand extends Command {
  /// Creates a [FormatRangeCommand] updating styles in [range] using [styleUpdater].
  FormatRangeCommand({
    required this.worksheet,
    required this.range,
    required this.styleUpdater,
    this.customDescription,
  });

  /// The worksheet containing the range.
  final Worksheet worksheet;

  /// The bounding rectangular range to format.
  final CellRange range;

  /// Function that transforms an existing [CellStyle] into a new [CellStyle].
  final CellStyle Function(CellStyle current) styleUpdater;

  /// Optional specific description (e.g. "Bold Range A1:B5", "Align Center").
  final String? customDescription;

  final Map<CellCoordinate, CellModel?> _previousCells = {};
  bool _executedOnce = false;

  @override
  String get description => customDescription ?? 'Format Range ${range.a1}';

  Iterable<CellCoordinate> _targetCoordinates() {
    if (range.cellCount <= 10000) {
      return range.coordinates;
    }
    final coords = <CellCoordinate>{};
    for (final cell in worksheet.populatedCells) {
      if (range.contains(cell.coordinate)) {
        coords.add(cell.coordinate);
      }
    }
    coords.add(CellCoordinate(range.topRow, range.leftCol));
    return coords;
  }

  @override
  void execute() {
    final coords = _targetCoordinates();
    if (!_executedOnce) {
      for (final coord in coords) {
        _previousCells[coord] = worksheet.getCell(coord);
      }
      _executedOnce = true;
    }

    for (final coord in coords) {
      final existing = worksheet.getCell(coord);
      final currentStyle = existing?.style ?? CellStyle.defaultStyle;
      final newStyle = styleUpdater(currentStyle);

      if (existing != null) {
        worksheet.setCell(existing.copyWith(style: newStyle));
      } else {
        worksheet.setCell(CellModel.empty(coord, style: newStyle));
      }
    }
  }

  @override
  void undo() {
    for (final entry in _previousCells.entries) {
      final coord = entry.key;
      final prev = entry.value;
      if (prev == null) {
        worksheet.removeCell(coord);
      } else {
        worksheet.setCell(prev);
      }
    }
  }
}

/// Reversible command that pastes a 2D block of cells (either rich Cell objects or string rows)
/// starting at [origin], adjusting relative formula references and preserving cell styling.
class PasteCellsCommand extends Command {
  PasteCellsCommand({
    required this.worksheet,
    required this.origin,
    required this.engine,
    this.workbook,
    this.richCells,
    this.textRows,
    this.sourceOrigin,
  });

  final Worksheet worksheet;
  final CellCoordinate origin;
  final FormulaEngine engine;
  final Workbook? workbook;
  final List<List<Cell?>>? richCells;
  final List<List<String>>? textRows;
  final CellCoordinate? sourceOrigin;

  final Map<CellCoordinate, Cell?> _previousCells = {};
  bool _executedOnce = false;

  @override
  String get description => 'Paste Cells at ${origin.a1}';

  @override
  void execute() {
    final rowCount = richCells?.length ?? textRows?.length ?? 0;
    if (rowCount == 0) return;

    if (!_executedOnce) {
      for (var r = 0; r < rowCount; r++) {
        final colCount = richCells?[r].length ?? textRows?[r].length ?? 0;
        for (var c = 0; c < colCount; c++) {
          final targetCoord = CellCoordinate(
            (origin.row + r).clamp(0, CellCoordinate.maxRows - 1),
            (origin.col + c).clamp(0, CellCoordinate.maxCols - 1),
          );
          _previousCells[targetCoord] = worksheet.getCell(targetCoord);
        }
      }
      _executedOnce = true;
    }

    final deltaRows = sourceOrigin != null ? origin.row - sourceOrigin!.row : 0;
    final deltaCols = sourceOrigin != null ? origin.col - sourceOrigin!.col : 0;

    for (var r = 0; r < rowCount; r++) {
      final colCount = richCells?[r].length ?? textRows?[r].length ?? 0;
      for (var c = 0; c < colCount; c++) {
        final targetCoord = CellCoordinate(
          (origin.row + r).clamp(0, CellCoordinate.maxRows - 1),
          (origin.col + c).clamp(0, CellCoordinate.maxCols - 1),
        );

        if (richCells != null) {
          final sourceCell = richCells![r][c];
          if (sourceCell == null || sourceCell.isEmpty) {
            final destStyle = worksheet.getCell(targetCoord)?.style;
            if (destStyle != null && destStyle != CellStyle.defaultStyle) {
              worksheet.setCell(Cell.empty(targetCoord, style: destStyle));
            } else {
              worksheet.removeCell(targetCoord);
            }
            if (engine.dependencyGraph.hasFormula(targetCoord)) {
              engine.dependencyGraph.removeFormula(targetCoord);
            }
          } else if (sourceCell.isFormula) {
            final adjusted = FormulaReferenceAdjuster.adjustReferences(
              sourceCell.rawInput,
              deltaRows: deltaRows,
              deltaCols: deltaCols,
            );
            engine.setCellInput(
              worksheet,
              targetCoord,
              adjusted,
              workbook: workbook,
            );
            final updated = worksheet.getCell(targetCoord);
            if (updated != null) {
              worksheet.setCell(updated.copyWith(style: sourceCell.style));
            }
          } else {
            if (engine.dependencyGraph.hasFormula(targetCoord)) {
              engine.dependencyGraph.removeFormula(targetCoord);
            }
            final newCell = Cell.fromInput(
              targetCoord,
              sourceCell.rawInput,
              style: sourceCell.style,
            );
            worksheet.setCell(newCell);
          }
        } else if (textRows != null) {
          final text = textRows![r][c];
          final prev = _previousCells[targetCoord];
          final destStyle = prev?.style ?? CellStyle.defaultStyle;

          if (text.isEmpty) {
            if (destStyle != CellStyle.defaultStyle) {
              worksheet.setCell(Cell.empty(targetCoord, style: destStyle));
            } else {
              worksheet.removeCell(targetCoord);
            }
            if (engine.dependencyGraph.hasFormula(targetCoord)) {
              engine.dependencyGraph.removeFormula(targetCoord);
            }
          } else if (text.startsWith('=')) {
            engine.setCellInput(
              worksheet,
              targetCoord,
              text,
              workbook: workbook,
            );
            final updated = worksheet.getCell(targetCoord);
            if (updated != null && destStyle != CellStyle.defaultStyle) {
              worksheet.setCell(updated.copyWith(style: destStyle));
            }
          } else {
            if (engine.dependencyGraph.hasFormula(targetCoord)) {
              engine.dependencyGraph.removeFormula(targetCoord);
            }
            final newCell = Cell.fromInput(targetCoord, text, style: destStyle);
            worksheet.setCell(newCell);
          }
        }
      }
    }

    engine.recalculateAll(worksheet, workbook: workbook);
  }

  @override
  void undo() {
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

/// Reversible command that applies border styling (color, thickness, placement)
/// across a bounding [range] with perimeter and individual side options.
class FormatRangeBordersCommand extends Command {
  FormatRangeBordersCommand({
    required this.worksheet,
    required this.range,
    this.top,
    this.bottom,
    this.left,
    this.right,
    this.isOutsideOnly = false,
    this.clearExisting = false,
    this.description = 'Format Borders',
  });

  final Worksheet worksheet;
  final CellRange range;
  final CellBorderSide? top;
  final CellBorderSide? bottom;
  final CellBorderSide? left;
  final CellBorderSide? right;
  final bool isOutsideOnly;
  final bool clearExisting;

  @override
  final String description;

  final Map<CellCoordinate, CellModel?> _previousCells = {};
  bool _executedOnce = false;

  Iterable<CellCoordinate> _targetCoordinates() {
    if (range.cellCount <= 10000) {
      return range.coordinates;
    }
    final coords = <CellCoordinate>{};
    for (final cell in worksheet.populatedCells) {
      if (range.contains(cell.coordinate)) {
        coords.add(cell.coordinate);
      }
    }
    coords.add(CellCoordinate(range.topRow, range.leftCol));
    return coords;
  }

  @override
  void execute() {
    final coords = _targetCoordinates();
    if (!_executedOnce) {
      for (final coord in coords) {
        _previousCells[coord] = worksheet.getCell(coord);
      }
      _executedOnce = true;
    }

    for (final coord in coords) {
      final existing = worksheet.getCell(coord);
      final currentStyle = existing?.style ?? CellStyle.defaultStyle;
      final currentBorders = clearExisting
          ? CellBorders.none
          : currentStyle.borders;

      CellBorderSide newTop = currentBorders.top;
      CellBorderSide newBottom = currentBorders.bottom;
      CellBorderSide newLeft = currentBorders.left;
      CellBorderSide newRight = currentBorders.right;

      if (isOutsideOnly) {
        if (coord.row == range.topRow && top != null) newTop = top!;
        if (coord.row == range.bottomRow && bottom != null) newBottom = bottom!;
        if (coord.col == range.leftCol && left != null) newLeft = left!;
        if (coord.col == range.rightCol && right != null) newRight = right!;
      } else {
        if (top != null) newTop = top!;
        if (bottom != null) newBottom = bottom!;
        if (left != null) newLeft = left!;
        if (right != null) newRight = right!;
      }

      final newBorders = CellBorders(
        top: newTop,
        bottom: newBottom,
        left: newLeft,
        right: newRight,
      );

      final newStyle = currentStyle.copyWith(borders: newBorders);
      if (existing != null) {
        worksheet.setCell(existing.copyWith(style: newStyle));
      } else {
        worksheet.setCell(CellModel.empty(coord, style: newStyle));
      }
    }
  }

  @override
  void undo() {
    for (final entry in _previousCells.entries) {
      final coord = entry.key;
      final prev = entry.value;
      if (prev == null) {
        worksheet.removeCell(coord);
      } else {
        worksheet.setCell(prev);
      }
    }
  }
}
