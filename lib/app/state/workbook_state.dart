import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/commands/commands.dart';
import '../../data/import_export/csv_service.dart' show BatchImportCommand;
import '../../domain/domain.dart';
import '../../features/review/services/autocorrect_service.dart';
import '../../features/sorting/commands/sort_range_command.dart';
import '../../core/sizing/worksheet_auto_sizer.dart';
import '../../features/formula/autocomplete/formula_autocomplete.dart';
import 'selection_state.dart';

class WatchedCell {
  const WatchedCell({required this.sheetId, required this.coordinate});

  final String sheetId;
  final CellCoordinate coordinate;

  @override
  bool operator ==(Object other) =>
      other is WatchedCell &&
      other.sheetId == sheetId &&
      other.coordinate == coordinate;

  @override
  int get hashCode => Object.hash(sheetId, coordinate);
}

/// Central reactive state controller managing the active [Workbook], active [Worksheet],
/// current [SelectionState], and the reversible [CommandStack].
///
/// Dispatches changes to UI listeners via [ChangeNotifier].
class WorkbookState extends ChangeNotifier {
  /// Creates a [WorkbookState] managing an optional [initialWorkbook].
  WorkbookState({
    Workbook? initialWorkbook,
    CommandStack? commandStack,
    SelectionState? initialSelection,
    String? filePath,
    FormulaEngine? formulaEngine,
  }) : _workbook = initialWorkbook ?? Workbook.createDefault(),
       _commandStack = commandStack ?? CommandStack(),
       _selection = initialSelection ?? SelectionState.initial,
       _engine = formulaEngine ?? FormulaEngine() {
    _filePath = filePath;
    _engine.automaticCalculation =
        _workbook.calculationMode == CalculationMode.automatic;
  }

  void setShowFormulas(bool show) {
    if (activeWorksheet.showFormulas == show) return;
    activeWorksheet.showFormulas = show;
    _isDirty = true;
    notifyListeners();
  }

  bool findNextFormulaError() {
    final formulaErrors =
        activeWorksheet.populatedCells
            .where(
              (cell) => cell.isFormula && cell.computedValue is ErrorCellValue,
            )
            .map((cell) => cell.coordinate)
            .toList()
          ..sort((left, right) {
            final row = left.row.compareTo(right.row);
            return row == 0 ? left.col.compareTo(right.col) : row;
          });
    if (formulaErrors.isEmpty) return false;
    final currentIndex = formulaErrors.indexOf(_selection.primaryCell);
    final next = formulaErrors[(currentIndex + 1) % formulaErrors.length];
    selectCell(next);
    return true;
  }

  CellValue evaluateActiveFormula() {
    final cell = activeWorksheet.getCell(_selection.primaryCell);
    if (cell == null || !cell.isFormula) {
      throw StateError('The selected cell does not contain a formula.');
    }
    return _engine.evaluateFormula(
      cell.rawInput,
      WorksheetEvaluationContext(
        activeWorksheet: activeWorksheet,
        workbook: _workbook,
      ),
    );
  }

  void tracePrecedents() {
    _engine.rebuildDependencyGraph(_workbook);
    _formulaTraceOrigin = _selection.primaryCell;
    _traceTowardsSelection = true;
    _formulaTraceCoordinates = _engine.dependencyGraph
        .getPrecedents(_selection.primaryCell)
        .take(32)
        .toList(growable: false);
    notifyListeners();
  }

  void traceDependents() {
    _engine.rebuildDependencyGraph(_workbook);
    _formulaTraceOrigin = _selection.primaryCell;
    _traceTowardsSelection = false;
    _formulaTraceCoordinates = _engine.dependencyGraph
        .getDependents(_selection.primaryCell)
        .take(32)
        .toList(growable: false);
    notifyListeners();
  }

  void clearFormulaTraces() {
    if (_formulaTraceOrigin == null) return;
    _formulaTraceCoordinates = const [];
    _formulaTraceOrigin = null;
    notifyListeners();
  }

  void addActiveCellToWatch() {
    final watchedCell = WatchedCell(
      sheetId: activeWorksheet.id,
      coordinate: _selection.primaryCell,
    );
    if (_watchedCells.contains(watchedCell)) return;
    _watchedCells.add(watchedCell);
    notifyListeners();
  }

  void removeWatchedCell(WatchedCell watchedCell) {
    if (!_watchedCells.remove(watchedCell)) return;
    notifyListeners();
  }

  Workbook _workbook;
  final CommandStack _commandStack;
  final FormulaEngine _engine;
  SelectionState _selection;
  String? _filePath;
  bool _isDirty = false;
  double _gridViewportWidth = 0;
  double _gridViewportHeight = 0;
  final Set<String> _shownCommentKeys = {};
  final Set<String> _hiddenCommentKeys = {};
  final Set<String> _hiddenNoteKeys = {};
  bool _showAllComments = false;
  String? _selectedChartId;
  String? _selectedPictureId;
  String? _selectedShapeId;
  ShapeType? _drawingShapeType;
  final Set<String> _protectedSheets = {};
  final Map<String, String?> _sheetProtectionPasswords = {};
  final Map<String, SheetProtectionOptions> _sheetProtectionOptions = {};
  String? _workbookProtectionPassword;
  final AutoCorrectService autoCorrectService = AutoCorrectService();
  String? _protectionAlert;

  /// Active user-facing protection notification if an edit was prevented by sheet or workbook lock.
  String? get protectionAlert => _protectionAlert;

  /// Clears the active protection alert.
  void clearProtectionAlert() {
    _protectionAlert = null;
    notifyListeners();
  }

  /// Returns the parsed cell and range references for highlighting while actively editing a formula.
  List<FormulaReferenceHighlight> get activeFormulaReferences {
    if (!_isEditing || !_editingText.startsWith('=')) return const [];
    return FormulaReferenceExtractor.extract(_editingText);
  }

  bool _isWorkbookProtected = false;
  List<CellCoordinate> _findMatches = [];
  int _currentFindMatchIndex = -1;

  /// The active workbook aggregate.
  Workbook get workbook => _workbook;

  /// The active workbook title.
  String get title => _workbook.title;

  /// The currently active worksheet tab.
  Worksheet get activeWorksheet => _workbook.activeSheet;

  /// 0-indexed integer of the active worksheet tab.
  int get activeSheetIndex => _workbook.activeSheetIndex;

  /// Total count of worksheets in the workbook.
  int get sheetCount => _workbook.sheetCount;

  /// Ordered list of all worksheet tabs.
  List<Worksheet> get sheets => _workbook.sheets;

  /// The active selection state.
  SelectionState get selection => _selection;

  /// The command history manager.
  CommandStack get commandStack => _commandStack;

  /// Whether an undo operation can be performed.
  bool get canUndo => _commandStack.canUndo;

  /// Whether a redo operation can be performed.
  bool get canRedo => _commandStack.canRedo;

  /// The ID of the currently selected chart, or null if no chart is selected.
  String? get selectedChartId => _selectedChartId;

  /// The currently selected chart object, or null if none.
  SheetChart? get selectedChart => _selectedChartId != null
      ? activeWorksheet.getChart(_selectedChartId!)
      : null;

  /// The ID of the currently selected picture, or null if no picture is selected.
  String? get selectedPictureId => _selectedPictureId;

  /// The currently selected picture object, or null if none.
  SheetPicture? get selectedPicture => _selectedPictureId != null
      ? activeWorksheet.getPicture(_selectedPictureId!)
      : null;

  /// The ID of the currently selected shape, or null if no shape is selected.
  String? get selectedShapeId => _selectedShapeId;

  /// The currently selected shape object, or null if none.
  SheetShape? get selectedShape => _selectedShapeId != null
      ? activeWorksheet.getShape(_selectedShapeId!)
      : null;

  /// The currently active shape type to be drawn on canvas, or null if not in drawing mode.
  ShapeType? get drawingShapeType => _drawingShapeType;

  /// Whether there are unsaved modifications since creation or last save.
  bool get isDirty => _isDirty;

  /// File path of the currently opened file, or `null` if untitled.
  String? get filePath => _filePath;

  /// The cell at the primary selection coordinate, or `null` if unpopulated.
  CellModel? get activeCell => activeWorksheet.getCell(_selection.primaryCell);

  /// The raw input string of the active cell, or empty string if empty.
  String get activeCellInput => activeCell?.rawInput ?? '';

  /// The formula engine managing formula evaluation and dependencies.
  FormulaEngine get formulaEngine => _engine;

  CalculationMode get calculationMode => _workbook.calculationMode;

  /// Formatted A1 address string of the active cell cursor (e.g. "B2").
  String get activeCellAddress => _selection.primaryCell.a1;

  /// Recalculates formula cells across the workbook, even in manual mode.
  void recalculate() {
    _engine.recalculateWorkbook(_workbook, force: true);
    notifyListeners();
  }

  /// Recalculates formula cells on the active worksheet, even in manual mode.
  void recalculateSheet() {
    _engine.recalculateAll(activeWorksheet, workbook: _workbook, force: true);
    notifyListeners();
  }

  /// Whether the worksheet with [sheetId] is protected against unauthorized edits.
  bool isSheetProtected(String sheetId) => _protectedSheets.contains(sheetId);

  /// Whether the current active worksheet is protected.
  bool get isCurrentSheetProtected => isSheetProtected(activeWorksheet.id);

  /// Whether the workbook structure (adding, renaming, deleting sheets) is protected.
  bool get isWorkbookProtected => _isWorkbookProtected;

  /// Retrieves the active protection permissions for [sheetId] (or active sheet).
  SheetProtectionOptions getSheetProtectionOptions([String? sheetId]) {
    final id = sheetId ?? activeWorksheet.id;
    return _sheetProtectionOptions[id] ?? const SheetProtectionOptions();
  }

  /// Whether cell editing at [coord] is blocked by worksheet protection and cell locking.
  bool isCellLocked(CellCoordinate coord, {Worksheet? sheet}) {
    final targetSheet = sheet ?? activeWorksheet;
    if (!isSheetProtected(targetSheet.id)) return false;
    final cell = targetSheet.getCell(coord);
    return cell == null ? true : cell.style.isLocked;
  }

  /// Verifies whether all cells in [coordinates] can be modified under current protection rules.
  /// Sets [protectionAlert] and returns false if any cell is locked on a protected sheet.
  bool canModifyCells(
    Iterable<CellCoordinate> coordinates, {
    Worksheet? sheet,
  }) {
    final targetSheet = sheet ?? activeWorksheet;
    if (!isSheetProtected(targetSheet.id)) return true;
    for (final coord in coordinates) {
      if (isCellLocked(coord, sheet: targetSheet)) {
        _protectionAlert = 'The cell you are trying to change is on a protected sheet. To make a change, unprotect the sheet.';
        notifyListeners();
        return false;
      }
    }
    return true;
  }

  /// Verifies whether all cells in [range] can be modified under current protection rules.
  bool canModifyRange(CellRange range, {Worksheet? sheet}) {
    return canModifyCells(range.coordinates, sheet: sheet);
  }

