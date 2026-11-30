import 'package:flutter/material.dart';

import '../../../core/commands/paste_special_command.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';

/// Modal dialog providing full Excel-standard Paste Special configuration.
class PasteSpecialDialog extends StatefulWidget {
  const PasteSpecialDialog({super.key, this.initialOptions});

  final PasteSpecialOptions? initialOptions;

  /// Shows the Paste Special dialog and returns the user-selected [PasteSpecialOptions],
  /// or null if dismissed.
  static Future<PasteSpecialOptions?> show(
    BuildContext context, {
    PasteSpecialOptions? initialOptions,
  }) {
    return showDialog<PasteSpecialOptions>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => PasteSpecialDialog(initialOptions: initialOptions),
    );
  }

  @override
  State<PasteSpecialDialog> createState() => _PasteSpecialDialogState();
}

class _PasteSpecialDialogState extends State<PasteSpecialDialog> {
  late PasteSpecialType _selectedType;
  late PasteOperation _selectedOperation;
  late bool _skipBlanks;
  late bool _transpose;

  @override
  void initState() {
    super.initState();
    final opt = widget.initialOptions ?? const PasteSpecialOptions();
    _selectedType = opt.type;
    _selectedOperation = opt.operation;
    _skipBlanks = opt.skipBlanks;
    _transpose = opt.transpose;
  }

  void _onConfirm() {
    Navigator.of(context).pop(
      PasteSpecialOptions(
        type: _selectedType,
        operation: _selectedOperation,
        skipBlanks: _skipBlanks,
        transpose: _transpose,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      backgroundColor: AppColors.canvasWhite,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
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
                    Icons.content_paste_go,
                    size: 22,
                    color: AppColors.primaryContainer,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Paste Special',
                    style: TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => Navigator.of(context).pop(),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1, color: AppColors.neutralBorder),
              const SizedBox(height: 16),

              // Two columns: Paste Type & Operation
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Column 1: Paste Types
                  Expanded(
                    child: _buildRadioGroup<PasteSpecialType>(
                      title: 'Paste',
                      selectedValue: _selectedType,
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedType = val);
                      },
                      items: const [
                        (PasteSpecialType.all, 'All'),
                        (PasteSpecialType.formulas, 'Formulas'),
                        (PasteSpecialType.valuesOnly, 'Values'),
                        (PasteSpecialType.formats, 'Formats'),
                        (PasteSpecialType.columnWidths, 'Column widths'),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  const VerticalDivider(
                    width: 1,
                    color: AppColors.neutralBorder,
                  ),
                  const SizedBox(width: 16),

                  // Column 2: Operation
                  Expanded(
                    child: _buildRadioGroup<PasteOperation>(
                      title: 'Operation',
                      selectedValue: _selectedOperation,
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedOperation = val);
                        }
                      },
                      items: const [
                        (PasteOperation.none, 'None'),
                        (PasteOperation.add, 'Add'),
                        (PasteOperation.subtract, 'Subtract'),
                        (PasteOperation.multiply, 'Multiply'),
                        (PasteOperation.divide, 'Divide'),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1, color: AppColors.neutralBorder),
              const SizedBox(height: 12),

              // Checkbox options
              Row(
                children: [
                  Expanded(
                    child: CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: const Text(
                        'Skip blanks',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: _skipBlanks,
                      onChanged: (val) =>
                          setState(() => _skipBlanks = val ?? false),
                    ),
                  ),
                  Expanded(
                    child: CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: const Text(
                        'Transpose',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: _transpose,
                      onChanged: (val) =>
                          setState(() => _transpose = val ?? false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Actions
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _onConfirm,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryContainer,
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

  Widget _buildRadioGroup<T>({
    required String title,
    required T selectedValue,
    required ValueChanged<T?> onChanged,
    required List<(T, String)> items,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        for (final item in items)
          InkWell(
            onTap: () => onChanged(item.$1),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  // ignore: deprecated_member_use
                  Radio<T>(
                    value: item.$1,
                    // ignore: deprecated_member_use
                    groupValue: selectedValue,
                    // ignore: deprecated_member_use
                    onChanged: onChanged,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                  ),
                  const SizedBox(width: 4),
                  Text(item.$2, style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
