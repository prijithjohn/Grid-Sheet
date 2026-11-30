import 'dart:math' as math;

import '../cell/cell_coordinate.dart';
import '../cell/cell_model.dart';
import '../cell/cell_range.dart';
import '../cell/cell_style.dart';
import '../chart/sheet_chart.dart';
import '../conditional_format/conditional_format_rule.dart';
import '../hyperlink/cell_hyperlink.dart';
import '../note/cell_comment.dart';
import '../note/cell_note.dart';
import '../outline/outline_model.dart';
import '../print/page_setup_model.dart';
import '../picture/sheet_picture.dart';
import '../shape/sheet_shape.dart';
import '../table/sheet_table.dart';
import '../validation/data_validation_rule.dart';

/// Pure Dart entity representing a spreadsheet worksheet.
///
/// Uses an ultra-lightweight sparse matrix data structure (`Map<int, Map<int, Cell>>`)
/// to guarantee near-zero memory footprint for unpopulated cells across 1,000,000 rows.
class Worksheet {
  /// Unique stable identifier for this worksheet.
  final String id;

  /// User-visible worksheet tab name (e.g. "Sheet1", "Expenses").
  String _name;

  /// Default column width in desktop logical pixels (matches Stitch design system).
  static const double defaultColumnWidth = 80.0;

  /// Default row height in desktop logical pixels (matches Stitch design system).
  static const double defaultRowHeight = 20.0;

  /// Minimum allowable column width in logical pixels.
  static const double minColumnWidth = 20.0;

  /// Minimum allowable row height in logical pixels.
  static const double minRowHeight = 16.0;

  /// Maximum character length for worksheet names (Excel standard compatibility).
  static const int maxNameLength = 31;

  /// Characters forbidden in worksheet names: `\ / ? * [ ] :`
  static final RegExp _invalidNameChars = RegExp(r'[\\/?*\[\]:]');

  /// Sparse 2D mapping: row index -> (column index -> Cell).
  final Map<int, Map<int, Cell>> _sparseMatrix = {};

  /// Custom column widths in logical pixels: col index -> width.
  final Map<int, double> _customColumnWidths = {};

  /// Custom row heights in logical pixels: row index -> height.
  final Map<int, double> _customRowHeights = {};

  /// Set of 0-indexed rows that the user manually resized by dragging or setting explicit height.
  final Set<int> _manuallyResizedRows = {};

  /// Set of 0-indexed columns that the user manually resized by dragging or setting explicit width.
  final Set<int> _manuallyResizedCols = {};

  /// List of conditional formatting rules attached to this worksheet.
  final List<ConditionalFormatRule> _conditionalRules = [];

  /// List of merged cell ranges in this worksheet.
  final List<CellRange> _mergedRanges = [];

  /// List of structured tables in this worksheet.
  final List<SheetTable> _tables = [];

  /// List of charts attached to this worksheet.
  final List<SheetChart> _charts = [];

  /// List of pictures attached to this worksheet.
  final List<SheetPicture> _pictures = [];

  /// List of shapes attached to this worksheet.
  final List<SheetShape> _shapes = [];

  /// Mapping of cell coordinates to attached hyperlinks.
  final Map<CellCoordinate, CellHyperlink> _hyperlinks = {};

  /// Mapping of cell coordinates to attached notes / comments.
  final Map<CellCoordinate, CellNote> _notes = {};
  final Map<CellCoordinate, CellComment> _comments = {};

  /// List of data validation rules configured on this worksheet.
  final List<DataValidationRule> _validationRules = [];

  /// Set of 0-indexed rows that are hidden (e.g. filtered or hidden by user).
  final Set<int> _hiddenRows = {};

  /// Row and column outline hierarchy (collapsible groups).
  final WorksheetOutline outline = WorksheetOutline();

  /// Number of frozen rows anchored at the top of the worksheet (0 = none).
  int frozenRows = 0;