  /// Locks or unlocks all cells in the current active selection.
  void setSelectionLocked(bool isLocked) {
    final range = _selection.activeRange;
    final cmd = FormatRangeCommand(
      worksheet: activeWorksheet,
      range: range,
      styleUpdater: (s) => s.copyWith(isLocked: isLocked),
      customDescription: isLocked ? 'Lock Cells' : 'Unlock Cells',
    );
    _executeCommand(cmd);
  }

  /// Protects the worksheet with [sheetId] (or active sheet).
  void protectSheet({
    String? sheetId,
    String? password,
    SheetProtectionOptions? options,
  }) {
    final id = sheetId ?? activeWorksheet.id;
    _protectedSheets.add(id);
    _sheetProtectionPasswords[id] = password != null && password.isNotEmpty
        ? password
        : null;
    _sheetProtectionOptions[id] = options ?? const SheetProtectionOptions();
    _isDirty = true;
    notifyListeners();
  }

  /// Unprotects the worksheet with [sheetId] (or active sheet).
  /// Returns `true` if unprotected, or `false` if password verification failed.
  bool unprotectSheet({String? sheetId, String? password}) {
    final id = sheetId ?? activeWorksheet.id;
    final expected = _sheetProtectionPasswords[id];
    if (expected != null && expected.isNotEmpty) {
      if (password != expected) {
        _protectionAlert = 'The password you supplied is not correct. Verify that the CAPS LOCK key is off and be sure to use the correct capitalization.';
        notifyListeners();
        return false;
      }
    }
    _protectedSheets.remove(id);
    _sheetProtectionPasswords.remove(id);
    _sheetProtectionOptions.remove(id);
    _isDirty = true;
    notifyListeners();
    return true;
  }

  /// Protects the workbook structure.
  void protectWorkbook({String? password}) {
    _isWorkbookProtected = true;
    _workbookProtectionPassword = password != null && password.isNotEmpty
        ? password
        : null;
    _isDirty = true;
    notifyListeners();
  }

  /// Unprotects the workbook structure.
  /// Returns `true` if unprotected, or `false` if password verification failed.
  bool unprotectWorkbook({String? password}) {
    if (_workbookProtectionPassword != null &&
        _workbookProtectionPassword!.isNotEmpty) {
      if (password != _workbookProtectionPassword) {
        _protectionAlert = 'The password you supplied is not correct. Verify that the CAPS LOCK key is off and be sure to use the correct capitalization.';
        notifyListeners();
        return false;
      }
    }
    _isWorkbookProtected = false;
    _workbookProtectionPassword = null;
    _isDirty = true;
    notifyListeners();
    return true;
  }

  /// List of matching cell coordinates from an active Find operation.
  List<CellCoordinate> get findMatches => _findMatches;

  /// Currently highlighted match coordinate from an active Find operation.
  CellCoordinate? get currentFindMatch =>
      (_currentFindMatchIndex >= 0 &&
          _currentFindMatchIndex < _findMatches.length)
      ? _findMatches[_currentFindMatchIndex]
      : null;

  /// Sets the active find matches and navigates to the first match.
  void setFindMatches(List<CellCoordinate> matches, {int currentIndex = 0}) {
    _findMatches = List.unmodifiable(matches);
    _currentFindMatchIndex = currentIndex;
    if (matches.isNotEmpty &&
        currentIndex >= 0 &&
        currentIndex < matches.length) {
      selectCell(matches[currentIndex]);
    } else {
      notifyListeners();
    }
  }

  /// Clears active find matches.
  void clearFindMatches() {
    if (_findMatches.isNotEmpty || _currentFindMatchIndex != -1) {
      _findMatches = [];
      _currentFindMatchIndex = -1;
      notifyListeners();
    }
  }

  /// Navigates to a specific match index in [findMatches].
  void selectFindMatchIndex(int index) {
    if (index >= 0 && index < _findMatches.length) {
      _currentFindMatchIndex = index;
      selectCell(_findMatches[index]);
      notifyListeners();
    }
  }

  void setCalculationMode(CalculationMode mode) {
    if (_workbook.calculationMode == mode) return;
    _workbook.calculationMode = mode;
    _engine.automaticCalculation = mode == CalculationMode.automatic;
    _isDirty = true;
    notifyListeners();
  }

  void defineName({
    required String name,
    required CellRange range,
    String? scopeSheetId,
    String? targetSheetId,
    String description = '',
    bool replaceExisting = false,
  }) {
    _workbook.setDefinedName(
      DefinedName(
        name: name,
        range: range,
        scopeSheetId: scopeSheetId,
        targetSheetId: targetSheetId ?? activeWorksheet.id,
        description: description,
      ),
      replaceExisting: replaceExisting,
    );
    _engine.recalculateWorkbook(_workbook);
    _isDirty = true;
    notifyListeners();
  }

  bool removeDefinedName(String name, {String? scopeSheetId}) {
    final removed = _workbook.removeDefinedName(
      name,
      scopeSheetId: scopeSheetId,
    );
    if (!removed) return false;
    _engine.recalculateWorkbook(_workbook);
    _isDirty = true;
    notifyListeners();
    return true;
  }

  List<String> createNamesFromSelection({
    bool fromTopRow = false,
    bool fromLeftColumn = false,
    bool fromBottomRow = false,
    bool fromRightColumn = false,
  }) {
    final selection = _selection.activeRange;
    final candidates = <DefinedName>[];

    void addCandidate(String? label, CellRange range) {
      if (label == null || label.trim().isEmpty) return;
      final normalized = label.trim().replaceAll(RegExp(r'[^A-Za-z0-9_]'), '_');
      final name = Workbook.validateDefinedName(
        RegExp(r'^[A-Za-z_]').hasMatch(normalized)
            ? normalized
            : '_$normalized',
      );
      candidates.add(
        DefinedName(
          name: name,
          range: range,
          targetSheetId: activeWorksheet.id,
        ),
      );
    }

    String? labelAt(int row, int col) => activeWorksheet
        .getCell(CellCoordinate(row, col))
        ?.computedValue
        .displayString;

    if (fromTopRow) {
      if (selection.rowCount < 2) {
        throw ArgumentError('The selection needs a data row below the labels.');
      }
      for (var col = selection.leftCol; col <= selection.rightCol; col++) {
        addCandidate(
          labelAt(selection.topRow, col),
          CellRange(
            CellCoordinate(selection.topRow + 1, col),
            CellCoordinate(selection.bottomRow, col),
          ),
        );
      }
    }
    if (fromBottomRow) {
      if (selection.rowCount < 2) {
        throw ArgumentError('The selection needs a data row above the labels.');
      }
      for (var col = selection.leftCol; col <= selection.rightCol; col++) {
        addCandidate(
          labelAt(selection.bottomRow, col),
          CellRange(
            CellCoordinate(selection.topRow, col),
            CellCoordinate(selection.bottomRow - 1, col),
          ),
        );
      }
    }
    if (fromLeftColumn) {
      if (selection.colCount < 2) {
        throw ArgumentError('The selection needs a data column after labels.');
      }
      for (var row = selection.topRow; row <= selection.bottomRow; row++) {
        addCandidate(
          labelAt(row, selection.leftCol),
          CellRange(
            CellCoordinate(row, selection.leftCol + 1),
            CellCoordinate(row, selection.rightCol),
          ),
        );
      }
    }
    if (fromRightColumn) {
      if (selection.colCount < 2) {
        throw ArgumentError('The selection needs a data column before labels.');
      }
      for (var row = selection.topRow; row <= selection.bottomRow; row++) {
        addCandidate(
          labelAt(row, selection.rightCol),
          CellRange(
            CellCoordinate(row, selection.leftCol),
            CellCoordinate(row, selection.rightCol - 1),
          ),
        );
      }
    }

    if (candidates.isEmpty) {
      throw ArgumentError(
        'No non-empty labels were found in the selected edge.',
      );
    }
    final candidateNames = <String>{};
    for (final candidate in candidates) {
      final key = candidate.name.toLowerCase();
      if (!candidateNames.add(key) ||
          _workbook.definedNames.any(
            (existing) => existing.name.toLowerCase() == key,
          )) {
        throw ArgumentError('The label "${candidate.name}" is already in use.');
      }
    }
    for (final candidate in candidates) {
      _workbook.setDefinedName(candidate);
    }
    _engine.recalculateWorkbook(_workbook);
    _isDirty = true;
    notifyListeners();
    return candidates.map((candidate) => candidate.name).toList();
  }

  void insertDefinedName(String name) {
    if (_workbook.getDefinedName(name, scopeSheetId: activeWorksheet.id) ==
        null) {
      throw ArgumentError.value(
        name,
        'name',
        'The defined name does not exist.',
      );
    }
    if (!_isEditing) {
      _isEditing = true;
      _editingText = '=$name';
      _cursorOffset = _editingText.length;
      notifyListeners();
      return;
    }
    var text = _editingText;
    var cursorOffset = _cursorOffset ?? text.length;
    if (text.isEmpty) {
      text = '=';
      cursorOffset = text.length;
    } else if (!text.trimLeft().startsWith('=')) {
      text = '=$text';
      cursorOffset++;
    }
    final offset = cursorOffset.clamp(0, text.length);
    _editingText = '${text.substring(0, offset)}$name${text.substring(offset)}';
    _cursorOffset = offset + name.length;
    notifyListeners();
  }

  /// Width in logical pixels of the column holding the primary active cell.
  double get activeColumnWidth =>
      activeWorksheet.getColumnWidth(_selection.primaryCell.col);

  /// Height in logical pixels of the row holding the primary active cell.
  double get activeRowHeight =>
      activeWorksheet.getRowHeight(_selection.primaryCell.row);

  bool _isEditing = false;
  String _editingText = '';
  int? _cursorOffset;
  final List<WatchedCell> _watchedCells = [];
  List<CellCoordinate> _formulaTraceCoordinates = const [];
  CellCoordinate? _formulaTraceOrigin;
  bool _traceTowardsSelection = false;

  List<WatchedCell> get watchedCells => List.unmodifiable(_watchedCells);
  List<CellCoordinate> get formulaTraceCoordinates => _formulaTraceCoordinates;
  CellCoordinate? get formulaTraceOrigin => _formulaTraceOrigin;
  bool get traceTowardsSelection => _traceTowardsSelection;

  /// The central Formula AutoComplete controller for interactive formula suggestions.
  final FormulaAutocompleteController autocompleteController =
      FormulaAutocompleteController();

  /// Whether the active cell is currently in interactive edit mode.
  bool get isEditing => _isEditing;

  /// The active uncommitted text buffer while editing.
  /// If not editing, returns [activeCellInput].
  String get editingText => _isEditing ? _editingText : activeCellInput;

  /// The active text selection / cursor offset within the editing buffer, if available.
  int? get cursorOffset => _cursorOffset;

  /// Updates the tracked cursor offset within the editing buffer.
  void updateCursorOffset(int? offset) {
    _cursorOffset = offset;
    if (_isEditing && offset != null) {
      autocompleteController.update(_editingText, offset);
    }
  }

