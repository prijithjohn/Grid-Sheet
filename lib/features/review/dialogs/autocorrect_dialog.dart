import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';

/// Modal dialog for managing AutoCorrect settings and text replacement pairs.
class AutoCorrectDialog extends StatefulWidget {
  const AutoCorrectDialog({super.key, required this.state});

  final WorkbookState state;

  static Future<void> show(BuildContext context, WorkbookState state) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => AutoCorrectDialog(state: state),
    );
  }

  @override
  State<AutoCorrectDialog> createState() => _AutoCorrectDialogState();
}

class _AutoCorrectDialogState extends State<AutoCorrectDialog> {
  late bool _isEnabled;
  late final Map<String, String> _draftRules;
  late final TextEditingController _replaceController;
  late final TextEditingController _withController;
  String? _selectedKey;

  @override
  void initState() {
    super.initState();
    _isEnabled = widget.state.autoCorrectService.isEnabled;
    _draftRules = Map.of(widget.state.autoCorrectService.rules);
    _replaceController = TextEditingController();
    _withController = TextEditingController();
  }

  @override
  void dispose() {
    _replaceController.dispose();
    _withController.dispose();
    super.dispose();
  }

  void _handleAddRule() {
    final replace = _replaceController.text.trim();
    final withText = _withController.text.trim();
    if (replace.isEmpty || withText.isEmpty) return;

    setState(() {
      _draftRules[replace] = withText;
      _replaceController.clear();
      _withController.clear();
      _selectedKey = null;
    });
  }

  void _handleDeleteRule() {
    if (_selectedKey == null) return;
    setState(() {
      _draftRules.remove(_selectedKey);
      _replaceController.clear();
      _withController.clear();
      _selectedKey = null;
    });
  }

  void _handleSave() {
    widget.state.autoCorrectService.isEnabled = _isEnabled;
    widget.state.autoCorrectService.resetToDefaults();
    for (final entry in _draftRules.entries) {
      widget.state.autoCorrectService.addRule(entry.key, entry.value);
    }
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('AutoCorrect preferences updated.'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entries = _draftRules.entries.toList();

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      backgroundColor: AppColors.canvasWhite,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 620),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              const Row(
                children: [
                  Icon(
                    Icons.auto_fix_high,
                    color: AppColors.primaryContainer,
                    size: 22,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'AutoCorrect: English',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Enable Checkbox
              InkWell(
                onTap: () => setState(() => _isEnabled = !_isEnabled),
                child: Row(
                  children: [
                    Checkbox(
                      value: _isEnabled,
                      onChanged: (v) => setState(() => _isEnabled = v ?? true),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Replace text as you type',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Inputs Row
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Replace:',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        TextField(
                          controller: _replaceController,
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: 'e.g. (c)',
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 8,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'With:',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        TextField(
                          controller: _withController,
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: 'e.g. ©',
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 8,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryContainer,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                      onPressed: _handleAddRule,
                      child: const Text('Add'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Rules Table
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.neutralBorder),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: ListView.separated(
                    itemCount: entries.length,
                    separatorBuilder: (ctx, index) => const Divider(height: 1),
                    itemBuilder: (ctx, i) {
                      final key = entries[i].key;
                      final val = entries[i].value;
                      final isSelected = key == _selectedKey;

                      return ListTile(
                        dense: true,
                        selected: isSelected,
                        selectedTileColor: AppColors.selectionFill.withValues(
                          alpha: 0.35,
                        ),
                        title: Row(
                          children: [
                            SizedBox(
                              width: 140,
                              child: Text(
                                key,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.arrow_forward,
                              size: 14,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: 16),
                            Text(val, style: const TextStyle(fontSize: 13)),
                          ],
                        ),
                        onTap: () {
                          setState(() {
                            _selectedKey = key;
                            _replaceController.text = key;
                            _withController.text = val;
                          });
                        },
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Actions Row
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: _selectedKey != null ? _handleDeleteRule : null,
                    child: const Text('Delete'),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryContainer,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _handleSave,
                        child: const Text('OK'),
                      ),
                    ],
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
