import 'package:flutter/material.dart';

import '../../app/state/workbook_state.dart';
import '../../domain/domain.dart';
import '../../features/hyperlink/dialogs/hyperlink_dialog.dart';
import '../../features/notes/dialogs/cell_note_dialog.dart';
import '../../data/persistence/recent_functions_service.dart';
import '../../features/formula/dialogs/function_assistant_dialog.dart';
import 'custom_shortcuts_manager.dart';

// Intents
class UndoIntent extends Intent {
  const UndoIntent();
}

class InsertHyperlinkIntent extends Intent {
  const InsertHyperlinkIntent();
}

class InsertNoteIntent extends Intent {
  const InsertNoteIntent();
}

class RedoIntent extends Intent {
  const RedoIntent();
}

class ClearSelectionIntent extends Intent {
  const ClearSelectionIntent();
}

class EscapeIntent extends Intent {
  const EscapeIntent();
}

class SelectAllIntent extends Intent {
  const SelectAllIntent();
}

class HomeIntent extends Intent {
  const HomeIntent({this.toStartOfSheet = false});
  final bool toStartOfSheet;
}

class EndIntent extends Intent {
  const EndIntent({this.toEndOfSheet = false});
  final bool toEndOfSheet;
}

class MoveCursorIntent extends Intent {
  const MoveCursorIntent({required this.rowDelta, required this.colDelta});
  final int rowDelta;
  final int colDelta;
}

class ExtendSelectionIntent extends Intent {
  const ExtendSelectionIntent({required this.rowDelta, required this.colDelta});
  final int rowDelta;
  final int colDelta;
}

class ToggleBoldIntent extends Intent {
  const ToggleBoldIntent();
}

class ToggleItalicIntent extends Intent {
  const ToggleItalicIntent();
}

class ToggleUnderlineIntent extends Intent {
  const ToggleUnderlineIntent();
}

class SaveIntent extends Intent {
  const SaveIntent();
}

class SaveAsIntent extends Intent {
  const SaveAsIntent();
}

class OpenIntent extends Intent {
  const OpenIntent();
}

class NewWorkbookIntent extends Intent {
  const NewWorkbookIntent();
}

class CopyIntent extends Intent {
  const CopyIntent();
}

class CutIntent extends Intent {
  const CutIntent();
}

class PasteIntent extends Intent {
  const PasteIntent();
}

class PasteSpecialIntent extends Intent {
  const PasteSpecialIntent();
}

class FindIntent extends Intent {
  const FindIntent();
}

class ReplaceIntent extends Intent {
  const ReplaceIntent();
}

class FillDownIntent extends Intent {
  const FillDownIntent();
}

class FillRightIntent extends Intent {
  const FillRightIntent();
}

class FlashFillIntent extends Intent {
  const FlashFillIntent();
}

class StartEditIntent extends Intent {
  const StartEditIntent();
}

class InsertFunctionIntent extends Intent {
  const InsertFunctionIntent();
}

/// Wraps children with spreadsheet desktop keyboard shortcut listeners.
class DesktopShortcuts extends StatelessWidget {
  const DesktopShortcuts({
    super.key,
    required this.state,
    required this.child,
    this.onSave,
    this.onSaveAs,
    this.onOpen,
    this.onNew,
    this.onCopy,
    this.onCut,
    this.onPaste,
    this.onPasteSpecial,
    this.onFind,
    this.onReplace,
    this.onFillDown,
    this.onFillRight,
    this.onInsertHyperlink,
    this.onInsertNote,
  });

