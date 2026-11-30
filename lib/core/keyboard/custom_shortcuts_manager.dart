import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'desktop_shortcuts.dart';

/// Information regarding a keyboard shortcut assignment conflict.
class ShortcutConflict {
  const ShortcutConflict({
    required this.conflictingCommandId,
    required this.conflictingCommandName,
  });

  final String conflictingCommandId;
  final String conflictingCommandName;
}

/// A configurable spreadsheet command with its default and custom keybindings.
class ShortcutCommandDefinition {
  ShortcutCommandDefinition({
    required this.id,
    required this.name,
    required this.category,
    required this.defaultActivator,
    required this.intentBuilder,
    this.customActivator,
  });

  final String id;
  final String name;
  final String category;
  final SingleActivator defaultActivator;
  final Intent Function() intentBuilder;
  SingleActivator? customActivator;

  SingleActivator get activeActivator => customActivator ?? defaultActivator;
  bool get isCustomized => customActivator != null;

  /// Returns human-readable label such as "Ctrl + Shift + Z".
  static String formatActivator(SingleActivator act) {
    final parts = <String>[];
    if (act.control) parts.add('Ctrl');
    if (act.alt) parts.add('Alt');
    if (act.shift) parts.add('Shift');
    if (act.meta) parts.add('Cmd');

    var keyName = act.trigger.keyLabel.isNotEmpty
        ? act.trigger.keyLabel.toUpperCase()
        : act.trigger.debugName ?? 'KEY';
    if (keyName.isEmpty || keyName == ' ') keyName = 'Space';
    parts.add(keyName);
    return parts.join(' + ');
  }

  String get activeDisplay => formatActivator(activeActivator);
  String get defaultDisplay => formatActivator(defaultActivator);
}

/// Dynamic manager for spreadsheet keyboard shortcuts, conflict detection,
/// and reactive runtime binding.
class CustomShortcutsManager extends ChangeNotifier {
  CustomShortcutsManager({
    List<ShortcutCommandDefinition>? initialDefinitions,
  }) {
    if (initialDefinitions != null) {
      _commands.addAll(initialDefinitions);
    } else {
      _registerDefaultCommands();
    }
  }

  static final CustomShortcutsManager instance = CustomShortcutsManager();

  final List<ShortcutCommandDefinition> _commands = [];

  List<ShortcutCommandDefinition> get commands => List.unmodifiable(_commands);