  int _version = 0;

  /// Mutation generation counter incremented on every cell or dimension change.
  int get version => _version;

  /// Number of frozen columns anchored at the left of the worksheet (0 = none).
  int frozenCols = 0;

  /// Optional active tabular filter configuration for this worksheet.
  dynamic filter;

  /// Page layout and print settings persisted with this worksheet.
  late PageSetupModel pageSetup;

  /// Visibility of gridlines and row/column headings in the worksheet view.
  bool showGridlines;
  bool showHeadings;
  bool showFormulaBar;
  bool showFormulas;
  double _zoomFactor;

  Worksheet({
    required this.id,
    required String name,
    PageSetupModel? pageSetup,
    this.showGridlines = true,
    this.showHeadings = true,
    this.showFormulaBar = true,
    this.showFormulas = false,
    double zoomFactor = 1.0,
  }) : pageSetup = pageSetup ?? PageSetupModel(),
       _zoomFactor = _clampZoomFactor(zoomFactor),
       _name = validateName(name);

  static const double minZoomFactor = 0.25;
  static const double maxZoomFactor = 2.0;

  static double _clampZoomFactor(double value) {
    if (!value.isFinite) {
      throw ArgumentError.value(value, 'zoomFactor', 'Must be finite');
    }
    return value.clamp(minZoomFactor, maxZoomFactor);
  }

  /// Current sheet display scale, independent of stored row/column dimensions.
  double get zoomFactor => _zoomFactor;

  set zoomFactor(double value) {
    _zoomFactor = _clampZoomFactor(value);
  }

  /// Worksheet name.
  String get name => _name;

  /// Updates the worksheet name, validating against spreadsheet naming constraints.
  set name(String newName) {
    _name = validateName(newName);
  }

