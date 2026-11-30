import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/persistence/recent_functions_service.dart';
import '../../../domain/domain.dart';
import '../../formula/dialogs/function_assistant_dialog.dart';

/// Interactive formula bar with Name Box, fx assistant, and formula editor.
class FormulaBar extends StatefulWidget {
  const FormulaBar({
    super.key,
    required this.state,
    this.recentFunctionService,
  });

  final WorkbookState state;
  final RecentFunctionsService? recentFunctionService;

  @override
  State<FormulaBar> createState() => _FormulaBarState();
}

class _FormulaBarState extends State<FormulaBar> {
  late final TextEditingController _formulaController;
  late final TextEditingController _nameBoxController;
  final FocusNode _formulaFocusNode = FocusNode();
  final FocusNode _nameBoxFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();

    final initialText = widget.state.editingText;
    final initialOffset = widget.state.isEditing
        ? widget.state.cursorOffset?.clamp(0, initialText.length).toInt() ??
              initialText.length
        : initialText.length;
    _formulaController = TextEditingController.fromValue(
      TextEditingValue(
        text: initialText,
        selection: TextSelection.collapsed(offset: initialOffset),
      ),
    );
    _formulaController.addListener(() {
      if (widget.state.isEditing) {
        final offset = _formulaController.selection.baseOffset;
        if (offset >= 0) {
          widget.state.updateCursorOffset(offset);
        }
      }
    });

    _nameBoxController = TextEditingController(
      text: widget.state.activeCellAddress,
    );
    widget.state.addListener(_onStateChange);

    // Set up focus node keyboard handler for autocomplete navigation.
    _formulaFocusNode.onKeyEvent = _handleFormulaKeyEvent;
  }

  KeyEventResult _handleFormulaKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    final autocomplete = widget.state.autocompleteController;
    if (autocomplete.hasSuggestions) {
      if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
        autocomplete.moveDown();
        return KeyEventResult.handled;
      } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
        autocomplete.moveUp();
        return KeyEventResult.handled;
      } else if (event.logicalKey == LogicalKeyboardKey.enter ||
          event.logicalKey == LogicalKeyboardKey.tab) {
        _acceptSuggestion();
        return KeyEventResult.handled;
      } else if (event.logicalKey == LogicalKeyboardKey.escape) {
        autocomplete.close();
        return KeyEventResult.handled;
      }
    } else if (event.logicalKey == LogicalKeyboardKey.escape &&
        autocomplete.isOpen) {
      autocomplete.close();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _acceptSuggestion() {
    final text = _formulaController.text;
    final offset = _formulaController.selection.baseOffset;
    final result = widget.state.autocompleteController.acceptSelected(
      text,
      offset < 0 ? text.length : offset,
    );
    if (result == null) return;

    _formulaController.value = TextEditingValue(
      text: result.newText,
      selection: TextSelection.collapsed(offset: result.newCursorOffset),
    );
    widget.state.updateEditingText(result.newText);
    widget.state.updateCursorOffset(result.newCursorOffset);
  }

  void _onStateChange() {
    if (!mounted) return;
    _syncFormulaController();
    if (!_nameBoxFocusNode.hasFocus) {
      if (_nameBoxController.text != widget.state.activeCellAddress) {
        _nameBoxController.text = widget.state.activeCellAddress;
      }
    }
    setState(() {});
  }

  void _syncFormulaController() {
    final text = widget.state.editingText;
    if (_formulaController.text == text) return;
    final offset = widget.state.isEditing
        ? widget.state.cursorOffset?.clamp(0, text.length).toInt() ??
              text.length
        : text.length;
    _formulaController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    );
  }

  @override
  void didUpdateWidget(covariant FormulaBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      oldWidget.state.removeListener(_onStateChange);
      widget.state.addListener(_onStateChange);
    }
    _syncFormulaController();
    if (!_nameBoxFocusNode.hasFocus) {
      _nameBoxController.text = widget.state.activeCellAddress;
    }
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChange);
    _formulaController.dispose();
    _nameBoxController.dispose();
    _formulaFocusNode.dispose();
    _nameBoxFocusNode.dispose();
    super.dispose();
  }

  void _commitFormula() {
    widget.state.commitEdit();
    _formulaFocusNode.unfocus();
  }

  void _cancelFormula() {
    widget.state.cancelEdit();
    _formulaController.text = widget.state.activeCellInput;
    _formulaFocusNode.unfocus();
  }

  void _handleNameBoxSubmit(String value) {
    try {
      final coord = CellCoordinate.fromA1(value.trim());
      widget.state.selectCell(coord);
    } catch (_) {
      _nameBoxController.text = widget.state.activeCellAddress;
    }
    _nameBoxFocusNode.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: AppDimensions.formulaBarHeight,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: const BoxDecoration(
        color: AppColors.canvasWhite,
        border: Border(
          bottom: BorderSide(color: AppColors.neutralBorder, width: 1),
        ),
      ),
      child: Row(
        children: [
          // Name Box (Coordinate indicator / Jump to cell)
          Container(
            width: 76,
            height: 22,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: AppColors.recessedChrome,
              border: Border.all(color: AppColors.neutralBorder, width: 0.5),
              borderRadius: BorderRadius.circular(2),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _nameBoxController,
                    focusNode: _nameBoxFocusNode,
                    textAlign: TextAlign.center,
                    style: AppTypography.nameBox,
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                    ),
                    onSubmitted: _handleNameBoxSubmit,
                  ),
                ),
                const Icon(
                  Icons.arrow_drop_down,
                  size: 14,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),

          // Cancel Edit (X) and Commit Edit (Checkmark)
          if (widget.state.isEditing) ...[
            InkWell(
              onTap: _cancelFormula,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Icon(Icons.close, size: 14, color: AppColors.errorRed),
              ),
            ),
            InkWell(
              onTap: _commitFormula,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Icon(
                  Icons.check,
                  size: 14,
                  color: AppColors.primaryContainer,
                ),
              ),
            ),
          ],

          // fx Helper Button
          Tooltip(
            message: 'Insert a supported formula function',
            child: InkWell(
              key: const Key('formula_bar_function_assistant'),
              onTap: () => FunctionLibraryWorkflow.showAndInsert(
                context,
                state: widget.state,
                recentFunctions:
                    widget.recentFunctionService ??
                    RecentFunctionsService.shared,
              ),
              child: Container(
                width: AppDimensions.fxButtonWidth,
                alignment: Alignment.center,
                child: const Text(
                  'fx',
                  style: TextStyle(
                    fontFamily: AppTypography.uiFontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    fontStyle: FontStyle.italic,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),

          // Vertical Separator
          Container(height: 16, width: 1, color: AppColors.neutralBorder),
          const SizedBox(width: 6),

          // Formula Input Field
          Expanded(
            child: Container(
              height: 22,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.centerLeft,
              child: TextField(
                key: const Key('formula_bar_input'),
                controller: _formulaController,
                focusNode: _formulaFocusNode,
                style: AppTypography.formulaInput,
                decoration: const InputDecoration(
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(vertical: 2),
                  border: InputBorder.none,
                  hintText: 'Enter a value or =formula',
                  hintStyle: TextStyle(
                    fontFamily: AppTypography.uiFontFamily,
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
                onChanged: (text) {
                  final offset = _formulaController.selection.baseOffset >= 0
                      ? _formulaController.selection.baseOffset
                      : text.length;
                  widget.state.updateEditingText(text, offset);
                },
                onSubmitted: (_) => _commitFormula(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