  void _registerDefaultCommands() {
    _commands.addAll([
      // Clipboard
      ShortcutCommandDefinition(
        id: 'copy',
        name: 'Copy',
        category: 'Clipboard',
        defaultActivator: const SingleActivator(
          LogicalKeyboardKey.keyC,
          control: true,
        ),
        intentBuilder: () => const CopyIntent(),
      ),
      ShortcutCommandDefinition(
        id: 'cut',
        name: 'Cut',
        category: 'Clipboard',
        defaultActivator: const SingleActivator(
          LogicalKeyboardKey.keyX,
          control: true,
        ),
        intentBuilder: () => const CutIntent(),
      ),
      ShortcutCommandDefinition(
        id: 'paste',
        name: 'Paste',
        category: 'Clipboard',
        defaultActivator: const SingleActivator(
          LogicalKeyboardKey.keyV,
          control: true,
        ),
        intentBuilder: () => const PasteIntent(),
      ),
      ShortcutCommandDefinition(
        id: 'paste_special',
        name: 'Paste Special',
        category: 'Clipboard',
        defaultActivator: const SingleActivator(
          LogicalKeyboardKey.keyV,
          control: true,
          alt: true,
        ),
        intentBuilder: () => const PasteSpecialIntent(),
      ),

      // Formatting
      ShortcutCommandDefinition(
        id: 'bold',
        name: 'Toggle Bold',
        category: 'Formatting',
        defaultActivator: const SingleActivator(
          LogicalKeyboardKey.keyB,
          control: true,
        ),
        intentBuilder: () => const ToggleBoldIntent(),
      ),
      ShortcutCommandDefinition(
        id: 'italic',
        name: 'Toggle Italic',
        category: 'Formatting',
        defaultActivator: const SingleActivator(
          LogicalKeyboardKey.keyI,
          control: true,
        ),
        intentBuilder: () => const ToggleItalicIntent(),
      ),
      ShortcutCommandDefinition(
        id: 'underline',
        name: 'Toggle Underline',
        category: 'Formatting',
        defaultActivator: const SingleActivator(
          LogicalKeyboardKey.keyU,
          control: true,
        ),
        intentBuilder: () => const ToggleUnderlineIntent(),
      ),

      // Editing & Selection
      ShortcutCommandDefinition(
        id: 'undo',
        name: 'Undo',
        category: 'Editing',
        defaultActivator: const SingleActivator(
          LogicalKeyboardKey.keyZ,
          control: true,
        ),
        intentBuilder: () => const UndoIntent(),
      ),
      ShortcutCommandDefinition(
        id: 'redo',
        name: 'Redo',
        category: 'Editing',
        defaultActivator: const SingleActivator(
          LogicalKeyboardKey.keyY,
          control: true,
        ),
        intentBuilder: () => const RedoIntent(),
      ),
      ShortcutCommandDefinition(
        id: 'select_all',
        name: 'Select All',
        category: 'Editing',
        defaultActivator: const SingleActivator(
          LogicalKeyboardKey.keyA,
          control: true,
        ),
        intentBuilder: () => const SelectAllIntent(),
      ),
      ShortcutCommandDefinition(
        id: 'start_edit',
        name: 'Edit Active Cell',
        category: 'Editing',
        defaultActivator: const SingleActivator(LogicalKeyboardKey.f2),
        intentBuilder: () => const StartEditIntent(),
      ),

      // Workflows & Data Tools
      ShortcutCommandDefinition(
        id: 'find',
        name: 'Find',
        category: 'Data Tools',
        defaultActivator: const SingleActivator(
          LogicalKeyboardKey.keyF,
          control: true,
        ),
        intentBuilder: () => const FindIntent(),
      ),
      ShortcutCommandDefinition(
        id: 'replace',
        name: 'Replace',
        category: 'Data Tools',
        defaultActivator: const SingleActivator(
          LogicalKeyboardKey.keyH,
          control: true,
        ),
        intentBuilder: () => const ReplaceIntent(),
      ),
      ShortcutCommandDefinition(
        id: 'flash_fill',
        name: 'Flash Fill',
        category: 'Data Tools',
        defaultActivator: const SingleActivator(
          LogicalKeyboardKey.keyE,
          control: true,
        ),
        intentBuilder: () => const FlashFillIntent(),
      ),
      ShortcutCommandDefinition(
        id: 'fill_down',
        name: 'Fill Down',
        category: 'Data Tools',
        defaultActivator: const SingleActivator(
          LogicalKeyboardKey.keyD,
          control: true,
        ),
        intentBuilder: () => const FillDownIntent(),
      ),
      ShortcutCommandDefinition(
        id: 'fill_right',
        name: 'Fill Right',
        category: 'Data Tools',
        defaultActivator: const SingleActivator(
          LogicalKeyboardKey.keyR,
          control: true,
        ),
        intentBuilder: () => const FillRightIntent(),
      ),
      ShortcutCommandDefinition(
        id: 'insert_hyperlink',
        name: 'Insert Hyperlink',
        category: 'Data Tools',
        defaultActivator: const SingleActivator(
          LogicalKeyboardKey.keyK,
          control: true,
        ),
        intentBuilder: () => const InsertHyperlinkIntent(),
      ),
      ShortcutCommandDefinition(
        id: 'insert_note',
        name: 'Insert Cell Note',
        category: 'Data Tools',
        defaultActivator: const SingleActivator(
          LogicalKeyboardKey.f2,
          shift: true,
        ),
        intentBuilder: () => const InsertNoteIntent(),
      ),

      // File
      ShortcutCommandDefinition(
        id: 'save',
        name: 'Save',
        category: 'File',
        defaultActivator: const SingleActivator(
          LogicalKeyboardKey.keyS,
          control: true,
        ),
        intentBuilder: () => const SaveIntent(),
      ),
      ShortcutCommandDefinition(
        id: 'save_as',
        name: 'Save As',
        category: 'File',
        defaultActivator: const SingleActivator(
          LogicalKeyboardKey.keyS,
          control: true,
          shift: true,
        ),
        intentBuilder: () => const SaveAsIntent(),
      ),
      ShortcutCommandDefinition(
        id: 'open',
        name: 'Open',
        category: 'File',
        defaultActivator: const SingleActivator(
          LogicalKeyboardKey.keyO,
          control: true,
        ),
        intentBuilder: () => const OpenIntent(),
      ),
      ShortcutCommandDefinition(
        id: 'new',
        name: 'New Workbook',
        category: 'File',
        defaultActivator: const SingleActivator(
          LogicalKeyboardKey.keyN,
          control: true,
        ),
        intentBuilder: () => const NewWorkbookIntent(),
      ),
    ]);
  }

  /// Checks if [activator] is currently bound to another command other than [commandId].
  ShortcutConflict? checkConflict(String commandId, SingleActivator activator) {
    for (final cmd in _commands) {
      if (cmd.id == commandId) continue;
      if (_areActivatorsEqual(cmd.activeActivator, activator)) {
        return ShortcutConflict(
          conflictingCommandId: cmd.id,
          conflictingCommandName: cmd.name,
        );
      }
    }
    return null;
  }

  /// Updates the keybinding for [commandId]. Returns null if successful, or [ShortcutConflict] if a duplicate exists.
  ShortcutConflict? updateShortcut(
    String commandId,
    SingleActivator newActivator, {
    bool force = false,
  }) {
    final conflict = checkConflict(commandId, newActivator);
    if (conflict != null && !force) {
      return conflict;
    }

    final index = _commands.indexWhere((c) => c.id == commandId);
    if (index != -1) {
      _commands[index].customActivator = newActivator;
      notifyListeners();
    }
    return null;
  }

