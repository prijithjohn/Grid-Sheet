import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/domain.dart';

/// Modal dialog allowing users to confirm or edit the table range and configure
/// whether the selected range contains headers.
class CreateTableDialog extends StatefulWidget {
  const CreateTableDialog({
    super.key,
    required this.state,
    required this.initialRange,
    this.initialHasHeaders = true,
  });

  final WorkbookState state;
  final CellRange initialRange;
  final bool initialHasHeaders;

  /// Shows the [CreateTableDialog] and returns the configured result, or `null` if cancelled.
  static Future<CreateTableConfig?> show(
    BuildContext context, {
    required WorkbookState state,
    required CellRange initialRange,
    bool initialHasHeaders = true,
  }) {
    return showDialog<CreateTableConfig>(
      context: context,
      barrierDismissible: true,
      builder: (_) => CreateTableDialog(
        state: state,
        initialRange: initialRange,
        initialHasHeaders: initialHasHeaders,
      ),
    );
  }

  @override
  State<CreateTableDialog> createState() => _CreateTableDialogState();
}

/// Result returned by [CreateTableDialog] when confirmed.
class CreateTableConfig {
  const CreateTableConfig({required this.range, required this.hasHeaders});

  final CellRange range;
  final bool hasHeaders;
}

class _CreateTableDialogState extends State<CreateTableDialog> {
  late final TextEditingController _rangeController;
  late bool _hasHeaders;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _rangeController = TextEditingController(text: widget.initialRange.a1);
    _hasHeaders = widget.initialHasHeaders;
  }

  @override
  void dispose() {
    _rangeController.dispose();
    super.dispose();
  }

  void _onConfirm() {
    final rawText = _rangeController.text.trim();
    if (rawText.isEmpty) {
      setState(() {
        _errorMessage = 'Please specify a cell range (e.g. A1:D10).';
      });
      return;
    }

    // Strip leading '=' or '$' if entered
    final cleaned = rawText.replaceAll('=', '').replaceAll('\$', '');
    final parsedRange = CellRange.tryParse(cleaned);

    if (parsedRange == null) {
      setState(() {
        _errorMessage =
            'Invalid range "$rawText". Please use format like A1:D10.';
      });
      return;
    }

    // Verify if range overlaps an existing table
    if (widget.state.activeWorksheet.hasTableOverlap(parsedRange)) {
      setState(() {
        _errorMessage =
            'Range ${parsedRange.a1} overlaps with an existing table on this sheet.';
      });
      return;
    }

    Navigator.of(context)
        .pop(CreateTableConfig(range: parsedRange, hasHeaders: _hasHeaders));
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      elevation: 8,
      child: Container(
        width: 380,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.canvasWhite,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Title & Icon
            const Row(
              children: [
                Icon(Icons.table_chart, color: AppColors.primary, size: 22),
                SizedBox(width: 8),
                Text(
                  'Create Table',
                  style: TextStyle(
                    fontFamily: AppTypography.uiFontFamily,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Prompt label
            const Text(
              'Where is the data for your table?',
              style: TextStyle(
                fontFamily: AppTypography.uiFontFamily,
                fontSize: 13,
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),

            // Range text input
            TextField(
              key: const ValueKey('create_table_range_input'),
              controller: _rangeController,
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                  borderSide: const BorderSide(color: AppColors.neutralBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                  borderSide: const BorderSide(
                    color: AppColors.primary,
                    width: 2,
                  ),
                ),
                hintText: 'e.g. A1:D10',
              ),
              style: const TextStyle(
                fontFamily: AppTypography.monoFontFamily,
                fontSize: 13,
                color: AppColors.textPrimary,
              ),
              onChanged: (_) {
                if (_errorMessage != null) {
                  setState(() => _errorMessage = null);
                }
              },
            ),
            const SizedBox(height: 12),

            // "My table has headers" checkbox
            InkWell(
              key: const ValueKey('create_table_headers_checkbox_tap'),
              onTap: () {
                setState(() => _hasHeaders = !_hasHeaders);
              },
              child: Row(
                children: [
                  Checkbox(
                    key: const ValueKey('create_table_headers_checkbox'),
                    value: _hasHeaders,
                    activeColor: AppColors.primary,
                    onChanged: (val) {
                      setState(() => _hasHeaders = val ?? true);
                    },
                  ),
                  const Expanded(
                    child: Text(
                      'My table has headers',
                      style: TextStyle(
                        fontFamily: AppTypography.uiFontFamily,
                        fontSize: 13,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (!_hasHeaders) ...[
              const Padding(
                padding: EdgeInsets.only(left: 36, bottom: 8),
                child: Text(
                  'A new header row will be inserted safely above your data.',
                  style: TextStyle(
                    fontFamily: AppTypography.uiFontFamily,
                    fontSize: 11,
                    color: AppColors.textSecondary,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ],

            // Error display if invalid or overlapping
            if (_errorMessage != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.errorRed.withAlpha(20),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: AppColors.errorRed.withAlpha(60)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 16,
                      color: AppColors.errorRed,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(
                          fontFamily: AppTypography.uiFontFamily,
                          color: AppColors.errorRed,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 20),

            // Action Buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  key: const ValueKey('create_table_cancel_button'),
                  onPressed: () => Navigator.of(context).pop(null),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                  ),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  key: const ValueKey('create_table_ok_button'),
                  onPressed: _onConfirm,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  child: const Text('OK'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
