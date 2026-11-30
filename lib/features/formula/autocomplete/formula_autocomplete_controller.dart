import 'package:flutter/foundation.dart';

import '../../../domain/formula/function_metadata.dart';
import 'formula_autocomplete_service.dart';

/// ChangeNotifier that manages autocomplete and argument assistance state
/// for formula editors (in-grid and formula bar).
class FormulaAutocompleteController extends ChangeNotifier {
  final _service = FormulaAutocompleteService();

  bool _isDismissed = false;
  List<FormulaFunctionMetadata> _suggestions = [];
  FormulaArgumentContext? _argumentContext;
  int _selectedIndex = 0;

  /// Whether any autocomplete UI (suggestions or argument assistance) should be visible.
  bool get isOpen =>
      !_isDismissed && (_suggestions.isNotEmpty || _argumentContext != null);

  /// Whether there are active function suggestions to navigate.
  bool get hasSuggestions => !_isDismissed && _suggestions.isNotEmpty;

  /// Whether argument assistance is active and should be displayed.
  bool get hasArgumentContext => !_isDismissed && _argumentContext != null;

  /// Current list of matching function suggestions.
  List<FormulaFunctionMetadata> get suggestions => _suggestions;

  /// The active argument assistance context, if available.
  FormulaArgumentContext? get argumentContext => _argumentContext;

  /// Currently selected index in suggestions (0-based).
  int get selectedIndex => _selectedIndex;

  /// The currently selected suggestion, or null if none.
  FormulaFunctionMetadata? get selectedSuggestion =>
      _suggestions.isEmpty ? null : _suggestions[_selectedIndex];

  /// The underlying service (for external use, e.g. buildInsertionText).
  FormulaAutocompleteService getService() => _service;

  /// Updates suggestions and argument context based on current formula text and cursor position.
  void update(String formulaText, int cursorPosition) {
    if (formulaText.isEmpty || !formulaText.startsWith('=')) {
      _suggestions = [];
      _argumentContext = null;
      _selectedIndex = 0;
      _isDismissed = false;
      notifyListeners();
      return;
    }

    final newSuggestions = _service.getSuggestions(formulaText, cursorPosition);
    final newArgContext = _service.getArgumentContext(
      formulaText,
      cursorPosition,
    );

    _suggestions = newSuggestions;
    _argumentContext = newArgContext;
    _selectedIndex = 0;
    _isDismissed = false;
    notifyListeners();
  }

  /// Move suggestion selection down (wraps around).
  void moveDown() {
    if (_suggestions.isEmpty) return;
    _selectedIndex = (_selectedIndex + 1) % _suggestions.length;
    notifyListeners();
  }

  /// Move suggestion selection up (wraps around).
  void moveUp() {
    if (_suggestions.isEmpty) return;
    _selectedIndex =
        (_selectedIndex - 1 + _suggestions.length) % _suggestions.length;
    notifyListeners();
  }

  /// Close the dropdown completely and reset state.
  void close() {
    _isDismissed = true;
    _suggestions = [];
    _argumentContext = null;
    _selectedIndex = 0;
    notifyListeners();
  }

  /// Closes only the suggestions list (e.g. on Escape), leaving argument context if present.
  void closeSuggestions() {
    if (_suggestions.isNotEmpty) {
      _suggestions = [];
      _selectedIndex = 0;
      notifyListeners();
    } else {
      close();
    }
  }

  /// Accepts the currently selected suggestion, returning the new text and
  /// cursor offset. Returns null if there is no selected suggestion.
  ({String newText, int newCursorOffset})? acceptSelected(
    String currentText,
    int cursorOffset,
  ) {
    final suggestion = selectedSuggestion;
    if (suggestion == null) return null;

    final result = _service.buildInsertionText(
      currentText,
      cursorOffset,
      suggestion.name,
    );
    close();
    return result;
  }
}