  /// Resets a specific command back to its factory default shortcut.
  void resetToDefault(String commandId) {
    final index = _commands.indexWhere((c) => c.id == commandId);
    if (index != -1) {
      _commands[index].customActivator = null;
      notifyListeners();
    }
  }

  /// Resets all shortcuts back to factory defaults.
  void resetAllToDefaults() {
    for (final cmd in _commands) {
      cmd.customActivator = null;
    }
    notifyListeners();
  }

  /// Helper verifying identical keyboard modifier and trigger keys.
  static bool _areActivatorsEqual(SingleActivator a, SingleActivator b) {
    return a.trigger == b.trigger &&
        a.control == b.control &&
        a.alt == b.alt &&
        a.shift == b.shift &&
        a.meta == b.meta;
  }

  /// Builds the complete [ShortcutActivator -> Intent] map for Flutter's [Shortcuts] widget.
  Map<ShortcutActivator, Intent> buildShortcutsMap() {
    final map = <ShortcutActivator, Intent>{
      // Fixed non-customizable navigation and editor keys
      const SingleActivator(LogicalKeyboardKey.delete):
          const ClearSelectionIntent(),
      const SingleActivator(LogicalKeyboardKey.backspace):
          const ClearSelectionIntent(),
      const SingleActivator(LogicalKeyboardKey.escape): const EscapeIntent(),
      const SingleActivator(LogicalKeyboardKey.f3, shift: true):
          const InsertFunctionIntent(),
      const SingleActivator(
        LogicalKeyboardKey.keyZ,
        control: true,
        shift: true,
      ): const RedoIntent(),

      // Cursor Navigation
      const SingleActivator(LogicalKeyboardKey.arrowUp): const MoveCursorIntent(
        rowDelta: -1,
        colDelta: 0,
      ),
      const SingleActivator(LogicalKeyboardKey.arrowDown):
          const MoveCursorIntent(rowDelta: 1, colDelta: 0),
      const SingleActivator(LogicalKeyboardKey.arrowLeft):
          const MoveCursorIntent(rowDelta: 0, colDelta: -1),
      const SingleActivator(LogicalKeyboardKey.arrowRight):
          const MoveCursorIntent(rowDelta: 0, colDelta: 1),
      const SingleActivator(LogicalKeyboardKey.tab): const MoveCursorIntent(
        rowDelta: 0,
        colDelta: 1,
      ),
      const SingleActivator(LogicalKeyboardKey.tab, shift: true):
          const MoveCursorIntent(rowDelta: 0, colDelta: -1),
      const SingleActivator(LogicalKeyboardKey.enter): const MoveCursorIntent(
        rowDelta: 1,
        colDelta: 0,
      ),
      const SingleActivator(LogicalKeyboardKey.enter, shift: true):
          const MoveCursorIntent(rowDelta: -1, colDelta: 0),
      const SingleActivator(LogicalKeyboardKey.pageUp): const MoveCursorIntent(
        rowDelta: -25,
        colDelta: 0,
      ),
      const SingleActivator(LogicalKeyboardKey.pageDown):
          const MoveCursorIntent(rowDelta: 25, colDelta: 0),
      const SingleActivator(LogicalKeyboardKey.pageUp, shift: true):
          const ExtendSelectionIntent(rowDelta: -25, colDelta: 0),
      const SingleActivator(LogicalKeyboardKey.pageDown, shift: true):
          const ExtendSelectionIntent(rowDelta: 25, colDelta: 0),
      const SingleActivator(LogicalKeyboardKey.home): const HomeIntent(),
      const SingleActivator(LogicalKeyboardKey.home, control: true):
          const HomeIntent(toStartOfSheet: true),
      const SingleActivator(LogicalKeyboardKey.end): const EndIntent(),
      const SingleActivator(LogicalKeyboardKey.end, control: true):
          const EndIntent(toEndOfSheet: true),

      // Selection Extension
      const SingleActivator(LogicalKeyboardKey.arrowUp, shift: true):
          const ExtendSelectionIntent(rowDelta: -1, colDelta: 0),
      const SingleActivator(LogicalKeyboardKey.arrowDown, shift: true):
          const ExtendSelectionIntent(rowDelta: 1, colDelta: 0),
      const SingleActivator(LogicalKeyboardKey.arrowLeft, shift: true):
          const ExtendSelectionIntent(rowDelta: 0, colDelta: -1),
      const SingleActivator(LogicalKeyboardKey.arrowRight, shift: true):
          const ExtendSelectionIntent(rowDelta: 0, colDelta: 1),
    };

    // Add user/default configurable commands
    for (final cmd in _commands) {
      map[cmd.activeActivator] = cmd.intentBuilder();
    }

    return map;
  }
}
