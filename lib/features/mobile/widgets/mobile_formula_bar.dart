import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../formula/dialogs/function_assistant_dialog.dart';

/// Compact, touch-first mobile formula bar with expandable multiline editing
/// and a formula shortcut assistance toolbar.
class MobileFormulaBar extends StatefulWidget {
  const MobileFormulaBar({super.key, required this.state});

  final WorkbookState state;

  @override
  State<MobileFormulaBar> createState() => _MobileFormulaBarState();
}

class _MobileFormulaBarState extends State<MobileFormulaBar> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();
  bool _isExpanded = false;

  @override
  void initState() {
    super.initState();
    final initialText = widget.state.editingText;
    final initialOffset = widget.state.isEditing
        ? (widget.state.cursorOffset?.clamp(0, initialText.length) ??
              initialText.length)
        : initialText.length;

    _controller = TextEditingController.fromValue(
      TextEditingValue(
        text: initialText,
        selection: TextSelection.collapsed(offset: initialOffset),
      ),
    );

    _controller.addListener(_onControllerChange);
    widget.state.addListener(_onStateChange);
  }

  void _onControllerChange() {
    if (widget.state.isEditing) {
      final offset = _controller.selection.baseOffset;
      if (offset >= 0) {
        widget.state.updateCursorOffset(offset);
      }
    }
  }

  void _onStateChange() {
    final newText = widget.state.editingText;
    if (_controller.text != newText) {
      final newOffset =
          widget.state.cursorOffset?.clamp(0, newText.length) ?? newText.length;
      _controller.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: newOffset),
      );
    }

    if (widget.state.isEditing && !_focusNode.hasFocus) {
      _focusNode.requestFocus();
    } else if (!widget.state.isEditing && _focusNode.hasFocus) {
      _focusNode.unfocus();
    }
    setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChange);
    widget.state.removeListener(_onStateChange);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _commit() {
    widget.state.commitEdit();
    _focusNode.unfocus();
  }

  void _cancel() {
    widget.state.cancelEdit();
    _focusNode.unfocus();
  }

  void _insertAtCursor(String textToInsert) {
    if (!widget.state.isEditing) {
      widget.state.startEditing();
    }
    final text = _controller.text;
    final selection = _controller.selection;
    final start = selection.baseOffset >= 0
        ? selection.baseOffset
        : text.length;
    final end = selection.extentOffset >= 0
        ? selection.extentOffset
        : text.length;

    final newText = text.replaceRange(
      start < end ? start : end,
      start < end ? end : start,
      textToInsert,
    );
    final newCursor = (start < end ? start : end) + textToInsert.length;

    widget.state.updateEditingText(newText, newCursor);
    _controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: newCursor),
    );
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.state.isEditing;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.canvasWhite,
        border: Border(
          bottom: BorderSide(color: AppColors.neutralBorder, width: 1),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Main Bar Row
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Cell Coordinate Badge (e.g. A1)
                InkWell(
                  onTap: () {
                    if (!isEditing) widget.state.startEditing();
                    _focusNode.requestFocus();
                  },
                  borderRadius: BorderRadius.circular(4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.recessedChrome,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: AppColors.neutralBorder,
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      widget.state.activeCellAddress,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryContainer,
                        fontFamily: 'JetBrains Mono',
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),

                // fx symbol
                const Text(
                  'fx',
                  style: TextStyle(
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(width: 8),

                // Editable or Tap-to-edit Formula Text Field
                Expanded(
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    maxLines: _isExpanded ? 3 : 1,
                    minLines: 1,
                    style: const TextStyle(
                      fontSize: 13,
                      fontFamily: 'JetBrains Mono',
                      color: AppColors.textPrimary,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      hintText: 'Enter text or =formula',
                      hintStyle: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                      fillColor: isEditing
                          ? Colors.white
                          : AppColors.recessedChrome,
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(4),
                        borderSide: BorderSide(
                          color: isEditing
                              ? AppColors.primaryContainer
                              : AppColors.neutralBorder,
                          width: 1,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(4),
                        borderSide: const BorderSide(
                          color: AppColors.primaryContainer,
                          width: 1.5,
                        ),
                      ),
                    ),
                    onTap: () {
                      if (!isEditing) {
                        widget.state.startEditing();
                      }
                    },
                    onChanged: (val) {
                      if (!widget.state.isEditing) {
                        widget.state.startEditing();
                      }
                      widget.state.updateEditingText(
                        val,
                        _controller.selection.baseOffset,
                      );
                    },
                    onSubmitted: (_) => _commit(),
                  ),
                ),

                // Expand / Collapse toggle button
                IconButton(
                  icon: Icon(
                    _isExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                  tooltip: _isExpanded ? 'Collapse' : 'Expand multiline',
                  padding: const EdgeInsets.all(4),
                  constraints: const BoxConstraints(
                    minWidth: 26,
                    minHeight: 26,
                  ),
                  onPressed: () => setState(() => _isExpanded = !_isExpanded),
                ),

                // Editing confirmation buttons: Cancel (X) & Commit (✓)
                if (isEditing) ...[
                  IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppColors.errorRed,
                    ),
                    tooltip: 'Cancel edit',
                    padding: const EdgeInsets.all(4),
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    onPressed: _cancel,
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: AppColors.primaryContainer,
                    ),
                    tooltip: 'Commit edit',
                    padding: const EdgeInsets.all(4),
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    onPressed: _commit,
                  ),
                ],
              ],
            ),
          ),

          // Formula Assistance Shortcut Toolbar (visible when editing or expanded)
          if (isEditing || _isExpanded)
            Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              color: const Color(0xFFF3F4F6),
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _ShortcutChip(label: '=', onTap: () => _insertAtCursor('=')),
                  _ShortcutChip(label: '+', onTap: () => _insertAtCursor('+')),
                  _ShortcutChip(label: '-', onTap: () => _insertAtCursor('-')),
                  _ShortcutChip(label: '*', onTap: () => _insertAtCursor('*')),
                  _ShortcutChip(label: '/', onTap: () => _insertAtCursor('/')),
                  _ShortcutChip(label: '(', onTap: () => _insertAtCursor('(')),
                  _ShortcutChip(label: ')', onTap: () => _insertAtCursor(')')),
                  _ShortcutChip(label: ':', onTap: () => _insertAtCursor(':')),
                  _ShortcutChip(label: ',', onTap: () => _insertAtCursor(', ')),
                  _ShortcutChip(
                    label: '\$',
                    onTap: () => _insertAtCursor('\$'),
                  ),
                  _ShortcutChip(
                    label: 'SUM',
                    onTap: () => _insertAtCursor('SUM('),
                    isPrimary: true,
                  ),
                  _ShortcutChip(
                    label: 'IF',
                    onTap: () => _insertAtCursor('IF('),
                    isPrimary: true,
                  ),
                  _ShortcutChip(
                    label: 'AVERAGE',
                    onTap: () => _insertAtCursor('AVERAGE('),
                  ),
                  _ShortcutChip(
                    label: 'COUNT',
                    onTap: () => _insertAtCursor('COUNT('),
                  ),
                  _ShortcutChip(
                    label: 'VLOOKUP',
                    onTap: () => _insertAtCursor('VLOOKUP('),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 3,
                      vertical: 3,
                    ),
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 0,
                        ),
                        side: const BorderSide(
                          color: AppColors.primaryContainer,
                          width: 0.8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      icon: const Icon(
                        Icons.functions,
                        size: 13,
                        color: AppColors.primaryContainer,
                      ),
                      label: const Text(
                        'fx',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryContainer,
                        ),
                      ),
                      onPressed: () => FunctionAssistantDialog.show(
                        context,
                        state: widget.state,
                        recentFunctions: const [],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ShortcutChip extends StatelessWidget {
  const _ShortcutChip({
    required this.label,
    required this.onTap,
    this.isPrimary = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2.5, vertical: 3.5),
      child: Material(
        color: isPrimary ? const Color(0xFFE2F0D9) : Colors.white,
        borderRadius: BorderRadius.circular(3),
        elevation: 0.5,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(3),
          child: Container(
            constraints: const BoxConstraints(minWidth: 26),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(3),
              border: Border.all(
                color: isPrimary
                    ? AppColors.primaryContainer
                    : AppColors.neutralBorder,
                width: 0.5,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontFamily: 'JetBrains Mono',
                fontWeight: isPrimary ? FontWeight.bold : FontWeight.w500,
                color: isPrimary
                    ? AppColors.primaryContainer
                    : AppColors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
