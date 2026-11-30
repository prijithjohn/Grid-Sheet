import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/domain.dart';

/// Interactive modal dialog allowing users to configure distinct conditional formatting rules.
class ConditionalFormatDialog extends StatefulWidget {
  const ConditionalFormatDialog({
    super.key,
    required this.state,
    required this.initialType,
  });

  final WorkbookState state;
  final ConditionalRuleType initialType;

  static Future<void> show(
    BuildContext context, {
    required WorkbookState state,
    required ConditionalRuleType type,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => ConditionalFormatDialog(state: state, initialType: type),
    );
  }

  @override
  State<ConditionalFormatDialog> createState() =>
      _ConditionalFormatDialogState();
}

class _ConditionalFormatDialogState extends State<ConditionalFormatDialog> {
  late ConditionalRuleType _ruleType;
  late final TextEditingController _value1Controller;
  late final TextEditingController _value2Controller;
  String _selectedPreset = 'lightRed';

  @override
  void initState() {
    super.initState();
    _ruleType = widget.initialType;

    // Pick appropriate preset default based on rule type
    switch (_ruleType) {
      case ConditionalRuleType.greaterThan:
      case ConditionalRuleType.duplicateValues:
        _selectedPreset = 'lightRed';
        break;
      case ConditionalRuleType.lessThan:
        _selectedPreset = 'lightGreen';
        break;
      case ConditionalRuleType.between:
      case ConditionalRuleType.equalTo:
        _selectedPreset = 'lightYellow';
        break;
      case ConditionalRuleType.textContains:
        _selectedPreset = 'lightBlue';
        break;
    }

    // Default prefilled value: average or first cell value if numeric
    final activeCell = widget.state.activeWorksheet.getCell(
      widget.state.selection.primaryCell,
    );
    String defaultVal = '30';
    if (activeCell != null && activeCell.formattedText.isNotEmpty) {
      defaultVal = activeCell.formattedText;
    }

    _value1Controller = TextEditingController(text: defaultVal);
    _value2Controller = TextEditingController(text: '50');
  }

  @override
  void dispose() {
    _value1Controller.dispose();
    _value2Controller.dispose();
    super.dispose();
  }

  ConditionalStyle _getStyleFromPreset(String presetKey) {
    switch (presetKey) {
      case 'lightGreen':
        return ConditionalStyle.lightGreen;
      case 'lightYellow':
        return ConditionalStyle.lightYellow;
      case 'lightBlue':
        return ConditionalStyle.lightBlue;
      case 'redText':
        return ConditionalStyle.redText;
      case 'lightRed':
      default:
        return ConditionalStyle.lightRed;
    }
  }

  String _getDialogTitle() {
    switch (_ruleType) {
      case ConditionalRuleType.greaterThan:
        return 'Greater Than';
      case ConditionalRuleType.lessThan:
        return 'Less Than';
      case ConditionalRuleType.between:
        return 'Between';
      case ConditionalRuleType.equalTo:
        return 'Equal To';
      case ConditionalRuleType.textContains:
        return 'Text That Contains';
      case ConditionalRuleType.duplicateValues:
        return 'Duplicate Values';
    }
  }

  String _getPromptText() {
    final rangeStr = widget.state.selection.activeRange.toA1();
    switch (_ruleType) {
      case ConditionalRuleType.greaterThan:
        return 'Format cells in $rangeStr that are GREATER THAN:';
      case ConditionalRuleType.lessThan:
        return 'Format cells in $rangeStr that are LESS THAN:';
      case ConditionalRuleType.between:
        return 'Format cells in $rangeStr that are BETWEEN:';
      case ConditionalRuleType.equalTo:
        return 'Format cells in $rangeStr that are EQUAL TO:';
      case ConditionalRuleType.textContains:
        return 'Format cells in $rangeStr that CONTAIN THE TEXT:';
      case ConditionalRuleType.duplicateValues:
        return 'Format cells in $rangeStr with duplicate values:';
    }
  }

  void _applyRule() {
    final range = widget.state.selection.activeRange;
    final style = _getStyleFromPreset(_selectedPreset);

    final rule = ConditionalFormatRule(
      id: 'cf_${DateTime.now().microsecondsSinceEpoch}',
      range: range,
      type: _ruleType,
      value1: _value1Controller.text.trim(),
      value2: _ruleType == ConditionalRuleType.between
          ? _value2Controller.text.trim()
          : null,
      style: style,
    );

    widget.state.addConditionalRule(rule);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final style = _getStyleFromPreset(_selectedPreset);

    return Dialog(
      backgroundColor: AppColors.canvasWhite,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: const BorderSide(color: AppColors.neutralBorder, width: 1),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Title
              Text(
                _getDialogTitle(),
                style: const TextStyle(
                  fontFamily: AppTypography.uiFontFamily,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 14),

              // Description
              Text(
                _getPromptText(),
                style: const TextStyle(
                  fontFamily: AppTypography.uiFontFamily,
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),

              // Value inputs
              if (_ruleType != ConditionalRuleType.duplicateValues) ...[
                if (_ruleType == ConditionalRuleType.between) ...[
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _value1Controller,
                          decoration: const InputDecoration(
                            isDense: true,
                            labelText: 'Start Value',
                            border: OutlineInputBorder(),
                          ),
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          'and',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _value2Controller,
                          decoration: const InputDecoration(
                            isDense: true,
                            labelText: 'End Value',
                            border: OutlineInputBorder(),
                          ),
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  TextField(
                    controller: _value1Controller,
                    decoration: InputDecoration(
                      isDense: true,
                      labelText: _ruleType == ConditionalRuleType.textContains
                          ? 'Text to search'
                          : 'Value',
                      border: const OutlineInputBorder(),
                    ),
                    style: const TextStyle(fontSize: 13),
                  ),
                ],
                const SizedBox(height: 16),
              ],

              // Format selector
              const Text(
                'with format:',
                style: TextStyle(
                  fontFamily: AppTypography.uiFontFamily,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.neutralBorder),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    value: _selectedPreset,
                    items: const [
                      DropdownMenuItem(
                        value: 'lightRed',
                        child: Text('Light Red Fill with Dark Red Text'),
                      ),
                      DropdownMenuItem(
                        value: 'lightGreen',
                        child: Text('Light Green Fill with Dark Green Text'),
                      ),
                      DropdownMenuItem(
                        value: 'lightYellow',
                        child: Text('Light Yellow Fill with Dark Yellow Text'),
                      ),
                      DropdownMenuItem(
                        value: 'lightBlue',
                        child: Text('Light Blue Fill with Dark Blue Text'),
                      ),
                      DropdownMenuItem(
                        value: 'redText',
                        child: Text('Red Text Only'),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _selectedPreset = val);
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Live preview box
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 14,
                ),
                decoration: BoxDecoration(
                  color: style.fillColor != null
                      ? Color(style.fillColor!)
                      : AppColors.recessedChrome,
                  border: Border.all(color: AppColors.neutralBorder),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Center(
                  child: Text(
                    'Preview: 123.45 Sample Text',
                    style: TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 13,
                      fontWeight: (style.isBold ?? false)
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: style.textColor != null
                          ? Color(style.textColor!)
                          : AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Actions
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                    ),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    onPressed: _applyRule,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('OK'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