  /// Starts editing the primary active cell.
  /// If [initialText] is provided, replaces buffer with it.
  /// Otherwise, retains existing cell [activeCellInput].
  void startEditing({String? initialText}) {
    if (isCurrentSheetProtected) {
      final cell = activeWorksheet.getCell(_selection.primaryCell);
      if (cell == null || cell.style.isLocked) {
        _protectionAlert = 'The cell you are trying to change is on a protected sheet. To make a change, unprotect the sheet.';
        notifyListeners();
        return;
      }
    }
    _isEditing = true;
    _editingText = initialText ?? activeCellInput;
    _cursorOffset = _editingText.length;
    autocompleteController.update(_editingText, _cursorOffset!);
    notifyListeners();
  }

  /// Inserts a registered function call into the active edit buffer.
  ///
  /// When the cell is not already being edited, the formula replaces its current
  /// input only when the user commits it through the normal edit workflow.
  void insertFormulaFunction(String functionName, {String arguments = ''}) {
    final normalizedName = functionName.toUpperCase();
    if (!FunctionRegistry.hasFunction(normalizedName)) {
      throw ArgumentError.value(
        functionName,
        'functionName',
        'No formula evaluator is registered for this function.',
      );
    }

    final call = '$normalizedName($arguments)';
    if (!_isEditing) {
      _isEditing = true;
      _editingText = '=$call';
      _cursorOffset = arguments.isEmpty
          ? _editingText.length - 1
          : _editingText.length;
      notifyListeners();
      return;
    }

    var text = _editingText;
    if (text.isEmpty) text = '=';
    if (!text.trimLeft().startsWith('=')) text = '=$text';

    final offset = (_cursorOffset ?? text.length).clamp(0, text.length);
    _editingText = '${text.substring(0, offset)}$call${text.substring(offset)}';
    _cursorOffset =
        offset + (arguments.isEmpty ? call.length - 1 : call.length);
    notifyListeners();
  }

  /// Updates the in-flight editing buffer in real-time.
  void updateEditingText(String text, [int? cursorOffset]) {
    if (!_isEditing) {
      _isEditing = true;
    }
    _editingText = text;
    _cursorOffset = cursorOffset ?? (_cursorOffset ?? text.length);
    autocompleteController.update(text, _cursorOffset!);
    notifyListeners();
  }

  /// Commits the active edit to the workbook via [SetFormulaCommand].
  void commitEdit({bool advanceDown = false, bool advanceRight = false}) {
    autocompleteController.close();
    if (!_isEditing) {
      if (advanceDown) {
        final curr = _selection.primaryCell;
        selectCell(
          curr.copyWith(
            row: (curr.row + 1).clamp(0, CellCoordinate.maxRows - 1),
          ),
        );
      } else if (advanceRight) {
        final curr = _selection.primaryCell;
        selectCell(
          curr.copyWith(
            col: (curr.col + 1).clamp(0, CellCoordinate.maxCols - 1),
          ),
        );
      }
      return;
    }

    final textToCommit = !_editingText.startsWith('=')
        ? autoCorrectService.apply(_editingText)
        : _editingText;
    final targetCoord = _selection.primaryCell;

    final success = editCellAt(targetCoord, textToCommit);
    if (!success) {
      // Input rejected by strict validation! Keep cell in edit mode so user can correct or cancel.
      return;
    }

    _isEditing = false;
    _editingText = '';
    _cursorOffset = null;

    if (advanceDown) {
      final curr = _selection.primaryCell;
      selectCell(
        curr.copyWith(row: (curr.row + 1).clamp(0, CellCoordinate.maxRows - 1)),
      );
    } else if (advanceRight) {
      final curr = _selection.primaryCell;
      selectCell(
        curr.copyWith(col: (curr.col + 1).clamp(0, CellCoordinate.maxCols - 1)),
      );
    } else {
      notifyListeners();
    }
  }

