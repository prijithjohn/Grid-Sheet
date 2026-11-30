import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/domain.dart';

/// Modal dialog for configuring cell data validation rules.
class DataValidationDialog extends StatefulWidget {
  const DataValidationDialog({
    super.key,
    required this.state,
    required this.targetRange,
    this.existingRule,
  });

  final WorkbookState state;
  final CellRange targetRange;
  final DataValidationRule? existingRule;

  static Future<void> show(BuildContext context, WorkbookState state) {
    final range = state.selection.activeRange;
    final existing = state.getValidationRuleForCell(range.start);

    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => DataValidationDialog(
        state: state,
        targetRange: range,
        existingRule: existing,
      ),
    );
  }

  @override
  State<DataValidationDialog> createState() => _DataValidationDialogState();
}

class _DataValidationDialogState extends State<DataValidationDialog>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  late DataValidationType _selectedType;
  late DataValidationOperator _selectedOperator;
  late TextEditingController _value1Controller;
  late TextEditingController _value2Controller;
  late TextEditingController _listSourceController;
  late bool _allowBlank;

  late DataValidationErrorStyle _errorStyle;
  late TextEditingController _errorTitleController;
  late TextEditingController _errorMessageController;

  String? _validationErrorMessage;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);

    final rule = widget.existingRule;
    if (rule != null) {
      _selectedType = rule.type;
      _selectedOperator = rule.operator ?? DataValidationOperator.between;
      _value1Controller = TextEditingController(text: rule.value1 ?? '');
      _value2Controller = TextEditingController(text: rule.value2 ?? '');
      _listSourceController = TextEditingController(
        text: rule.listItems.join(', '),
      );
      _allowBlank = rule.allowBlank;
      _errorStyle = rule.errorStyle;
      _errorTitleController = TextEditingController(
        text: rule.errorTitle ?? '',
      );
      _errorMessageController = TextEditingController(
        text: rule.errorMessage ?? '',
      );
    } else {
      _selectedType = DataValidationType.list;
      _selectedOperator = DataValidationOperator.between;
      _value1Controller = TextEditingController();
      _value2Controller = TextEditingController();
      _listSourceController = TextEditingController(text: 'High, Medium, Low');
      _allowBlank = true;
      _errorStyle = DataValidationErrorStyle.stop;
      _errorTitleController = TextEditingController(text: 'Invalid Input');
      _errorMessageController = TextEditingController(
        text: 'The value you entered is not allowed for this cell.',
      );
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _value1Controller.dispose();
    _value2Controller.dispose();
    _listSourceController.dispose();
    _errorTitleController.dispose();
    _errorMessageController.dispose();
    super.dispose();
  }

  void _handleSave() {
    String? val1;
    String? val2;
    List<String>? items;

    if (_selectedType == DataValidationType.list) {
      final text = _listSourceController.text.trim();
      if (text.isEmpty) {
        setState(() {
          _validationErrorMessage = 'Please provide at least one list item.';
        });
        return;
      }
      items = text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      val1 = text;
    } else {
      val1 = _value1Controller.text.trim();
      if (val1.isEmpty) {
        setState(() {
          _validationErrorMessage = 'Please enter a constraint value.';
        });
        return;
      }

      if (_needsSecondValue) {
        val2 = _value2Controller.text.trim();
        if (val2.isEmpty) {
          setState(() {
            _validationErrorMessage =
                'Please enter both minimum and maximum values.';
          });
          return;
        }
      }
    }

    final newRule = DataValidationRule(
      id: widget.existingRule?.id,
      range: widget.targetRange,
      type: _selectedType,
      operator: _selectedType == DataValidationType.list
          ? null
          : _selectedOperator,
      value1: val1,
      value2: val2,
      listItems: items,
      allowBlank: _allowBlank,
      errorStyle: _errorStyle,
      errorTitle: _errorTitleController.text.trim().isNotEmpty
          ? _errorTitleController.text.trim()
          : null,
      errorMessage: _errorMessageController.text.trim().isNotEmpty
          ? _errorMessageController.text.trim()
          : null,
    );

    widget.state.setValidationRule(newRule);
    Navigator.of(context).pop();
  }

  void _handleClear() {
    if (widget.existingRule != null) {
      widget.state.removeValidationRule(widget.existingRule!.id);
    } else {
      widget.state.clearValidationOnRange(widget.targetRange);
    }
    Navigator.of(context).pop();
  }

  bool get _needsSecondValue =>
      _selectedOperator == DataValidationOperator.between ||
      _selectedOperator == DataValidationOperator.notBetween;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      backgroundColor: AppColors.canvasWhite,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540, maxHeight: 520),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  const Icon(
                    Icons.fact_check_outlined,
                    color: AppColors.primaryContainer,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Data Validation',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppTypography.uiFontFamily,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.recessedChrome,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: AppColors.neutralBorder),
                    ),
                    child: Text(
                      'Range: ${widget.targetRange.a1}',
                      style: const TextStyle(
                        fontFamily: AppTypography.monoFontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    splashRadius: 18,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Close',
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Tab Header
              TabBar(
                controller: _tabController,
                labelColor: AppColors.primaryContainer,
                unselectedLabelColor: AppColors.textSecondary,
                indicatorColor: AppColors.primaryContainer,
                indicatorWeight: 2,
                labelPadding: const EdgeInsets.symmetric(horizontal: 8),
                tabAlignment: TabAlignment.fill,
                tabs: const [
                  Tab(text: 'Settings'),
                  Tab(text: 'Error Alert'),
                ],
              ),
              const SizedBox(height: 14),

              // Tab Views
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [_buildSettingsTab(), _buildErrorAlertTab()],
                ),
              ),

              if (_validationErrorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _validationErrorMessage!,
                  style: const TextStyle(
                    fontFamily: AppTypography.uiFontFamily,
                    fontSize: 12,
                    color: AppColors.errorRed,
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // Bottom Actions
              Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: _handleClear,
                    child: const Text(
                      'Clear All',
                      style: TextStyle(color: AppColors.errorRed),
                    ),
                  ),
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textPrimary,
                      side: const BorderSide(color: AppColors.neutralBorder),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    onPressed: _handleSave,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryContainer,
                      foregroundColor: AppColors.canvasWhite,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    child: const Text('Apply Rule'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsTab() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Validation Criteria
          const Text(
            'Allow:',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<DataValidationType>(
            isExpanded: true,
            initialValue: _selectedType,
            decoration: _inputDecoration(),
            items: const [
              DropdownMenuItem(
                value: DataValidationType.list,
                child: Text('List (Dropdown)'),
              ),
              DropdownMenuItem(
                value: DataValidationType.wholeNumber,
                child: Text('Whole number'),
              ),
              DropdownMenuItem(
                value: DataValidationType.decimal,
                child: Text('Decimal'),
              ),
              DropdownMenuItem(
                value: DataValidationType.textLength,
                child: Text('Text length'),
              ),
              DropdownMenuItem(
                value: DataValidationType.date,
                child: Text('Date'),
              ),
            ],
            onChanged: (val) {
              if (val != null) {
                setState(() {
                  _selectedType = val;
                  _validationErrorMessage = null;
                });
              }
            },
          ),
          const SizedBox(height: 12),

          // If List
          if (_selectedType == DataValidationType.list) ...[
            const Text(
              'Source (comma-separated items):',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _listSourceController,
              decoration: _inputDecoration(
                hintText: 'e.g. Approved, Pending, Rejected',
              ),
            ),
          ] else ...[
            // Operator
            const Text(
              'Data condition:',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<DataValidationOperator>(
              isExpanded: true,
              initialValue: _selectedOperator,
              decoration: _inputDecoration(),
              items: const [
                DropdownMenuItem(
                  value: DataValidationOperator.between,
                  child: Text('between'),
                ),
                DropdownMenuItem(
                  value: DataValidationOperator.notBetween,
                  child: Text('not between'),
                ),
                DropdownMenuItem(
                  value: DataValidationOperator.equal,
                  child: Text('equal to'),
                ),
                DropdownMenuItem(
                  value: DataValidationOperator.notEqual,
                  child: Text('not equal to'),
                ),
                DropdownMenuItem(
                  value: DataValidationOperator.greaterThan,
                  child: Text('greater than'),
                ),
                DropdownMenuItem(
                  value: DataValidationOperator.lessThan,
                  child: Text('less than'),
                ),
                DropdownMenuItem(
                  value: DataValidationOperator.greaterOrEqual,
                  child: Text('greater than or equal to'),
                ),
                DropdownMenuItem(
                  value: DataValidationOperator.lessOrEqual,
                  child: Text('less than or equal to'),
                ),
              ],
              onChanged: (val) {
                if (val != null) {
                  setState(() {
                    _selectedOperator = val;
                    _validationErrorMessage = null;
                  });
                }
              },
            ),
            const SizedBox(height: 12),

            // Value 1
            Text(
              _needsSecondValue ? 'Minimum:' : 'Value:',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _value1Controller,
              decoration: _inputDecoration(
                hintText: _selectedType == DataValidationType.date
                    ? 'YYYY-MM-DD'
                    : 'Enter value',
              ),
            ),

            if (_needsSecondValue) ...[
              const SizedBox(height: 12),
              const Text(
                'Maximum:',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _value2Controller,
                decoration: _inputDecoration(
                  hintText: _selectedType == DataValidationType.date
                      ? 'YYYY-MM-DD'
                      : 'Enter value',
                ),
              ),
            ],
          ],

          const SizedBox(height: 12),
          CheckboxListTile(
            value: _allowBlank,
            onChanged: (val) {
              setState(() {
                _allowBlank = val ?? true;
              });
            },
            title: const Text(
              'Ignore blank',
              style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
            ),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            dense: true,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorAlertTab() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Style:',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<DataValidationErrorStyle>(
            isExpanded: true,
            initialValue: _errorStyle,
            decoration: _inputDecoration(),
            items: const [
              DropdownMenuItem(
                value: DataValidationErrorStyle.stop,
                child: Text(
                  'Stop (Strict - Reject invalid values)',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              DropdownMenuItem(
                value: DataValidationErrorStyle.warning,
                child: Text(
                  'Warning (Warn user)',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              DropdownMenuItem(
                value: DataValidationErrorStyle.information,
                child: Text(
                  'Information (Display guidance)',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
            onChanged: (val) {
              if (val != null) {
                setState(() {
                  _errorStyle = val;
                });
              }
            },
          ),
          const SizedBox(height: 12),
          const Text(
            'Title:',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _errorTitleController,
            decoration: _inputDecoration(hintText: 'e.g. Invalid Entry'),
          ),
          const SizedBox(height: 12),
          const Text(
            'Error message:',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _errorMessageController,
            maxLines: 2,
            decoration: _inputDecoration(
              hintText:
                  'Explanation displayed when invalid value is entered...',
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration({String? hintText}) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
      filled: true,
      fillColor: AppColors.recessedChrome,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: const BorderSide(color: AppColors.neutralBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: const BorderSide(color: AppColors.neutralBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(4),
        borderSide: const BorderSide(
          color: AppColors.primaryContainer,
          width: 1.5,
        ),
      ),
    );
  }
}