  /// Validates that [name] is non-empty, <= 31 chars, and contains no illegal characters.
  static String validateName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Worksheet name cannot be empty');
    }
    if (trimmed.length > maxNameLength) {
      throw ArgumentError(
        'Worksheet name cannot exceed $maxNameLength characters: "$name"',
      );
    }
    if (_invalidNameChars.hasMatch(trimmed)) {
      throw ArgumentError(
        'Worksheet name contains forbidden characters (\\ / ? * [ ] :): "$name"',
      );
    }
    return trimmed;
  }

  /// Retrieves a cell if it has been populated or styled, otherwise returns `null`.
  Cell? getCell(CellCoordinate coordinate) {
    return _sparseMatrix[coordinate.row]?[coordinate.col];
  }

  /// Retrieves the cell at [coordinate], or a new empty [Cell] if unpopulated.
  Cell getCellOrEmpty(CellCoordinate coordinate) {
    return getCell(coordinate) ?? Cell.empty(coordinate);
  }

  /// Stores or updates a [cell] in the sparse matrix.
  ///
  /// If the cell is empty and has default styling, removes it from storage
  /// to conserve sparse memory.
  void setCell(Cell cell) {
    final row = cell.coordinate.row;
    final col = cell.coordinate.col;

    if (cell.isEmpty && cell.style == CellStyle.defaultStyle) {
      removeCell(cell.coordinate);
      return;
    }

    final rowMap = _sparseMatrix.putIfAbsent(row, () => {});
    rowMap[col] = cell;
    _version++;
  }

  /// Removes a cell from the sparse matrix.
  void removeCell(CellCoordinate coordinate) {
    final rowMap = _sparseMatrix[coordinate.row];
    if (rowMap != null) {
      rowMap.remove(coordinate.col);
      if (rowMap.isEmpty) {
        _sparseMatrix.remove(coordinate.row);
      }
      _version++;
    }
  }

  /// Sets multiple cells in a single operation.
  void setCells(Iterable<Cell> cells) {
    for (final cell in cells) {
      setCell(cell);
    }
  }

  /// Clears all cells within the given [range] without iterating unpopulated rows.
  void clearRange(CellRange range) {
    final rowsToCheck = _sparseMatrix.keys
        .where((r) => r >= range.topRow && r <= range.bottomRow)
        .toList();
    for (final r in rowsToCheck) {
      final rowMap = _sparseMatrix[r];
      if (rowMap == null) continue;

      final colsToRemove = rowMap.keys
          .where((c) => c >= range.leftCol && c <= range.rightCol)
          .toList();
      for (final c in colsToRemove) {
        rowMap.remove(c);
      }

      if (rowMap.isEmpty) {
        _sparseMatrix.remove(r);
      }
    }
    _hyperlinks.removeWhere((coord, _) => range.contains(coord));
    _notes.removeWhere((coord, _) => range.contains(coord));
    _version++;
  }

  /// Clears all populated cells while preserving custom column widths and row heights.
  void clearCells() {
    _sparseMatrix.clear();
    _hyperlinks.clear();
    _notes.clear();
    _version++;
  }

  /// Returns an iterable over all populated cells within the specified [range].
  Iterable<Cell> getPopulatedCellsInRange(CellRange range) sync* {
    for (final entry in _sparseMatrix.entries) {
      final r = entry.key;
      if (r < range.topRow || r > range.bottomRow) continue;
      for (final cellEntry in entry.value.entries) {
        final c = cellEntry.key;
        if (c >= range.leftCol && c <= range.rightCol) {
          yield cellEntry.value;
        }
      }
    }
  }

  /// Clears all cells and custom dimensions in this worksheet.
  void clear() {
    _sparseMatrix.clear();
    _customColumnWidths.clear();
    _customRowHeights.clear();
    _hiddenRows.clear();
    _hyperlinks.clear();
    _notes.clear();
  }

  /// Returns an iterable over all populated cells.
  Iterable<Cell> get populatedCells sync* {
    for (final rowMap in _sparseMatrix.values) {
      yield* rowMap.values;
    }
  }

  /// Total count of populated cells in the sparse matrix.
  int get populatedCellCount {
    var count = 0;
    for (final rowMap in _sparseMatrix.values) {
      count += rowMap.length;
    }
    return count;
  }

  /// Maximum 0-indexed row currently populated with data, or -1 if empty.
  int get maxPopulatedRow {
    if (_sparseMatrix.isEmpty) return -1;
    return _sparseMatrix.keys.reduce(math.max);
  }

  /// Maximum 0-indexed column currently populated with data, or -1 if empty.
  int get maxPopulatedCol {
    if (_sparseMatrix.isEmpty) return -1;
    var maxCol = -1;
    for (final rowMap in _sparseMatrix.values) {
      for (final col in rowMap.keys) {
        if (col > maxCol) maxCol = col;
      }
    }
    return maxCol;
  }

  /// Retrieves the width of column [colIndex] in logical pixels.
  double getColumnWidth(int colIndex) {
    if (isColHidden(colIndex)) return 0.0;
    return _customColumnWidths[colIndex] ?? defaultColumnWidth;
  }

  /// Whether column [colIndex] is currently hidden (e.g. via outline group).
  bool isColHidden(int colIndex) => outline.isColHidden(colIndex);

  /// Sets the custom width of column [colIndex] in logical pixels.
  void setColumnWidth(int colIndex, double width) {
    if (width < minColumnWidth) {
      _customColumnWidths[colIndex] = minColumnWidth;
    } else {
      _customColumnWidths[colIndex] = width;
    }
  }

  /// Resets the width of column [colIndex] to the default width by removing any custom override.
  void resetColumnWidth(int colIndex) {
    _customColumnWidths.remove(colIndex);
  }

  /// Retrieves the height of row [rowIndex] in logical pixels.
  ///
  /// Returns 0.0 if the row is currently hidden or filtered out.
  double getRowHeight(int rowIndex) {
    if (isRowHidden(rowIndex)) return 0.0;
    return _customRowHeights[rowIndex] ?? defaultRowHeight;
  }

  /// Whether row [rowIndex] is currently hidden (e.g. filtered out).
  bool isRowHidden(int rowIndex) =>
      _hiddenRows.contains(rowIndex) || outline.isRowHidden(rowIndex);

  /// Sets whether row [rowIndex] is hidden.
  void setRowHidden(int rowIndex, bool hidden) {
    if (hidden) {
      _hiddenRows.add(rowIndex);
    } else {
      _hiddenRows.remove(rowIndex);
    }
  }

  /// Clears all hidden rows on this worksheet.
  void clearHiddenRows() {
    _hiddenRows.clear();
  }

  /// Set of all currently hidden 0-indexed row indices.
  Set<int> get hiddenRows => Set.unmodifiable(_hiddenRows);

  /// Sets the frozen row and column boundaries.
  void freezePanes({int rows = 0, int cols = 0}) {
    frozenRows = rows.clamp(0, 50);
    frozenCols = cols.clamp(0, 30);
  }

  /// Unfreezes all rows and columns.
  void unfreezePanes() {
    frozenRows = 0;
    frozenCols = 0;
  }

  /// Sets the custom height of row [rowIndex] in logical pixels.
  void setRowHeight(int rowIndex, double height) {
    if (height < minRowHeight) {
      _customRowHeights[rowIndex] = minRowHeight;
    } else {
      _customRowHeights[rowIndex] = height;
    }
  }

  /// Resets the height of row [rowIndex] to the default height by removing any custom override.
  void resetRowHeight(int rowIndex) {
    _customRowHeights.remove(rowIndex);
  }

  /// Map of all custom column widths.
  Map<int, double> get customColumnWidths =>
      Map.unmodifiable(_customColumnWidths);

  /// Map of all custom row heights.
  Map<int, double> get customRowHeights => Map.unmodifiable(_customRowHeights);

  /// Whether row [rowIndex] was explicitly resized by the user.
  bool isRowManuallyResized(int rowIndex) =>
      _manuallyResizedRows.contains(rowIndex);

  /// Sets whether row [rowIndex] is considered manually resized.
  void setRowManuallyResized(int rowIndex, bool manual) {
    if (manual) {
      _manuallyResizedRows.add(rowIndex);
    } else {
      _manuallyResizedRows.remove(rowIndex);
    }
  }

  /// Whether column [colIndex] was explicitly resized by the user.
  bool isColManuallyResized(int colIndex) =>
      _manuallyResizedCols.contains(colIndex);

  /// Sets whether column [colIndex] is considered manually resized.
  void setColManuallyResized(int colIndex, bool manual) {
    if (manual) {
      _manuallyResizedCols.add(colIndex);
    } else {
      _manuallyResizedCols.remove(colIndex);
    }
  }

  /// Returns unmodifiable map of populated cells in row [rowIndex].
  Map<int, Cell> getRowCells(int rowIndex) =>
      Map.unmodifiable(_sparseMatrix[rowIndex] ?? const {});

  /// Returns all populated cells across column [colIndex].
  List<Cell> getColumnCells(int colIndex) {
    final cells = <Cell>[];
    for (final rowMap in _sparseMatrix.values) {
      final cell = rowMap[colIndex];
      if (cell != null) cells.add(cell);
    }
    return cells;
  }

  /// Active conditional formatting rules on this worksheet.
  List<ConditionalFormatRule> get conditionalRules =>
      List.unmodifiable(_conditionalRules);

  /// Adds a conditional formatting rule to this worksheet.
  void addConditionalRule(ConditionalFormatRule rule) {
    _conditionalRules.add(rule);
    _version++;
  }

  /// Removes a conditional formatting rule by its ID.
  void removeConditionalRule(String id) {
    _conditionalRules.removeWhere((r) => r.id == id);
    _version++;
  }

  /// Clears conditional formatting rules intersecting [range], or all rules if [range] is null.
  void clearConditionalRules([CellRange? range]) {
    if (range == null) {
      _conditionalRules.clear();
    } else {
      _conditionalRules.removeWhere((r) => r.range.intersects(range));
    }
    _version++;
  }

  /// All structured tables defined on this worksheet.
  List<SheetTable> get tables => List.unmodifiable(_tables);

  /// Checks if [range] overlaps with any existing table on this worksheet.
  bool hasTableOverlap(CellRange range) {
    return _tables.any((t) => t.overlaps(range));
  }

  /// Retrieves the table containing [coord], or null if none.
  SheetTable? getTableAt(CellCoordinate coord) {
    for (final t in _tables) {
      if (t.containsCell(coord)) return t;
    }
    return null;
  }

  /// Retrieves a table by its name (case-insensitive).
  SheetTable? getTableByName(String name) {
    final lower = name.toLowerCase();
    for (final t in _tables) {
      if (t.name.toLowerCase() == lower) return t;
    }
    return null;
  }

  /// Adds a table to this worksheet, validating that it does not overlap with existing tables.
  void addTable(SheetTable table) {
    if (hasTableOverlap(table.range)) {
      throw StateError(
        'A table cannot overlap with another existing table: ${table.range.a1}',
      );
    }
    _tables.add(table);
    _version++;
  }

  /// Removes a table by its ID.
  void removeTable(String tableId) {
    _tables.removeWhere((t) => t.id == tableId);
    _version++;
  }

  /// All charts defined on this worksheet.
  List<SheetChart> get charts => List.unmodifiable(_charts);

  /// Adds a chart to this worksheet.
  void addChart(SheetChart chart) {
    _charts.add(chart);
    _version++;
  }

  /// Removes a chart by its ID.
  void removeChart(String chartId) {
    _charts.removeWhere((c) => c.id == chartId);
    _version++;
  }

  /// Updates an existing chart with [chart].
  void updateChart(SheetChart chart) {
    final idx = _charts.indexWhere((c) => c.id == chart.id);
    if (idx != -1) {
      _charts[idx] = chart;
      _version++;
    }
  }

  /// Retrieves a chart by its ID, or null if not found.
  SheetChart? getChart(String chartId) {
    for (final c in _charts) {
      if (c.id == chartId) return c;
    }
    return null;
  }

  /// All pictures defined on this worksheet.
  List<SheetPicture> get pictures => List.unmodifiable(_pictures);

  /// Adds a picture to this worksheet.
  void addPicture(SheetPicture picture) {
    _pictures.add(picture);
    _version++;
  }

  /// Removes a picture by its ID.
  void removePicture(String pictureId) {
    _pictures.removeWhere((p) => p.id == pictureId);
    _version++;
  }

  /// Updates an existing picture with [picture].
  void updatePicture(SheetPicture picture) {
    final idx = _pictures.indexWhere((p) => p.id == picture.id);
    if (idx != -1) {
      _pictures[idx] = picture;
      _version++;
    }
  }

  /// Retrieves a picture by its ID, or null if not found.
  SheetPicture? getPicture(String pictureId) {
    for (final p in _pictures) {
      if (p.id == pictureId) return p;
    }
    return null;
  }

  /// All shapes defined on this worksheet.
  List<SheetShape> get shapes => List.unmodifiable(_shapes);

  /// Adds a shape to this worksheet.
  void addShape(SheetShape shape) {
    _shapes.add(shape);
    _version++;
  }

  /// Removes a shape by its ID.
  void removeShape(String shapeId) {
    _shapes.removeWhere((s) => s.id == shapeId);
    _version++;
  }

  /// Updates an existing shape with [shape].
  void updateShape(SheetShape shape) {
    final idx = _shapes.indexWhere((s) => s.id == shape.id);
    if (idx != -1) {
      _shapes[idx] = shape;
      _version++;
    }
  }

  /// Retrieves a shape by its ID, or null if not found.
  SheetShape? getShape(String shapeId) {
    for (final s in _shapes) {
      if (s.id == shapeId) return s;
    }
    return null;
  }

  /// All hyperlinks defined on this worksheet mapped by cell coordinate.
  Map<CellCoordinate, CellHyperlink> get hyperlinks =>
      Map.unmodifiable(_hyperlinks);

  /// Retrieves the hyperlink attached to [coordinate], or null if none.
  CellHyperlink? getHyperlink(CellCoordinate coordinate) =>
      _hyperlinks[coordinate];

  /// Sets or replaces the hyperlink at [hyperlink.coordinate].
  void setHyperlink(CellHyperlink hyperlink) {
    _hyperlinks[hyperlink.coordinate] = hyperlink;
    _version++;
  }

  /// Removes the hyperlink at [coordinate] if present.
  void removeHyperlink(CellCoordinate coordinate) {
    if (_hyperlinks.remove(coordinate) != null) {
      _version++;
    }
  }

  /// Clears hyperlinks within [range], or all hyperlinks if [range] is null.
  void clearHyperlinks([CellRange? range]) {
    if (range == null) {
      if (_hyperlinks.isNotEmpty) {
        _hyperlinks.clear();
        _version++;
      }
    } else {
      final removed = _hyperlinks.keys.where((c) => range.contains(c)).toList();
      if (removed.isNotEmpty) {
        for (final c in removed) {
          _hyperlinks.remove(c);
        }
        _version++;
      }
    }
  }

  /// All notes defined on this worksheet mapped by cell coordinate.
  Map<CellCoordinate, CellNote> get notes => Map.unmodifiable(_notes);

  /// Retrieves the note attached to [coordinate], or null if none.
  CellNote? getNote(CellCoordinate coordinate) => _notes[coordinate];

  /// Sets or replaces the note at [note.coordinate].
  void setNote(CellNote note) {
    _notes[note.coordinate] = note;
    _version++;
  }

  /// Removes the note at [coordinate] if present.
  void removeNote(CellCoordinate coordinate) {
    if (_notes.remove(coordinate) != null) {
      _version++;
    }
  }

  /// Clears notes within [range], or all notes if [range] is null.
  void clearNotes([CellRange? range]) {
    if (range == null) {
      if (_notes.isNotEmpty) {
        _notes.clear();
        _version++;
      }
    } else {
      final removed = _notes.keys.where((c) => range.contains(c)).toList();
      if (removed.isNotEmpty) {
        for (final c in removed) {
          _notes.remove(c);
        }
        _version++;
      }
    }
  }

  /// All comments defined on this worksheet, keyed by cell coordinate.
  Map<CellCoordinate, CellComment> get comments => Map.unmodifiable(_comments);

  /// Retrieves the comment attached to [coordinate], or null if none.
  CellComment? getComment(CellCoordinate coordinate) => _comments[coordinate];

  /// Sets or replaces the comment at [comment.coordinate].
  void setComment(CellComment comment) {
    if (comment.sheetId != id) {
      throw ArgumentError('Comment sheet ID does not match this worksheet.');
    }
    _comments[comment.coordinate] = comment;
    _version++;
  }

  /// Removes the comment at [coordinate] if present.
  void removeComment(CellCoordinate coordinate) {
    if (_comments.remove(coordinate) != null) {
      _version++;
    }
  }

  /// Clears comments within [range], or all comments if [range] is null.
  void clearComments([CellRange? range]) {
    if (range == null) {
      if (_comments.isNotEmpty) {
        _comments.clear();
        _version++;
      }
      return;
    }

    final removed = _comments.keys.where(range.contains).toList();
    for (final coordinate in removed) {
      _comments.remove(coordinate);
    }
    if (removed.isNotEmpty) _version++;
  }

  /// All data validation rules defined on this worksheet.
  List<DataValidationRule> get validationRules =>
      List.unmodifiable(_validationRules);

  /// Retrieves the active data validation rule that covers [coordinate], or null.
  DataValidationRule? getValidationRuleForCell(CellCoordinate coordinate) {
    for (final rule in _validationRules.reversed) {
      if (rule.isEnabled && rule.range.contains(coordinate)) {
        return rule;
      }
    }
    return null;
  }

  /// Adds or replaces a data validation rule on this worksheet.
  void addValidationRule(DataValidationRule rule) {
    _validationRules.removeWhere((r) => r.id == rule.id);
    _validationRules.add(rule);
    _version++;
  }

  /// Removes a data validation rule by [ruleId].
  void removeValidationRule(String ruleId) {
    _validationRules.removeWhere((r) => r.id == ruleId);
    _version++;
  }

  /// Clears validation rules that intersect with [range], or all rules if [range] is null.
  void clearValidationRules([CellRange? range]) {
    if (range == null) {
      if (_validationRules.isNotEmpty) {
        _validationRules.clear();
        _version++;
      }
    } else {
      final initialCount = _validationRules.length;
      _validationRules.removeWhere((r) => r.range.intersects(range));
      if (_validationRules.length != initialCount) {
        _version++;
      }
    }
  }

  /// Computes the effective [CellStyle] for [coordinate], layering matching conditional
  /// formatting rules on top of the cell's underlying base style without mutating it.
  CellStyle getEffectiveStyle(CellCoordinate coordinate) {
    final cell = getCellOrEmpty(coordinate);
    var effective = cell.style;

    for (final rule in _conditionalRules) {
      if (rule.evaluate(cell, this)) {
        effective = effective.copyWith(
          fillColor: rule.style.fillColor ?? effective.fillColor,
          textColor: rule.style.textColor ?? effective.textColor,
          isBold: (rule.style.isBold ?? false) ? true : effective.isBold,
          isItalic: (rule.style.isItalic ?? false) ? true : effective.isItalic,
        );
        break;
      }
    }
    return effective;
  }

  /// Returns the vertical logical pixel offset for the top of row [rowIndex].
  double getRowOffset(int rowIndex) {
    if (rowIndex <= 0) return 0.0;
    if (_customRowHeights.isEmpty && _hiddenRows.isEmpty) {
      return rowIndex * defaultRowHeight;
    }
    double offset = rowIndex * defaultRowHeight;
    for (final hidden in _hiddenRows) {
      if (hidden < rowIndex) {
        offset -= (_customRowHeights[hidden] ?? defaultRowHeight);
      }
    }
    for (final entry in _customRowHeights.entries) {
      if (entry.key < rowIndex && !_hiddenRows.contains(entry.key)) {
        offset += (entry.value - defaultRowHeight);
      }
    }
    return offset;
  }

  /// Returns the horizontal logical pixel offset for the left of column [colIndex].
  double getColumnOffset(int colIndex) {
    if (colIndex <= 0) return 0.0;
    if (_customColumnWidths.isEmpty) {
      return colIndex * defaultColumnWidth;
    }
    double offset = colIndex * defaultColumnWidth;
    for (final entry in _customColumnWidths.entries) {
      if (entry.key < colIndex) {
        offset += (entry.value - defaultColumnWidth);
      }
    }
    return offset;
  }

  /// Returns the 0-indexed row at vertical offset [offsetY], skipping hidden rows.
  int getRowAtOffset(double offsetY) {
    if (offsetY <= 0) return 0;
    if (_customRowHeights.isEmpty && _hiddenRows.isEmpty) {
      return (offsetY / defaultRowHeight).floor().clamp(
        0,
        CellCoordinate.maxRows - 1,
      );
    }
    int row = (offsetY / defaultRowHeight).floor().clamp(
      0,
      CellCoordinate.maxRows - 1,
    );
    double currentY = getRowOffset(row);
    if (currentY > offsetY) {
      while (row > 0 && currentY > offsetY) {
        row--;
        currentY = getRowOffset(row);
      }
    } else {
      while (row < CellCoordinate.maxRows - 1) {
        final h = getRowHeight(row);
        if (currentY + h > offsetY) break;
        currentY += h;
        row++;
      }
    }
    return row.clamp(0, CellCoordinate.maxRows - 1);
  }

  /// Returns the 0-indexed column at horizontal offset [offsetX].
  int getColumnAtOffset(double offsetX) {
    if (offsetX <= 0) return 0;
    if (_customColumnWidths.isEmpty) {
      return (offsetX / defaultColumnWidth).floor().clamp(
        0,
        CellCoordinate.maxCols - 1,
      );
    }
    int col = (offsetX / defaultColumnWidth).floor().clamp(
      0,
      CellCoordinate.maxCols - 1,
    );
    double currentX = getColumnOffset(col);
    if (currentX > offsetX) {
      while (col > 0 && currentX > offsetX) {
        col--;
        currentX = getColumnOffset(col);
      }
    } else {
      while (col < CellCoordinate.maxCols - 1) {
        final w = getColumnWidth(col);
        if (currentX + w > offsetX) break;
        currentX += w;
        col++;
      }
    }
    return col.clamp(0, CellCoordinate.maxCols - 1);
  }

  // ---------------------------------------------------------------------------
  // Merged Cells Management
  // ---------------------------------------------------------------------------

  /// Unmodifiable view of all merged ranges on this worksheet.
  List<CellRange> get mergedRanges => List.unmodifiable(_mergedRanges);

  /// Registers a rectangular [range] as merged.
  /// Automatically unmerges any overlapping ranges first.
  void addMergedRange(CellRange range) {
    if (range.isSingleCell) return;
    unmergeIntersections(range);
    _mergedRanges.add(range);
    _version++;
  }

  /// Removes [range] from the merged ranges list.
  void removeMergedRange(CellRange range) {
    _mergedRanges.remove(range);
    _version++;
  }

  /// Unmerges all merged ranges that intersect with [range].
  /// Returns the list of unmerged ranges (useful for undo history).
  List<CellRange> unmergeIntersections(CellRange range) {
    final removed = <CellRange>[];
    _mergedRanges.removeWhere((existing) {
      if (existing.intersects(range)) {
        removed.add(existing);
        return true;
      }
      return false;
    });
    if (removed.isNotEmpty) {
      _version++;
    }
    return removed;
  }

  /// Retrieves the merged range containing [coord], or null if [coord] is not merged.
  CellRange? getMergedRange(CellCoordinate coord) {
    for (final range in _mergedRanges) {
      if (range.contains(coord)) return range;
    }
    return null;
  }

  /// Whether [coord] is the top-left anchor of a merged range.
  bool isMergedAnchor(CellCoordinate coord) {
    final range = getMergedRange(coord);
    if (range == null) return false;
    return coord.row == range.topRow && coord.col == range.leftCol;
  }

  /// Whether [coord] is inside a merged range and is NOT the anchor.
  bool isMergedNonAnchor(CellCoordinate coord) {
    final range = getMergedRange(coord);
    if (range == null) return false;
    return !(coord.row == range.topRow && coord.col == range.leftCol);
  }

  /// Resolves [coord] to its merged anchor cell if merged, otherwise returns [coord].
  CellCoordinate resolveAnchor(CellCoordinate coord) {
    final range = getMergedRange(coord);
    if (range != null) {
      return CellCoordinate(range.topRow, range.leftCol);
    }
    return coord;
  }

  @override
  String toString() =>
      'Worksheet(id: "$id", name: "$name", populatedCells: $populatedCellCount)';
}