  /// Cancels the active edit without modifying the workbook model.
  void cancelEdit() {
    autocompleteController.close();
    if (!_isEditing) return;
    _isEditing = false;
    _editingText = '';
    _cursorOffset = null;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Cell & Range Mutations (Routed through CommandStack)
  // ---------------------------------------------------------------------------

  /// Edits the text of the primary selected cell.
  void editActiveCell(String input) {
    editCellAt(_selection.primaryCell, input);
  }

  /// Inserts a Unicode [symbol] into the targeted spreadsheet cell.
  ///
  /// - If [targetCoordinate] is omitted, targets the primary active cell.
  /// - If the cell is in active edit mode and [cursorOffset] (or [_cursorOffset])
  ///   is available, inserts [symbol] at that cursor position.
  /// - Otherwise, appends [symbol] to the cell's existing input (or sets it if empty).
  /// - Commits the operation as a single, reversible [SetFormulaCommand] supporting Undo and Redo.
  /// - Preserves existing cell styles, formatting, and surrounding workbook data.
  void insertSymbol(
    String symbol, {
    CellCoordinate? targetCoordinate,
    int? cursorOffset,
  }) {
    final coord = targetCoordinate ?? _selection.primaryCell;
    final worksheet = activeWorksheet;
    final currentCell = worksheet.getCell(coord);
    final currentInput = currentCell?.rawInput ?? '';

    String newInput;
    if (_isEditing && _selection.primaryCell == coord) {
      final baseText = _editingText;
      final offset = cursorOffset ?? _cursorOffset;
      if (offset != null && offset >= 0 && offset <= baseText.length) {
        newInput =
            baseText.substring(0, offset) + symbol + baseText.substring(offset);
      } else {
        newInput = baseText + symbol;
      }
      _isEditing = false;
      _editingText = '';
      _cursorOffset = null;
    } else {
      newInput = currentInput.isEmpty ? symbol : currentInput + symbol;
    }

    editCellAt(coord, newInput);
  }

  /// Edits the text of the cell at [coordinate] and evaluates formulas.
  /// Returns `true` if edit was committed, or `false` if rejected by strict data validation.
  bool editCellAt(CellCoordinate coordinate, String input) {
    if (isCurrentSheetProtected) {
      final cell = activeWorksheet.getCell(coordinate);
      if (cell == null || cell.style.isLocked) {
        _protectionAlert = 'The cell you are trying to change is on a protected sheet. To make a change, unprotect the sheet.';
        notifyListeners();
        return false;
      }
    }

    final sanitizedInput = !input.startsWith('=')
        ? autoCorrectService.apply(input)
        : input;

    final validationRule = activeWorksheet.getValidationRuleForCell(coordinate);
    if (validationRule != null && validationRule.isEnabled) {
      final result = validationRule.validate(input);
      if (!result.isValid) {
        _lastValidationError = result.errorMessage;
        notifyListeners();
        if (validationRule.errorStyle == DataValidationErrorStyle.stop) {
          return false;
        }
      } else {
        _lastValidationError = null;
      }
    } else {
      _lastValidationError = null;
    }

    final cmd = SetFormulaCommand(
      engine: _engine,
      worksheet: activeWorksheet,
      coordinate: coordinate,
      newInput: sanitizedInput,
      workbook: _workbook,
    );
    _executeCommand(cmd);
    WorksheetAutoSizer.autoRecalculateRowHeight(
      activeWorksheet,
      coordinate.row,
    );
    return true;
  }

  /// Clears all cells within the current active selection range.
  void clearSelection() {
    final range = _selection.activeRange;
    if (isCurrentSheetProtected) {
      if (!canModifyRange(range)) {
        return;
      }
    }
    final cmd = ClearFormulaRangeCommand(
      engine: _engine,
      worksheet: activeWorksheet,
      range: range,
      workbook: _workbook,
    );
    _executeCommand(cmd);
    final maxRow = math.min(
      range.bottomRow,
      math.max(range.topRow, activeWorksheet.maxPopulatedRow),
    );
    for (int r = range.topRow; r <= maxRow; r++) {
      WorksheetAutoSizer.autoRecalculateRowHeight(activeWorksheet, r);
    }
  }

  /// Applies a [CellStyle] transformation across all cells in the active selection range.
  void applyStyleToSelection(
    CellStyle Function(CellStyle current) updater, {
    String? description,
  }) {
    final range = _selection.activeRange;
    final cmd = FormatRangeCommand(
      worksheet: activeWorksheet,
      range: range,
      styleUpdater: updater,
      customDescription: description,
    );
    _executeCommand(cmd);
    final maxRow = math.min(
      range.bottomRow,
      math.max(range.topRow, activeWorksheet.maxPopulatedRow),
    );
    for (int r = range.topRow; r <= maxRow; r++) {
      WorksheetAutoSizer.autoRecalculateRowHeight(activeWorksheet, r);
    }
  }

  /// Applies border styling (color, thickness, placement) across the active selection range.
  void applyBordersToSelection({
    CellBorderSide? top,
    CellBorderSide? bottom,
    CellBorderSide? left,
    CellBorderSide? right,
    bool isOutsideOnly = false,
    bool clearExisting = false,
    String? description,
  }) {
    final range = _selection.activeRange;
    final cmd = FormatRangeBordersCommand(
      worksheet: activeWorksheet,
      range: range,
      top: top,
      bottom: bottom,
      left: left,
      right: right,
      isOutsideOnly: isOutsideOnly,
      clearExisting: clearExisting,
      description: description ?? 'Format Borders',
    );
    _executeCommand(cmd);
  }

  /// Returns the common font family across the active selection, or null if mixed.
  String? getSelectionCommonFontFamily() {
    final range = _selection.activeRange;
    if (range.isSingleCell) {
      return (activeWorksheet
                      .getCell(CellCoordinate(range.topRow, range.leftCol))
                      ?.style ??
                  CellStyle.defaultStyle)
              .fontFamily ??
          'JetBrains Mono';
    }

    final populated = activeWorksheet.getPopulatedCellsInRange(range).toList();
    final totalCellCount =
        (range.bottomRow - range.topRow + 1) *
        (range.rightCol - range.leftCol + 1);
    final hasUnpopulated = populated.length < totalCellCount;

    String? commonFamily;
    if (hasUnpopulated) {
      commonFamily = CellStyle.defaultStyle.fontFamily ?? 'JetBrains Mono';
    }

    for (final cell in populated) {
      final family = cell.style.fontFamily ?? 'JetBrains Mono';
      if (commonFamily == null) {
        commonFamily = family;
      } else if (commonFamily != family) {
        return null; // Mixed
      }
    }
    return commonFamily;
  }

  /// Returns the common font size across the active selection, or null if mixed.
  double? getSelectionCommonFontSize() {
    final range = _selection.activeRange;
    if (range.isSingleCell) {
      return (activeWorksheet
                  .getCell(CellCoordinate(range.topRow, range.leftCol))
                  ?.style ??
              CellStyle.defaultStyle)
          .fontSize;
    }

    final populated = activeWorksheet.getPopulatedCellsInRange(range).toList();
    final totalCellCount =
        (range.bottomRow - range.topRow + 1) *
        (range.rightCol - range.leftCol + 1);
    final hasUnpopulated = populated.length < totalCellCount;

    double? commonSize;
    if (hasUnpopulated) {
      commonSize = CellStyle.defaultStyle.fontSize;
    }

    for (final cell in populated) {
      final size = cell.style.fontSize;
      if (commonSize == null) {
        commonSize = size;
      } else if (commonSize != size) {
        return null; // Mixed
      }
    }
    return commonSize;
  }

  /// Returns true if all cells in the selection are bold.
  bool getSelectionIsBold() {
    final range = _selection.activeRange;
    if (range.isSingleCell) {
      return (activeWorksheet
                  .getCell(CellCoordinate(range.topRow, range.leftCol))
                  ?.style ??
              CellStyle.defaultStyle)
          .isBold;
    }
    final populated = activeWorksheet.getPopulatedCellsInRange(range).toList();
    final totalCellCount =
        (range.bottomRow - range.topRow + 1) *
        (range.rightCol - range.leftCol + 1);
    final hasUnpopulated = populated.length < totalCellCount;
    if (hasUnpopulated && !CellStyle.defaultStyle.isBold) {
      return false;
    }
    if (populated.isEmpty) {
      return CellStyle.defaultStyle.isBold;
    }
    for (final cell in populated) {
      if (!cell.style.isBold) return false;
    }
    return true;
  }

  /// Returns true if all cells in the selection are italic.
  bool getSelectionIsItalic() {
    final range = _selection.activeRange;
    if (range.isSingleCell) {
      return (activeWorksheet
                  .getCell(CellCoordinate(range.topRow, range.leftCol))
                  ?.style ??
              CellStyle.defaultStyle)
          .isItalic;
    }
    final populated = activeWorksheet.getPopulatedCellsInRange(range).toList();
    final totalCellCount =
        (range.bottomRow - range.topRow + 1) *
        (range.rightCol - range.leftCol + 1);
    final hasUnpopulated = populated.length < totalCellCount;
    if (hasUnpopulated && !CellStyle.defaultStyle.isItalic) {
      return false;
    }
    if (populated.isEmpty) {
      return CellStyle.defaultStyle.isItalic;
    }
    for (final cell in populated) {
      if (!cell.style.isItalic) return false;
    }
    return true;
  }

  /// Returns true if all cells in the selection are underlined.
  bool getSelectionIsUnderline() {
    final range = _selection.activeRange;
    if (range.isSingleCell) {
      return (activeWorksheet
                  .getCell(CellCoordinate(range.topRow, range.leftCol))
                  ?.style ??
              CellStyle.defaultStyle)
          .isUnderline;
    }
    final populated = activeWorksheet.getPopulatedCellsInRange(range).toList();
    final totalCellCount =
        (range.bottomRow - range.topRow + 1) *
        (range.rightCol - range.leftCol + 1);
    final hasUnpopulated = populated.length < totalCellCount;
    if (hasUnpopulated && !CellStyle.defaultStyle.isUnderline) {
      return false;
    }
    if (populated.isEmpty) {
      return CellStyle.defaultStyle.isUnderline;
    }
    for (final cell in populated) {
      if (!cell.style.isUnderline) return false;
    }
    return true;
  }

  /// Returns true if all cells in the selection are strikethrough.
  bool getSelectionIsStrikethrough() {
    final range = _selection.activeRange;
    if (range.isSingleCell) {
      return (activeWorksheet
                  .getCell(CellCoordinate(range.topRow, range.leftCol))
                  ?.style ??
              CellStyle.defaultStyle)
          .isStrikethrough;
    }
    final populated = activeWorksheet.getPopulatedCellsInRange(range).toList();
    final totalCellCount =
        (range.bottomRow - range.topRow + 1) *
        (range.rightCol - range.leftCol + 1);
    final hasUnpopulated = populated.length < totalCellCount;
    if (hasUnpopulated && !CellStyle.defaultStyle.isStrikethrough) {
      return false;
    }
    if (populated.isEmpty) {
      return CellStyle.defaultStyle.isStrikethrough;
    }
    for (final cell in populated) {
      if (!cell.style.isStrikethrough) return false;
    }
    return true;
  }

  /// Toggles bold for the active selection.
  void toggleSelectionBold() {
    final willBeBold = !getSelectionIsBold();
    applyStyleToSelection(
      (s) => s.copyWith(isBold: willBeBold),
      description: 'Toggle Bold',
    );
  }

  /// Toggles italic for the active selection.
  void toggleSelectionItalic() {
    final willBeItalic = !getSelectionIsItalic();
    applyStyleToSelection(
      (s) => s.copyWith(isItalic: willBeItalic),
      description: 'Toggle Italic',
    );
  }

  /// Toggles underline for the active selection.
  void toggleSelectionUnderline() {
    final willBeUnderline = !getSelectionIsUnderline();
    applyStyleToSelection(
      (s) => s.copyWith(isUnderline: willBeUnderline),
      description: 'Toggle Underline',
    );
  }

  /// Toggles strikethrough for the active selection.
  void toggleSelectionStrikethrough() {
    final willBeStrike = !getSelectionIsStrikethrough();
    applyStyleToSelection(
      (s) => s.copyWith(isStrikethrough: willBeStrike),
      description: 'Toggle Strikethrough',
    );
  }

  /// Fills the top row of the active selection down through the range.
  void fillDownSelection() {
    final range = _selection.activeRange;
    if (range.topRow < range.bottomRow) {
      final cmd = FillDownCommand(
        worksheet: activeWorksheet,
        range: range,
        engine: _engine,
        workbook: _workbook,
      );
      _executeCommand(cmd);
    }
  }

  /// Executes Flash Fill heuristic pattern induction on the current active column.
  /// Returns `true` if a pattern was recognized and applied, or `false` with a notification otherwise.
  bool flashFill() {
    final primary = _selection.primaryCell;
    const engine = FlashFillEngine();

    final result = engine.fill(
      worksheet: activeWorksheet,
      targetCol: primary.col,
    );

    if (!result.success || result.generatedValues.isEmpty) {
      _protectionAlert = result.message;
      notifyListeners();
      return false;
    }

    final cmd = FlashFillCommand(
      worksheet: activeWorksheet,
      generatedValues: result.generatedValues,
      engine: _engine,
      workbook: _workbook,
      ruleDescription: result.inferredRule?.description ?? 'Pattern fill',
    );
    executeCommand(cmd);
    return true;
  }

  /// Triggers intelligent AutoSum on the active selection.
  /// Proposes the contiguous numeric range above or to the left,
  /// and initiates in-place editing so the user can review/edit the formula
  /// before committing with Enter or cancelling with Escape.
  void triggerAutoSum({String functionName = 'SUM'}) {
    if (!FunctionRegistry.hasFunction(functionName)) {
      throw ArgumentError.value(
        functionName,
        'functionName',
        'No formula evaluator is registered for this function.',
      );
    }
    final normalizedName = functionName.toUpperCase();
    final selection = _selection;
    CellCoordinate targetCell;
    CellRange? explicitRange;

    if (selection.activeRange.isSingleCell) {
      targetCell = selection.primaryCell;
    } else {
      final range = selection.activeRange;
      targetCell = CellCoordinate(range.bottomRow, range.leftCol);
      final cell = activeWorksheet.getCell(targetCell);
      if (cell == null || cell.isEmpty) {
        if (range.bottomRow > range.topRow) {
          explicitRange = CellRange.fromBounds(
            topRow: range.topRow,
            bottomRow: range.bottomRow - 1,
            leftCol: range.leftCol,
            rightCol: range.rightCol,
          );
        } else {
          targetCell = CellCoordinate(
            (range.bottomRow + 1).clamp(0, CellCoordinate.maxRows - 1),
            range.leftCol,
          );
          explicitRange = range;
        }
      } else {
        targetCell = CellCoordinate(
          (range.bottomRow + 1).clamp(0, CellCoordinate.maxRows - 1),
          range.leftCol,
        );
        explicitRange = range;
      }
      selectCell(targetCell);
    }

    final formula = explicitRange != null
        ? '=$normalizedName(${explicitRange.a1})'
        : AutoSumHelper.generateAutoSumFormula(
            activeWorksheet,
            targetCell,
            functionName: normalizedName,
          );

    _isEditing = true;
    _editingText = formula;
    _cursorOffset = formula.endsWith('()')
        ? formula.length - 1
        : formula.length;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Merged Cells Operations
  // ---------------------------------------------------------------------------

  /// Whether the current selection intersects with any merged cell range.
  bool get isSelectionMerged {
    final range = _selection.activeRange;
    if (activeWorksheet.getMergedRange(range.start) != null) return true;
    for (final m in activeWorksheet.mergedRanges) {
      if (m.intersects(range)) return true;
    }
    return false;
  }

  /// Checks if non-anchor cells inside [range] contain data that would be hidden on merge.
  bool rangeHasMultiplePopulatedCells(CellRange range) {
    final anchor = CellCoordinate(range.topRow, range.leftCol);
    for (int r = range.topRow; r <= range.bottomRow; r++) {
      for (int c = range.leftCol; c <= range.rightCol; c++) {
        final coord = CellCoordinate(r, c);
        if (coord != anchor) {
          final cell = activeWorksheet.getCell(coord);
          if (cell != null && !cell.isEmpty) {
            return true;
          }
        }
      }
    }
    return false;
  }

  /// Merges the active selection range into one cell and centers its content horizontally.
  /// If the selection is already an exact merged cell, toggles by unmerging.
  void mergeAndCenterSelection() {
    final range = _selection.activeRange;
    if (range.isSingleCell) {
      final existing = activeWorksheet.getMergedRange(range.start);
      if (existing != null) {
        unmergeSelection();
      }
      return;
    }

    if (isSelectionMerged) {
      final existing = activeWorksheet.getMergedRange(range.start);
      if (existing != null &&
          existing.topRow == range.topRow &&
          existing.bottomRow == range.bottomRow &&
          existing.leftCol == range.leftCol &&
          existing.rightCol == range.rightCol) {
        unmergeSelection();
        return;
      }
    }

    final cmd = MergeCellsCommand(
      worksheet: activeWorksheet,
      range: range,
      centerHorizontal: true,
      engine: _engine,
      workbook: _workbook,
    );
    _executeCommand(cmd);
    notifyListeners();
  }

  /// Merges each row within the active selection range horizontally.
  void mergeAcrossSelection() {
    final range = _selection.activeRange;
    if (range.colCount <= 1) return;

    final cmd = MergeAcrossCommand(
      worksheet: activeWorksheet,
      range: range,
      engine: _engine,
      workbook: _workbook,
    );
    _executeCommand(cmd);
    notifyListeners();
  }

  /// Merges the active selection range into one cell without modifying horizontal alignment.
  void mergeCellsSelection() {
    final range = _selection.activeRange;
    if (range.isSingleCell) return;

    final cmd = MergeCellsCommand(
      worksheet: activeWorksheet,
      range: range,
      centerHorizontal: false,
      engine: _engine,
      workbook: _workbook,
    );
    _executeCommand(cmd);
    notifyListeners();
  }

  /// Unmerges all merged cell ranges intersecting the current selection.
  void unmergeSelection() {
    final range = _selection.activeRange;
    final cmd = UnmergeCellsCommand(
      worksheet: activeWorksheet,
      range: range,
      engine: _engine,
      workbook: _workbook,
    );
    _executeCommand(cmd);
    notifyListeners();
  }

  /// Fills the leftmost column of the active selection right through the range.
  void fillRightSelection() {
    final range = _selection.activeRange;
    if (range.leftCol < range.rightCol) {
      final cmd = FillRightCommand(
        worksheet: activeWorksheet,
        range: range,
        engine: _engine,
        workbook: _workbook,
      );
      _executeCommand(cmd);
    }
  }

  /// Inserts [count] rows at the current active row.
  void insertRowAtActive({int count = 1}) {
    final row = _selection.primaryCell.row;
    final cmd = InsertRowsCommand(
      worksheet: activeWorksheet,
      startRow: row,
      count: count,
      engine: _engine,
      workbook: _workbook,
    );
    _executeCommand(cmd);
  }

  /// Inserts rows ABOVE the active selection.
  void insertRowsAbove({int? count}) {
    final range = _selection.activeRange;
    final row = range.topRow;
    final rowCount = count ?? range.rowCount;
    final cmd = InsertRowsCommand(
      worksheet: activeWorksheet,
      startRow: row,
      count: rowCount,
      engine: _engine,
      workbook: _workbook,
    );
    _executeCommand(cmd);
  }

  /// Inserts rows BELOW the active selection.
  void insertRowsBelow({int? count}) {
    final range = _selection.activeRange;
    final row = range.bottomRow + 1;
    final rowCount = count ?? range.rowCount;
    final cmd = InsertRowsCommand(
      worksheet: activeWorksheet,
      startRow: row,
      count: rowCount,
      engine: _engine,
      workbook: _workbook,
    );
    _executeCommand(cmd);
  }

  /// Deletes [count] rows starting at the current active row.
  void deleteRowAtActive({int count = 1}) {
    final row = _selection.primaryCell.row;
    final cmd = DeleteRowsCommand(
      worksheet: activeWorksheet,
      startRow: row,
      count: count,
      engine: _engine,
      workbook: _workbook,
    );
    _executeCommand(cmd);
  }

  /// Deletes the rows covered by the active selection.
  void deleteSelectedRows() {
    final range = _selection.activeRange;
    final cmd = DeleteRowsCommand(
      worksheet: activeWorksheet,
      startRow: range.topRow,
      count: range.rowCount,
      engine: _engine,
      workbook: _workbook,
    );
    _executeCommand(cmd);
  }

  /// Inserts [count] columns at the current active column.
  void insertColumnAtActive({int count = 1}) {
    final col = _selection.primaryCell.col;
    final cmd = InsertColumnsCommand(
      worksheet: activeWorksheet,
      startCol: col,
      count: count,
      engine: _engine,
      workbook: _workbook,
    );
    _executeCommand(cmd);
  }

  /// Inserts columns to the LEFT of the active selection.
  void insertColumnsLeft({int? count}) {
    final range = _selection.activeRange;
    final col = range.leftCol;
    final colCount = count ?? range.colCount;
    final cmd = InsertColumnsCommand(
      worksheet: activeWorksheet,
      startCol: col,
      count: colCount,
      engine: _engine,
      workbook: _workbook,
    );
    _executeCommand(cmd);
  }

  /// Inserts columns to the RIGHT of the active selection.
  void insertColumnsRight({int? count}) {
    final range = _selection.activeRange;
    final col = range.rightCol + 1;
    final colCount = count ?? range.colCount;
    final cmd = InsertColumnsCommand(
      worksheet: activeWorksheet,
      startCol: col,
      count: colCount,
      engine: _engine,
      workbook: _workbook,
    );
    _executeCommand(cmd);
  }

  /// Deletes [count] columns starting at the current active column.
  void deleteColumnAtActive({int count = 1}) {
    final col = _selection.primaryCell.col;
    final cmd = DeleteColumnsCommand(
      worksheet: activeWorksheet,
      startCol: col,
      count: count,
      engine: _engine,
      workbook: _workbook,
    );
    _executeCommand(cmd);
  }

  /// Deletes the columns covered by the active selection.
  void deleteSelectedColumns() {
    final range = _selection.activeRange;
    final cmd = DeleteColumnsCommand(
      worksheet: activeWorksheet,
      startCol: range.leftCol,
      count: range.colCount,
      engine: _engine,
      workbook: _workbook,
    );
    _executeCommand(cmd);
  }

  /// Creates a structured table within [range] on the active worksheet.
  ///
  /// Throws [StateError] if [range] overlaps an existing table.
  SheetTable? createTable({
    required CellRange range,
    bool hasHeaders = true,
    String? name,
    int headerFillColor = 0xFF2B579A,
    int headerTextColor = 0xFFFFFFFF,
    int alternateRowFillColor = 0xFFF2F5F9,
    int borderColor = 0xFFD9D9D9,
  }) {
    final cmd = CreateTableCommand(
      worksheet: activeWorksheet,
      range: range,
      name: name,
      hasHeaders: hasHeaders,
      headerFillColor: headerFillColor,
      headerTextColor: headerTextColor,
      alternateRowFillColor: alternateRowFillColor,
      borderColor: borderColor,
    );
    executeCommand(cmd);
    return cmd.createdTable;
  }

  /// Selects [chartId] or deselects all charts if null.
  void selectChart(String? chartId) {
    if (_selectedChartId != chartId ||
        (_selectedPictureId != null && chartId != null) ||
        (_selectedShapeId != null && chartId != null)) {
      _selectedChartId = chartId;
      if (chartId != null) {
        _selectedPictureId = null;
        _selectedShapeId = null;
      }
      notifyListeners();
    }
  }

  /// Inserts a new chart onto the active worksheet with undo/redo support.
  void insertChart(SheetChart chart) {
    final cmd = InsertChartCommand(worksheet: activeWorksheet, chart: chart);
    executeCommand(cmd);
    _selectedChartId = chart.id;
    _selectedPictureId = null;
    _selectedShapeId = null;
    _drawingShapeType = null;
    notifyListeners();
  }

  /// Deletes chart with [chartId] with undo/redo support.
  void deleteChart(String chartId) {
    final chart = activeWorksheet.getChart(chartId);
    if (chart != null) {
      final cmd = DeleteChartCommand(worksheet: activeWorksheet, chart: chart);
      executeCommand(cmd);
      if (_selectedChartId == chartId) {
        _selectedChartId = null;
      }
      notifyListeners();
    }
  }

  /// Updates an existing chart with undo/redo support.
  void updateChart(SheetChart newChart) {
    final oldChart = activeWorksheet.getChart(newChart.id);
    if (oldChart != null) {
      final cmd = UpdateChartCommand(
        worksheet: activeWorksheet,
        oldChart: oldChart,
        newChart: newChart,
      );
      executeCommand(cmd);
    }
  }

  /// Selects [pictureId] or deselects all pictures if null.
  void selectPicture(String? pictureId) {
    if (_selectedPictureId != pictureId ||
        (_selectedChartId != null && pictureId != null) ||
        (_selectedShapeId != null && pictureId != null)) {
      _selectedPictureId = pictureId;
      if (pictureId != null) {
        _selectedChartId = null;
        _selectedShapeId = null;
      }
      notifyListeners();
    }
  }

  /// Inserts a new picture onto the active worksheet with undo/redo support.
  void insertPicture(SheetPicture picture) {
    final cmd = InsertPictureCommand(
      worksheet: activeWorksheet,
      picture: picture,
    );
    executeCommand(cmd);
    _selectedPictureId = picture.id;
    _selectedChartId = null;
    _selectedShapeId = null;
    _drawingShapeType = null;
    notifyListeners();
  }

  /// Deletes picture with [pictureId] with undo/redo support.
  void deletePicture(String pictureId) {
    final picture = activeWorksheet.getPicture(pictureId);
    if (picture != null) {
      final cmd = DeletePictureCommand(
        worksheet: activeWorksheet,
        picture: picture,
      );
      executeCommand(cmd);
      if (_selectedPictureId == pictureId) {
        _selectedPictureId = null;
      }
      notifyListeners();
    }
  }

  /// Updates an existing picture with undo/redo support.
  void updatePicture(SheetPicture newPicture) {
    final oldPicture = activeWorksheet.getPicture(newPicture.id);
    if (oldPicture != null) {
      final cmd = UpdatePictureCommand(
        worksheet: activeWorksheet,
        oldPicture: oldPicture,
        newPicture: newPicture,
      );
      executeCommand(cmd);
    }
  }

  /// Selects [shapeId] or deselects all shapes if null.
  void selectShape(String? shapeId) {
    if (_selectedShapeId != shapeId ||
        (_selectedChartId != null && shapeId != null) ||
        (_selectedPictureId != null && shapeId != null)) {
      _selectedShapeId = shapeId;
      if (shapeId != null) {
        _selectedChartId = null;
        _selectedPictureId = null;
      }
      notifyListeners();
    }
  }

  /// Sets drawing mode with the specified [type], or cancels drawing mode if null.
  void setDrawingShapeType(ShapeType? type) {
    _drawingShapeType = type;
    if (type != null) {
      _selectedShapeId = null;
      _selectedPictureId = null;
      _selectedChartId = null;
    }
    notifyListeners();
  }

  /// Inserts a new shape onto the active worksheet with undo/redo support.
  void insertShape(SheetShape shape) {
    final cmd = InsertShapeCommand(worksheet: activeWorksheet, shape: shape);
    executeCommand(cmd);
    _selectedShapeId = shape.id;
    _selectedChartId = null;
    _selectedPictureId = null;
    _drawingShapeType = null;
    notifyListeners();
  }

  /// Deletes shape with [shapeId] with undo/redo support.
  void deleteShape(String shapeId) {
    final shape = activeWorksheet.getShape(shapeId);
    if (shape != null) {
      final cmd = DeleteShapeCommand(worksheet: activeWorksheet, shape: shape);
      executeCommand(cmd);
      if (_selectedShapeId == shapeId) {
        _selectedShapeId = null;
      }
      notifyListeners();
    }
  }

  /// Updates an existing shape with undo/redo support.
  void updateShape(SheetShape newShape) {
    final oldShape = activeWorksheet.getShape(newShape.id);
    if (oldShape != null) {
      final cmd = UpdateShapeCommand(
        worksheet: activeWorksheet,
        oldShape: oldShape,
        newShape: newShape,
      );
      executeCommand(cmd);
    }
  }

  /// Retrieves the hyperlink attached to [coordinate], or null if none.
  CellHyperlink? getHyperlink(CellCoordinate coordinate) =>
      activeWorksheet.getHyperlink(coordinate);

  /// Sets or updates a hyperlink on the cell at [coordinate] with undo/redo support.
  void setHyperlink({
    required CellCoordinate coordinate,
    required String url,
    required String displayText,
    String? tooltip,
  }) {
    final oldCell = activeWorksheet.getCellOrEmpty(coordinate);
    final oldHyperlink = activeWorksheet.getHyperlink(coordinate);

    final newRawInput = displayText.trim().isNotEmpty
        ? displayText.trim()
        : url;

    // Apply standard hyperlink blue + underline if style has default text color or existing link
    var newStyle = oldCell.style;
    if (newStyle.textColor == 0xFF202124 || oldHyperlink != null) {
      newStyle = newStyle.copyWith(textColor: 0xFF0563C1, isUnderline: true);
    } else {
      newStyle = newStyle.copyWith(isUnderline: true);
    }

    final newCell = Cell.fromInput(coordinate, newRawInput, style: newStyle);
    final newHyperlink = CellHyperlink(
      coordinate: coordinate,
      url: url,
      tooltip: tooltip,
    );

    final cmd = SetHyperlinkCommand(
      worksheet: activeWorksheet,
      coordinate: coordinate,
      oldCell: oldCell,
      newCell: newCell,
      oldHyperlink: oldHyperlink,
      newHyperlink: newHyperlink,
    );
    executeCommand(cmd);
  }

  /// Removes the hyperlink from the cell at [coordinate] without deleting the cell value.
  void removeHyperlink(CellCoordinate coordinate) {
    final oldHyperlink = activeWorksheet.getHyperlink(coordinate);
    if (oldHyperlink == null) return;

    final oldCell = activeWorksheet.getCellOrEmpty(coordinate);
    var newStyle = oldCell.style;

    if (newStyle.textColor == 0xFF0563C1) {
      newStyle = newStyle.copyWith(textColor: 0xFF202124, isUnderline: false);
    } else {
      newStyle = newStyle.copyWith(isUnderline: false);
    }

    final newCell = oldCell.copyWith(style: newStyle);

    final cmd = SetHyperlinkCommand(
      worksheet: activeWorksheet,
      coordinate: coordinate,
      oldCell: oldCell,
      newCell: newCell,
      oldHyperlink: oldHyperlink,
      newHyperlink: null,
      description: 'Remove Hyperlink',
    );
    executeCommand(cmd);
  }

  /// Safely opens [url] in an external browser using [url_launcher].
  ///
  /// Returns `true` if opened successfully, or `false` on failure or validation error.
  Future<bool> openHyperlink(String url) async {
    final validation = HyperlinkValidator.validate(url);
    if (!validation.isValid) {
      return false;
    }

    final uri = Uri.parse(validation.normalizedUrl!);
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      return launched;
    } catch (_) {
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // Cell Notes / Comments (Routed through CommandStack)
  // ---------------------------------------------------------------------------

  String _reviewKey(String sheetId, CellCoordinate coordinate) =>
      '$sheetId:${coordinate.row}:${coordinate.col}';

  /// Retrieves the note attached to [coordinate] in the active worksheet.
  CellNote? getNote(CellCoordinate coordinate) {
    return activeWorksheet.getNote(coordinate);
  }

  /// Sets or updates a note on the cell at [coordinate] with [text].
  ///
  /// Reversible via [SetCellNoteCommand].
  void setNote({
    required CellCoordinate coordinate,
    required String text,
    String? author,
  }) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    _hiddenNoteKeys.remove(_reviewKey(activeWorksheet.id, coordinate));

    final oldNote = activeWorksheet.getNote(coordinate);
    final newNote = CellNote(
      coordinate: coordinate,
      text: trimmed,
      author: author,
      updatedAt: DateTime.now(),
    );

    final cmd = SetCellNoteCommand(
      worksheet: activeWorksheet,
      coordinate: coordinate,
      oldNote: oldNote,
      newNote: newNote,
    );
    executeCommand(cmd);
  }

  /// Removes the note at [coordinate] in the active worksheet.
  ///
  /// Reversible via [SetCellNoteCommand].
  void removeNote(CellCoordinate coordinate) {
    final oldNote = activeWorksheet.getNote(coordinate);
    if (oldNote == null) return;
    _hiddenNoteKeys.remove(_reviewKey(activeWorksheet.id, coordinate));

    final cmd = SetCellNoteCommand(
      worksheet: activeWorksheet,
      coordinate: coordinate,
      oldNote: oldNote,
      newNote: null,
      description: 'Delete Note',
    );
    executeCommand(cmd);
  }

  bool isNoteVisible(String sheetId, CellCoordinate coordinate) =>
      !_hiddenNoteKeys.contains(_reviewKey(sheetId, coordinate));

  void toggleNoteVisibility(String sheetId, CellCoordinate coordinate) {
    final key = _reviewKey(sheetId, coordinate);
    if (isNoteVisible(sheetId, coordinate)) {
      _hiddenNoteKeys.add(key);
    } else {
      _hiddenNoteKeys.remove(key);
    }
    notifyListeners();
  }

  CellComment? getComment(CellCoordinate coordinate) =>
      activeWorksheet.getComment(coordinate);

  bool get showAllComments => _showAllComments;

  bool isCommentVisible(String sheetId, CellCoordinate coordinate) {
    final key = _reviewKey(sheetId, coordinate);
    return _showAllComments ||
        (_shownCommentKeys.contains(key) && !_hiddenCommentKeys.contains(key));
  }

  void setComment({
    required CellCoordinate coordinate,
    required String text,
    String? author,
  }) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final worksheet = activeWorksheet;
    final oldComment = worksheet.getComment(coordinate);
    final now = DateTime.now();
    final newComment = CellComment(
      id:
          oldComment?.id ??
          'comment_${now.microsecondsSinceEpoch}_${coordinate.row}_${coordinate.col}',
      sheetId: worksheet.id,
      coordinate: coordinate,
      text: trimmed,
      author: oldComment?.author ?? author ?? 'Local user',
      createdAt: oldComment?.createdAt ?? now,
      updatedAt: now,
      isResolved: oldComment?.isResolved ?? false,
    );
    executeCommand(
      SetCellCommentCommand(
        worksheet: worksheet,
        coordinate: coordinate,
        oldComment: oldComment,
        newComment: newComment,
      ),
    );
    showComment(worksheet.id, coordinate);
  }

  void removeComment(CellCoordinate coordinate) {
    final worksheet = activeWorksheet;
    final oldComment = worksheet.getComment(coordinate);
    if (oldComment == null) return;

    executeCommand(
      SetCellCommentCommand(
        worksheet: worksheet,
        coordinate: coordinate,
        oldComment: oldComment,
        newComment: null,
      ),
    );
    final key = _reviewKey(worksheet.id, coordinate);
    _shownCommentKeys.remove(key);
    _hiddenCommentKeys.remove(key);
  }

  void showComment(String sheetId, CellCoordinate coordinate) {
    final key = _reviewKey(sheetId, coordinate);
    _hiddenCommentKeys.remove(key);
    _shownCommentKeys.add(key);
    notifyListeners();
  }

  void hideComment(String sheetId, CellCoordinate coordinate) {
    final key = _reviewKey(sheetId, coordinate);
    _shownCommentKeys.remove(key);
    _hiddenCommentKeys.add(key);
    notifyListeners();
  }

  void toggleCommentVisibility(String sheetId, CellCoordinate coordinate) {
    if (isCommentVisible(sheetId, coordinate)) {
      hideComment(sheetId, coordinate);
    } else {
      showComment(sheetId, coordinate);
    }
  }

  void setShowAllComments(bool show) {
    if (_showAllComments == show) return;
    _showAllComments = show;
    notifyListeners();
  }

  bool navigateComment({required bool next}) {
    final comments =
        <MapEntry<Worksheet, CellComment>>[
          for (final worksheet in _workbook.sheets)
            for (final comment in worksheet.comments.values)
              MapEntry(worksheet, comment),
        ]..sort((left, right) {
          final sheetOrder = _workbook.sheets
              .indexOf(left.key)
              .compareTo(_workbook.sheets.indexOf(right.key));
          if (sheetOrder != 0) return sheetOrder;
          final rowOrder = left.value.coordinate.row.compareTo(
            right.value.coordinate.row,
          );
          return rowOrder != 0
              ? rowOrder
              : left.value.coordinate.col.compareTo(right.value.coordinate.col);
        });
    if (comments.isEmpty) return false;

    final activeId = activeWorksheet.id;
    final currentIndex = comments.indexWhere(
      (entry) =>
          entry.key.id == activeId &&
          entry.value.coordinate == _selection.primaryCell,
    );
    final targetIndex = next
        ? (currentIndex + 1) % comments.length
        : (currentIndex < 0
              ? comments.length - 1
              : (currentIndex - 1 + comments.length) % comments.length);
    final target = comments[targetIndex];
    setActiveSheetIndex(_workbook.sheets.indexOf(target.key));
    selectCell(target.value.coordinate);
    showComment(target.key.id, target.value.coordinate);
    return true;
  }

  // ---------------------------------------------------------------------------
  // Data Validation (Routed through CommandStack)
  // ---------------------------------------------------------------------------

  String? _lastValidationError;

  /// The most recent validation error message, or null if none.
  String? get lastValidationError => _lastValidationError;

  /// Clears the last validation error.
  void clearValidationError() {
    if (_lastValidationError != null) {
      _lastValidationError = null;
      notifyListeners();
    }
  }

  /// Retrieves the active data validation rule for [coordinate], or null.
  DataValidationRule? getValidationRuleForCell(CellCoordinate coordinate) =>
      activeWorksheet.getValidationRuleForCell(coordinate);

  /// Sets or updates a data validation rule on the active worksheet with undo/redo support.
  void setValidationRule(DataValidationRule rule) {
    final oldRule = activeWorksheet.getValidationRuleForCell(rule.range.start);
    final cmd = SetDataValidationCommand(
      worksheet: activeWorksheet,
      oldRule: oldRule,
      newRule: rule,
    );
    executeCommand(cmd);
  }

  /// Removes a data validation rule by [ruleId] with undo/redo support.
  void removeValidationRule(String ruleId) {
    final rule = activeWorksheet.validationRules
        .cast<DataValidationRule?>()
        .firstWhere((r) => r?.id == ruleId, orElse: () => null);
    if (rule == null) return;

    final cmd = SetDataValidationCommand(
      worksheet: activeWorksheet,
      oldRule: rule,
      newRule: null,
      description: 'Remove Data Validation',
    );
    executeCommand(cmd);
  }

  /// Clears validation rules on the specified [range] or active selection.
  void clearValidationOnRange([CellRange? range]) {
    final targetRange = range ?? selection.activeRange;
    for (final rule in activeWorksheet.validationRules) {
      if (rule.range.intersects(targetRange)) {
        removeValidationRule(rule.id);
      }
    }
  }

  /// Toggles filtering on the active worksheet.
  void toggleFilter() {
    final sheet = activeWorksheet;
    if (sheet.filter != null) {
      sheet.filter = null;
      sheet.clearHiddenRows();
    } else {
      var range = _selection.activeRange;
      if (range.isSingleCell) {
        final maxCol = sheet.maxPopulatedCol;
        final maxRow = sheet.maxPopulatedRow;
        if (maxCol >= 0 && maxRow >= 0) {
          range = CellRange(
            const CellCoordinate(0, 0),
            CellCoordinate(maxRow, maxCol),
          );
        }
      }
      final filter = WorksheetFilter(range: range);
      sheet.filter = filter;
    }
    notifyListeners();
  }

  /// Applies a column filter criteria to the active worksheet filter.
  void applyColumnFilter(int colIndex, ColumnFilterCriteria criteria) {
    final sheet = activeWorksheet;
    var filter = sheet.filter as WorksheetFilter?;
    if (filter == null) {
      toggleFilter();
      filter = sheet.filter as WorksheetFilter?;
    }
    if (filter != null) {
      filter.setColumnFilter(colIndex, criteria);
      filter.apply(sheet);
      notifyListeners();
    }
  }

  /// Clears filter criteria from [colIndex].
  void clearColumnFilter(int colIndex) {
    final sheet = activeWorksheet;
    final filter = sheet.filter as WorksheetFilter?;
    if (filter != null) {
      filter.clearColumnFilter(colIndex);
      filter.apply(sheet);
      notifyListeners();
    }
  }

  /// Clears all column filter criteria while keeping filter enabled.
  void clearAllFilters() {
    final sheet = activeWorksheet;
    final filter = sheet.filter as WorksheetFilter?;
    if (filter != null) {
      filter.clearAll();
      filter.apply(sheet);
      notifyListeners();
    }
  }

  /// Reapplies the active filter after cell values in its range change.
  void reapplyFilters() {
    final sheet = activeWorksheet;
    final filter = sheet.filter;
    if (filter is WorksheetFilter) {
      filter.apply(sheet);
      notifyListeners();
    }
  }

  /// Sets the frozen rows and columns on the active worksheet.
  void setFreezePanes({int rows = 0, int cols = 0}) {
    final sheet = activeWorksheet;
    final nextRows = rows.clamp(0, 50).toInt();
    final nextCols = cols.clamp(0, 30).toInt();
    if (sheet.frozenRows == nextRows && sheet.frozenCols == nextCols) return;
    sheet.freezePanes(rows: nextRows, cols: nextCols);
    _isDirty = true;
    notifyListeners();
  }

  /// Unfreezes all rows and columns on the active worksheet.
  void unfreezePanes() {
    final sheet = activeWorksheet;
    if (sheet.frozenRows == 0 && sheet.frozenCols == 0) return;
    sheet.unfreezePanes();
    _isDirty = true;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Worksheet Operations (Routed through CommandStack)
  // ---------------------------------------------------------------------------

  /// Adds a new worksheet tab to the workbook.
  void addWorksheet({String? name, int? index}) {
    if (isWorkbookProtected) {
      _protectionAlert =
          'Workbook structure is protected and cannot be modified.';
      notifyListeners();
      return;
    }
    final cmd = AddWorksheetCommand(
      workbook: _workbook,
      name: name,
      index: index,
    );
    _executeCommand(cmd);
  }

  /// Removes the worksheet at [index].
  void removeWorksheetAt(int index) {
    if (isWorkbookProtected) {
      _protectionAlert =
          'Workbook structure is protected and cannot be modified.';
      notifyListeners();
      return;
    }
    final cmd = RemoveWorksheetCommand(workbook: _workbook, index: index);
    _executeCommand(cmd);
  }

  /// Renames the worksheet at [index] to [newName].
  void renameWorksheet(int index, String newName) {
    if (isWorkbookProtected) {
      _protectionAlert =
          'Workbook structure is protected and cannot be modified.';
      notifyListeners();
      return;
    }
    final cmd = RenameWorksheetCommand(
      workbook: _workbook,
      index: index,
      newName: newName,
    );
    _executeCommand(cmd);
  }

  /// Reorders a worksheet tab from [oldIndex] to [newIndex].
  void reorderWorksheets(int oldIndex, int newIndex) {
    if (isWorkbookProtected) {
      _protectionAlert =
          'Workbook structure is protected and cannot be modified.';
      notifyListeners();
      return;
    }
    final cmd = ReorderWorksheetCommand(
      workbook: _workbook,
      oldIndex: oldIndex,
      newIndex: newIndex,
    );
    _executeCommand(cmd);
  }

  /// Resizes column [colIndex] on the active worksheet.
  /// If [colIndex] is within a multi-column selection, resizes all selected columns.
  void resizeColumn(int colIndex, double width) {
    final range = _selection.activeRange;
    final isMultiCol =
        colIndex >= range.leftCol &&
        colIndex <= range.rightCol &&
        range.leftCol < range.rightCol;

    if (isMultiCol) {
      for (int c = range.leftCol; c <= range.rightCol; c++) {
        _executeCommand(
          ResizeColumnCommand(
            worksheet: activeWorksheet,
            colIndex: c,
            newWidth: width,
          ),
        );
      }
    } else {
      final cmd = ResizeColumnCommand(
        worksheet: activeWorksheet,
        colIndex: colIndex,
        newWidth: width,
      );
      _executeCommand(cmd);
    }
  }

  /// Resizes row [rowIndex] on the active worksheet.
  /// If [rowIndex] is within a multi-row selection, resizes all selected rows.
  void resizeRow(int rowIndex, double height) {
    final range = _selection.activeRange;
    final isMultiRow =
        rowIndex >= range.topRow &&
        rowIndex <= range.bottomRow &&
        range.topRow < range.bottomRow;

    if (isMultiRow) {
      for (int r = range.topRow; r <= range.bottomRow; r++) {
        _executeCommand(
          ResizeRowCommand(
            worksheet: activeWorksheet,
            rowIndex: r,
            newHeight: height,
          ),
        );
      }
    } else {
      final cmd = ResizeRowCommand(
        worksheet: activeWorksheet,
        rowIndex: rowIndex,
        newHeight: height,
      );
      _executeCommand(cmd);
    }
  }

  /// Auto-fits column [colIndex] on the active worksheet to its contents.
  /// If [colIndex] is within a multi-column selection, auto-fits all selected columns.
  void autoFitColumn(int colIndex) {
    final range = _selection.activeRange;
    final isMultiCol =
        colIndex >= range.leftCol &&
        colIndex <= range.rightCol &&
        range.leftCol < range.rightCol;

    if (isMultiCol) {
      for (int c = range.leftCol; c <= range.rightCol; c++) {
        WorksheetAutoSizer.autoFitColumn(activeWorksheet, c);
      }
    } else {
      WorksheetAutoSizer.autoFitColumn(activeWorksheet, colIndex);
    }
    _isDirty = true;
    notifyListeners();
  }

  /// Auto-fits row [rowIndex] on the active worksheet to its contents.
  /// If [rowIndex] is within a multi-row selection, auto-fits all selected rows.
  void autoFitRow(int rowIndex) {
    final range = _selection.activeRange;
    final isMultiRow =
        rowIndex >= range.topRow &&
        rowIndex <= range.bottomRow &&
        range.topRow < range.bottomRow;

    if (isMultiRow) {
      for (int r = range.topRow; r <= range.bottomRow; r++) {
        WorksheetAutoSizer.autoFitRow(activeWorksheet, r);
      }
    } else {
      WorksheetAutoSizer.autoFitRow(activeWorksheet, rowIndex);
    }
    _isDirty = true;
    notifyListeners();
  }

  /// Auto-fits all columns and rows in the active selection.
  void autoFitSelection() {
    final range = _selection.activeRange;
    for (int c = range.leftCol; c <= range.rightCol; c++) {
      WorksheetAutoSizer.autoFitColumn(activeWorksheet, c);
    }
    for (int r = range.topRow; r <= range.bottomRow; r++) {
      WorksheetAutoSizer.autoFitRow(activeWorksheet, r);
    }
    _isDirty = true;
    notifyListeners();
  }

  /// Adds a conditional formatting rule to the active worksheet with undo/redo support.
  void addConditionalRule(ConditionalFormatRule rule) {
    final cmd = AddConditionalRuleCommand(
      worksheet: activeWorksheet,
      rule: rule,
    );
    _executeCommand(cmd);
  }

  /// Clears conditional formatting rules from [range] (or selection) with undo/redo support.
  void clearConditionalRules([CellRange? range]) {
    final targetRange = range ?? _selection.activeRange;
    final cmd = ClearConditionalRulesCommand(
      worksheet: activeWorksheet,
      range: targetRange,
    );
    _executeCommand(cmd);
  }

  /// Clears all conditional formatting rules from the active worksheet.
  void clearAllConditionalRulesOnSheet() {
    final cmd = ClearConditionalRulesCommand(worksheet: activeWorksheet);
    _executeCommand(cmd);
  }

  /// Returns the effective [CellStyle] for [coordinate] on the active worksheet.
  CellStyle getEffectiveCellStyle(CellCoordinate coordinate) {
    return activeWorksheet.getEffectiveStyle(coordinate);
  }

  /// Applies persisted page setup settings to the active worksheet.
  void updatePageSetup(PageSetupModel pageSetup) {
    final next = pageSetup.copy();
    next.validate();
    activeWorksheet.pageSetup = next;
    _isDirty = true;
    notifyListeners();
  }

  /// Updates worksheet view options without changing print settings or cell data.
  void updateViewOptions({bool? gridlines, bool? headings, bool? formulaBar}) {
    if (gridlines == null && headings == null && formulaBar == null) return;
    final sheet = activeWorksheet;
    if ((gridlines == null || gridlines == sheet.showGridlines) &&
        (headings == null || headings == sheet.showHeadings) &&
        (formulaBar == null || formulaBar == sheet.showFormulaBar)) {
      return;
    }
    if (gridlines != null) sheet.showGridlines = gridlines;
    if (headings != null) sheet.showHeadings = headings;
    if (formulaBar != null) sheet.showFormulaBar = formulaBar;
    _isDirty = true;
    notifyListeners();
  }

  /// Sets the active sheet's view scale. View settings do not enter cell undo history.
  void setZoomFactor(double factor) {
    if (!factor.isFinite) {
      throw ArgumentError.value(factor, 'factor', 'Must be finite');
    }
    final sheet = activeWorksheet;
    final next = factor
        .clamp(Worksheet.minZoomFactor, Worksheet.maxZoomFactor)
        .toDouble();
    if (sheet.zoomFactor == next) return;
    sheet.zoomFactor = next;
    _isDirty = true;
    notifyListeners();
  }

  void resetZoom() => setZoomFactor(1.0);

  /// Records the usable grid body size in sheet-coordinate pixels.
  void updateGridViewportSize({required double width, required double height}) {
    if (!width.isFinite || !height.isFinite) return;
    _gridViewportWidth = math.max(0.0, width);
    _gridViewportHeight = math.max(0.0, height);
  }

  /// Fits the selected range within the currently available grid viewport.
  void zoomToSelection() {
    if (_gridViewportWidth <= 0 || _gridViewportHeight <= 0) return;
    final sheet = activeWorksheet;
    final range = _selection.activeRange;
    final rangeWidth =
        sheet.getColumnOffset(range.rightCol + 1) -
        sheet.getColumnOffset(range.leftCol);
    final rangeHeight =
        sheet.getRowOffset(range.bottomRow + 1) -
        sheet.getRowOffset(range.topRow);
    if (rangeWidth <= 0 || rangeHeight <= 0) return;

    var availableWidth = _gridViewportWidth;
    var availableHeight = _gridViewportHeight;
    if (range.leftCol >= sheet.frozenCols && sheet.frozenCols > 0) {
      availableWidth -= sheet.getColumnOffset(sheet.frozenCols);
    }
    if (range.topRow >= sheet.frozenRows && sheet.frozenRows > 0) {
      availableHeight -= sheet.getRowOffset(sheet.frozenRows);
    }
    if (availableWidth <= 0 || availableHeight <= 0) return;

    final fit = math.min(
      availableWidth / rangeWidth,
      availableHeight / rangeHeight,
    );
    setZoomFactor(fit * 0.96);
  }

  // ---------------------------------------------------------------------------
  // Selection & Navigation
  // ---------------------------------------------------------------------------

  /// Switches the active worksheet to [index] and resets selection to A1.
  void setActiveSheetIndex(int index) {
    if (index == _workbook.activeSheetIndex) return;
    _workbook.activeSheetIndex = index;
    _selection = SelectionState.initial;
    _formulaTraceCoordinates = const [];
    _formulaTraceOrigin = null;
    notifyListeners();
  }

  /// Selects a single cell at [coordinate].
  void selectCell(CellCoordinate coordinate) {
    if (_isEditing && coordinate != _selection.primaryCell) {
      commitEdit();
    }
    _selectedChartId = null;
    _selectedPictureId = null;
    _selectedShapeId = null;
    final merged = activeWorksheet.getMergedRange(coordinate);
    if (merged != null) {
      final anchor = CellCoordinate(merged.topRow, merged.leftCol);
      _selection = SelectionState.fromRange(merged, primaryCell: anchor);
    } else {
      _selection = _selection.selectCell(coordinate);
    }
    notifyListeners();
  }

  /// Selects a rectangular range from [range].
  void selectRange(CellRange range, {CellCoordinate? primaryCell}) {
    _selectedChartId = null;
    _selectedPictureId = null;
    _selectedShapeId = null;
    _selection = SelectionState.fromRange(range, primaryCell: primaryCell);
    notifyListeners();
  }

  /// Extends the active selection from the primary anchor to [toCoordinate].
  void extendSelection(CellCoordinate toCoordinate) {
    final sel = _selection.extendSelection(toCoordinate);
    bool expanded = true;
    var range = sel.activeRange;
    while (expanded) {
      expanded = false;
      for (final m in activeWorksheet.mergedRanges) {
        if (m.intersects(range)) {
          final newLeft = math.min(range.leftCol, m.leftCol);
          final newRight = math.max(range.rightCol, m.rightCol);
          final newTop = math.min(range.topRow, m.topRow);
          final newBottom = math.max(range.bottomRow, m.bottomRow);
          if (newLeft != range.leftCol ||
              newRight != range.rightCol ||
              newTop != range.topRow ||
              newBottom != range.bottomRow) {
            range = CellRange.fromBounds(
              topRow: newTop,
              bottomRow: newBottom,
              leftCol: newLeft,
              rightCol: newRight,
            );
            expanded = true;
          }
        }
      }
    }
    _selection = SelectionState(
      primaryCell: sel.primaryCell,
      activeRange: range,
      secondaryRanges: sel.secondaryRanges,
      mode: range.isSingleCell ? SelectionMode.cell : SelectionMode.range,
    );
    notifyListeners();
  }

  /// Selects an entire row.
  void selectEntireRow(int row) {
    _selection = _selection.selectEntireRow(row);
    notifyListeners();
  }

  /// Selects an entire column.
  void selectEntireColumn(int col) {
    _selection = _selection.selectEntireColumn(col);
    notifyListeners();
  }

  /// Selects the entire worksheet.
  void selectAll() {
    _selection = _selection.selectAll();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Undo, Redo and Lifecycle
  // ---------------------------------------------------------------------------

  /// Undoes the most recent command.
  bool undo() {
    if (_isEditing) {
      cancelEdit();
    }
    final undone = _commandStack.undo();
    if (undone != null) {
      // After undo, recalculate all formulas in context to ensure consistency
      _engine.recalculateAll(activeWorksheet, workbook: _workbook);
      for (int r = 0; r <= activeWorksheet.maxPopulatedRow; r++) {
        WorksheetAutoSizer.autoRecalculateRowHeight(activeWorksheet, r);
      }
      _isDirty = true;
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Redoes the most recently undone command.
  bool redo() {
    if (_isEditing) {
      cancelEdit();
    }
    final redone = _commandStack.redo();
    if (redone != null) {
      // After redo, recalculate all formulas in context to ensure consistency
      _engine.recalculateAll(activeWorksheet, workbook: _workbook);
      for (int r = 0; r <= activeWorksheet.maxPopulatedRow; r++) {
        WorksheetAutoSizer.autoRecalculateRowHeight(activeWorksheet, r);
      }
      _isDirty = true;
      notifyListeners();
      return true;
    }
    return false;
  }

  /// Replaces the current workbook with a new [workbook] instance (e.g. after file open).
  void loadWorkbook(Workbook workbook, {String? filePath}) {
    _workbook = workbook;
    _selection = SelectionState.initial;
    _filePath = filePath;
    _isDirty = false;
    _commandStack.clear();
    _engine.automaticCalculation =
        workbook.calculationMode == CalculationMode.automatic;
    // Re-register and evaluate all formula cells across all sheets
    _engine.recalculateWorkbook(workbook);
    notifyListeners();
  }

  /// Resets dirty state, typically called after a successful file save.
  void markClean({String? savedFilePath}) {
    _isDirty = false;
    if (savedFilePath != null) {
      _filePath = savedFilePath;
    }
    notifyListeners();
  }

  /// Updates the associated local file path.
  void setFilePath(String? path) {
    _filePath = path;
    notifyListeners();
  }

  /// Validates clipboard batch values against their destination cell rules.
  ///
  /// Returns false without modifying the worksheet if a stop-style validation
  /// rule rejects any value in the batch.
  bool validateBatchImport(List<List<String>> rows, CellCoordinate origin) {
    String? validationMessage;

    for (var row = 0; row < rows.length; row++) {
      for (var col = 0; col < rows[row].length; col++) {
        final coordinate = CellCoordinate(
          (origin.row + row).clamp(0, CellCoordinate.maxRows - 1),
          (origin.col + col).clamp(0, CellCoordinate.maxCols - 1),
        );
        final rule = activeWorksheet.getValidationRuleForCell(coordinate);
        if (rule == null || !rule.isEnabled) continue;

        final result = rule.validate(rows[row][col]);
        if (!result.isValid) {
          if (rule.errorStyle == DataValidationErrorStyle.stop) {
            if (_lastValidationError != result.errorMessage) {
              _lastValidationError = result.errorMessage;
              notifyListeners();
            }
            return false;
          }
          validationMessage ??= result.errorMessage;
        }
      }
    }

    if (_lastValidationError != validationMessage) {
      _lastValidationError = validationMessage;
      notifyListeners();
    }
    return true;
  }

  /// Executes a [BatchImportCommand] as a single undoable step.
  ///
  /// Used by [CsvService] and [ClipboardManager] to perform multi-cell
  /// imports while keeping the undo stack coherent.
  void executeBatchImport(BatchImportCommand command) {
    _executeCommand(command);
  }

  /// Clears the active sheet and then executes [command] as one compound step.
  ///
  /// Used for "Replace Active Sheet" import mode.
  void clearAndImport(BatchImportCommand command) {
    activeWorksheet.clear();
    _executeCommand(command);
  }

  /// Executes [command] on the command stack and notifies listeners.
  void executeCommand(Command command) {
    // 1. Workbook Structure Protection Guard
    if (isWorkbookProtected) {
      if (command is AddWorksheetCommand ||
          command is RemoveWorksheetCommand ||
          command is RenameWorksheetCommand ||
          command is ReorderWorksheetCommand) {
        _protectionAlert =
            'Workbook structure is protected and cannot be modified.';
        notifyListeners();
        return;
      }
    }

    // 2. Sheet & Granular Cell Locking Protection Guard
    if (isCurrentSheetProtected) {
      final sheet = activeWorksheet;
      final options = getSheetProtectionOptions(sheet.id);

      if (command is SetFormulaCommand) {
        if (isCellLocked(command.coordinate, sheet: sheet)) {
          _protectionAlert = 'The cell you are trying to change is on a protected sheet. To make a change, unprotect the sheet.';
          notifyListeners();
          return;
        }
      } else if (command is ClearFormulaRangeCommand) {
        if (!canModifyRange(command.range, sheet: sheet)) {
          return;
        }
      } else if (command is PasteCellsCommand) {
        final origin = command.origin;
        final rCount =
            command.richCells?.length ?? command.textRows?.length ?? 1;
        final cCount =
            command.richCells?.fold<int>(
              0,
              (m, r) => r.length > m ? r.length : m,
            ) ??
            command.textRows?.fold<int>(
              0,
              (m, r) => r.length > m ? r.length : m,
            ) ??
            1;
        final endCoord = CellCoordinate(
          origin.row + rCount - 1,
          origin.col + cCount - 1,
        );
        if (!canModifyRange(CellRange(origin, endCoord), sheet: sheet)) {
          return;
        }
      } else if (command is PasteSpecialCommand) {
        final origin = command.origin;
        final int rCount = command.options.transpose
            ? command.srcCols
            : command.srcRows;
        final int cCount = command.options.transpose
            ? command.srcRows
            : command.srcCols;
        final endCoord = CellCoordinate(
          origin.row + rCount - 1,
          origin.col + cCount - 1,
        );
        if (!canModifyRange(CellRange(origin, endCoord), sheet: sheet)) {
          return;
        }
      } else if (command is FillDownCommand) {
        if (!canModifyRange(command.range, sheet: sheet)) {
          return;
        }
      } else if (command is FillRightCommand) {
        if (!canModifyRange(command.range, sheet: sheet)) {
          return;
        }
      } else if (command is SortRangeCommand) {
        if (!options.sort ||
            !canModifyRange(command.options.range, sheet: sheet)) {
          _protectionAlert =
              'Sorting is not allowed on this protected sheet or range.';
          notifyListeners();
          return;
        }
      } else if (command is FormatRangeCommand) {
        if (!options.formatCells &&
            !canModifyRange(command.range, sheet: sheet)) {
          _protectionAlert =
              'Cell formatting is not permitted on this protected sheet.';
          notifyListeners();
          return;
        }
      }
    }

    _commandStack.execute(command);
    _isDirty = true;
    notifyListeners();
  }

  void _executeCommand(Command command) => executeCommand(command);

  @override
  void dispose() {
    autocompleteController.dispose();
    super.dispose();
  }
}