  final WorkbookState state;
  final Widget child;
  final VoidCallback? onSave;
  final VoidCallback? onSaveAs;
  final VoidCallback? onOpen;
  final VoidCallback? onNew;
  final VoidCallback? onCopy;
  final VoidCallback? onCut;
  final VoidCallback? onPaste;
  final VoidCallback? onPasteSpecial;
  final VoidCallback? onFind;
  final VoidCallback? onReplace;
  final VoidCallback? onFillDown;
  final VoidCallback? onFillRight;
  final VoidCallback? onInsertHyperlink;
  final VoidCallback? onInsertNote;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: CustomShortcutsManager.instance,
      builder: (context, _) {
        return Shortcuts(
          shortcuts: CustomShortcutsManager.instance.buildShortcutsMap(),
          child: Actions(
            actions: <Type, Action<Intent>>{
              UndoIntent: CallbackAction<UndoIntent>(
                onInvoke: (_) => state.undo(),
              ),
              RedoIntent: CallbackAction<RedoIntent>(
                onInvoke: (_) => state.redo(),
              ),
              ClearSelectionIntent: CallbackAction<ClearSelectionIntent>(
                onInvoke: (_) {
                  if (state.selectedPictureId != null) {
                    state.deletePicture(state.selectedPictureId!);
                  } else if (state.selectedChartId != null) {
                    state.deleteChart(state.selectedChartId!);
                  } else if (state.selectedShapeId != null) {
                    state.deleteShape(state.selectedShapeId!);
                  } else {
                    state.clearSelection();
                  }
                  return null;
                },
              ),
              EscapeIntent: CallbackAction<EscapeIntent>(
                onInvoke: (_) {
                  if (state.drawingShapeType != null) {
                    state.setDrawingShapeType(null);
                  } else if (state.selectedShapeId != null) {
                    state.selectShape(null);
                  } else if (state.selectedPictureId != null) {
                    state.selectPicture(null);
                  } else if (state.selectedChartId != null) {
                    state.selectChart(null);
                  }
                  return null;
                },
              ),
              SelectAllIntent: CallbackAction<SelectAllIntent>(
                onInvoke: (_) => state.selectAll(),
              ),
              FindIntent: CallbackAction<FindIntent>(
                onInvoke: (_) {
                  onFind?.call();
                  return null;
                },
              ),
              ReplaceIntent: CallbackAction<ReplaceIntent>(
                onInvoke: (_) {
                  onReplace?.call();
                  return null;
                },
              ),
              FillDownIntent: CallbackAction<FillDownIntent>(
                onInvoke: (_) {
                  if (onFillDown != null) {
                    onFillDown!();
                  } else {
                    state.fillDownSelection();
                  }
                  return null;
                },
              ),
              FillRightIntent: CallbackAction<FillRightIntent>(
                onInvoke: (_) {
                  if (onFillRight != null) {
                    onFillRight!();
                  } else {
                    state.fillRightSelection();
                  }
                  return null;
                },
              ),
              FlashFillIntent: CallbackAction<FlashFillIntent>(
                onInvoke: (_) {
                  state.flashFill();
                  return null;
                },
              ),
              StartEditIntent: CallbackAction<StartEditIntent>(
                onInvoke: (_) {
                  state.startEditing();
                  return null;
                },
              ),
              InsertFunctionIntent: CallbackAction<InsertFunctionIntent>(
                onInvoke: (_) {
                  FunctionLibraryWorkflow.showAndInsert(
                    context,
                    state: state,
                    recentFunctions: RecentFunctionsService.shared,
                  );
                  return null;
                },
              ),
              InsertHyperlinkIntent: CallbackAction<InsertHyperlinkIntent>(
                onInvoke: (_) {
                  if (onInsertHyperlink != null) {
                    onInsertHyperlink!();
                  } else {
                    HyperlinkDialog.show(context, state);
                  }
                  return null;
                },
              ),
              InsertNoteIntent: CallbackAction<InsertNoteIntent>(
                onInvoke: (_) {
                  if (onInsertNote != null) {
                    onInsertNote!();
                  } else {
                    CellNoteDialog.show(context, state);
                  }
                  return null;
                },
              ),
              MoveCursorIntent: CallbackAction<MoveCursorIntent>(
                onInvoke: (intent) {
                  if (state.isEditing) {
                    state.commitEdit();
                  }
                  final curr = state.selection.primaryCell;
                  final activeRange = state.selection.activeRange;
                  int baseRow = curr.row;
                  int baseCol = curr.col;
                  if (intent.colDelta > 0) {
                    baseCol = activeRange.rightCol;
                  } else if (intent.colDelta < 0) {
                    baseCol = activeRange.leftCol;
                  }
                  if (intent.rowDelta > 0) {
                    baseRow = activeRange.bottomRow;
                  } else if (intent.rowDelta < 0) {
                    baseRow = activeRange.topRow;
                  }
                  var newRow = (baseRow + intent.rowDelta).clamp(
                    0,
                    CellCoordinate.maxRows - 1,
                  );
                  final newCol = (baseCol + intent.colDelta).clamp(
                    0,
                    CellCoordinate.maxCols - 1,
                  );

                  // Skip hidden rows
                  if (intent.rowDelta != 0) {
                    final sheet = state.activeWorksheet;
                    while (sheet.isRowHidden(newRow) &&
                        newRow > 0 &&
                        newRow < CellCoordinate.maxRows - 1) {
                      newRow += intent.rowDelta > 0 ? 1 : -1;
                    }
                  }

                  state.selectCell(CellCoordinate(newRow, newCol));
                  return null;
                },
              ),
              HomeIntent: CallbackAction<HomeIntent>(
                onInvoke: (intent) {
                  if (state.isEditing) state.commitEdit();
                  final curr = state.selection.primaryCell;
                  if (intent.toStartOfSheet) {
                    state.selectCell(const CellCoordinate(0, 0));
                  } else {
                    state.selectCell(curr.copyWith(col: 0));
                  }
                  return null;
                },
              ),
              EndIntent: CallbackAction<EndIntent>(
                onInvoke: (intent) {
                  if (state.isEditing) state.commitEdit();
                  final curr = state.selection.primaryCell;
                  final sheet = state.activeWorksheet;
                  if (intent.toEndOfSheet) {
                    final targetRow = sheet.maxPopulatedRow;
                    final targetCol = sheet.maxPopulatedCol;
                    state.selectCell(CellCoordinate(targetRow, targetCol));
                  } else {
                    state.selectCell(curr.copyWith(col: sheet.maxPopulatedCol));
                  }
                  return null;
                },
              ),
              ExtendSelectionIntent: CallbackAction<ExtendSelectionIntent>(
                onInvoke: (intent) {
                  final active = state.selection.activeRange.end;
                  var newRow = (active.row + intent.rowDelta).clamp(
                    0,
                    CellCoordinate.maxRows - 1,
                  );
                  final newCol = (active.col + intent.colDelta).clamp(
                    0,
                    CellCoordinate.maxCols - 1,
                  );

                  // Skip hidden rows
                  if (intent.rowDelta != 0) {
                    final sheet = state.activeWorksheet;
                    while (sheet.isRowHidden(newRow) &&
                        newRow > 0 &&
                        newRow < CellCoordinate.maxRows - 1) {
                      newRow += intent.rowDelta > 0 ? 1 : -1;
                    }
                  }

                  state.extendSelection(
                    active.copyWith(row: newRow, col: newCol),
                  );
                  return null;
                },
              ),
              ToggleBoldIntent: CallbackAction<ToggleBoldIntent>(
                onInvoke: (_) {
                  state.applyStyleToSelection(
                    (curr) => curr.copyWith(isBold: !curr.isBold),
                    description: 'Toggle Bold',
                  );
                  return null;
                },
              ),
              ToggleItalicIntent: CallbackAction<ToggleItalicIntent>(
                onInvoke: (_) {
                  state.applyStyleToSelection(
                    (curr) => curr.copyWith(isItalic: !curr.isItalic),
                    description: 'Toggle Italic',
                  );
                  return null;
                },
              ),
              ToggleUnderlineIntent: CallbackAction<ToggleUnderlineIntent>(
                onInvoke: (_) {
                  state.applyStyleToSelection(
                    (curr) => curr.copyWith(isUnderline: !curr.isUnderline),
                    description: 'Toggle Underline',
                  );
                  return null;
                },
              ),
              SaveIntent: CallbackAction<SaveIntent>(
                onInvoke: (_) {
                  onSave?.call();
                  return null;
                },
              ),
              SaveAsIntent: CallbackAction<SaveAsIntent>(
                onInvoke: (_) {
                  onSaveAs?.call();
                  return null;
                },
              ),
              OpenIntent: CallbackAction<OpenIntent>(
                onInvoke: (_) {
                  onOpen?.call();
                  return null;
                },
              ),
              NewWorkbookIntent: CallbackAction<NewWorkbookIntent>(
                onInvoke: (_) {
                  onNew?.call();
                  return null;
                },
              ),
              CopyIntent: CallbackAction<CopyIntent>(
                onInvoke: (_) {
                  onCopy?.call();
                  return null;
                },
              ),
              CutIntent: CallbackAction<CutIntent>(
                onInvoke: (_) {
                  onCut?.call();
                  return null;
                },
              ),
              PasteIntent: CallbackAction<PasteIntent>(
                onInvoke: (_) {
                  onPaste?.call();
                  return null;
                },
              ),
              PasteSpecialIntent: CallbackAction<PasteSpecialIntent>(
                onInvoke: (_) {
                  onPasteSpecial?.call();
                  return null;
                },
              ),
            },
            child: Focus(autofocus: true, child: child),
          ),
        );
      },
    );
  }
}
