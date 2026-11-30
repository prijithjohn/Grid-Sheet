import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../domain/domain.dart';

/// Modal dialog for protecting or unprotecting the active worksheet.
class ProtectSheetDialog extends StatefulWidget {
  const ProtectSheetDialog({super.key, required this.state});

  final WorkbookState state;

  static Future<void> show(BuildContext context, WorkbookState state) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => ProtectSheetDialog(state: state),
    );
  }

  @override
  State<ProtectSheetDialog> createState() => _ProtectSheetDialogState();
}

class _ProtectSheetDialogState extends State<ProtectSheetDialog> {
  late final TextEditingController _passwordController;
  String? _errorMessage;
  bool _selectLockedCells = true;
  bool _selectUnlockedCells = true;
  bool _formatCells = false;
  bool _formatColumns = false;
  bool _formatRows = false;
  bool _insertColumns = false;
  bool _insertRows = false;
  bool _deleteColumns = false;
  bool _deleteRows = false;
  bool _sort = false;
  bool _useAutoFilter = false;

  @override
  void initState() {
    super.initState();
    _passwordController = TextEditingController();
  }

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  void _handleUnprotect() {
    final password = _passwordController.text.trim();
    final ok = widget.state.unprotectSheet(
      password: password.isEmpty ? null : password,
    );
    if (!ok) {
      setState(() {
        _errorMessage = 'The password you supplied is not correct.';
      });
      return;
    }
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Worksheet "${widget.state.activeWorksheet.name}" is now unprotected.',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _handleProtect() {
    final password = _passwordController.text.trim();
    final options = SheetProtectionOptions(
      selectLockedCells: _selectLockedCells,
      selectUnlockedCells: _selectUnlockedCells,
      formatCells: _formatCells,
      formatColumns: _formatColumns,
      formatRows: _formatRows,
      insertColumns: _insertColumns,
      insertRows: _insertRows,
      deleteColumns: _deleteColumns,
      deleteRows: _deleteRows,
      sort: _sort,
      useAutoFilter: _useAutoFilter,
    );
    widget.state.protectSheet(
      password: password.isEmpty ? null : password,
      options: options,
    );
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Worksheet "${widget.state.activeWorksheet.name}" is now protected.',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isProtected = widget.state.isCurrentSheetProtected;
    final sheetName = widget.state.activeWorksheet.name;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      backgroundColor: AppColors.canvasWhite,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 560),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  Icon(
                    isProtected ? Icons.lock : Icons.lock_outline,
                    color: AppColors.primaryContainer,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    isProtected ? 'Unprotect Sheet' : 'Protect Sheet',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (isProtected) ...[
                Text(
                  'Worksheet "$sheetName" is currently protected.',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Unprotecting the sheet will allow all cells and formatting to be modified.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Password to unprotect sheet:',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _passwordController,
                  obscureText: true,
                  decoration: InputDecoration(
                    hintText: 'Enter password (leave blank if none)',
                    errorText: _errorMessage,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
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
                      onPressed: _handleUnprotect,
                      child: const Text('Unprotect Sheet'),
                    ),
                  ],
                ),
              ] else ...[
                const Text(
                  'Password to unprotect sheet (optional):',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _passwordController,
                  obscureText: true,
                  decoration: InputDecoration(
                    hintText: 'Enter password (leave blank for none)',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Allow all users of this worksheet to:',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Flexible(
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.neutralBorder),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      children: [
                        _buildCheckbox(
                          'Select locked cells',
                          _selectLockedCells,
                          (v) => setState(() => _selectLockedCells = v ?? true),
                        ),
                        _buildCheckbox(
                          'Select unlocked cells',
                          _selectUnlockedCells,
                          (v) =>
                              setState(() => _selectUnlockedCells = v ?? true),
                        ),
                        _buildCheckbox(
                          'Format cells',
                          _formatCells,
                          (v) => setState(() => _formatCells = v ?? false),
                        ),
                        _buildCheckbox(
                          'Format columns',
                          _formatColumns,
                          (v) => setState(() => _formatColumns = v ?? false),
                        ),
                        _buildCheckbox(
                          'Format rows',
                          _formatRows,
                          (v) => setState(() => _formatRows = v ?? false),
                        ),
                        _buildCheckbox(
                          'Insert columns',
                          _insertColumns,
                          (v) => setState(() => _insertColumns = v ?? false),
                        ),
                        _buildCheckbox(
                          'Insert rows',
                          _insertRows,
                          (v) => setState(() => _insertRows = v ?? false),
                        ),
                        _buildCheckbox(
                          'Delete columns',
                          _deleteColumns,
                          (v) => setState(() => _deleteColumns = v ?? false),
                        ),
                        _buildCheckbox(
                          'Delete rows',
                          _deleteRows,
                          (v) => setState(() => _deleteRows = v ?? false),
                        ),
                        _buildCheckbox(
                          'Sort range',
                          _sort,
                          (v) => setState(() => _sort = v ?? false),
                        ),
                        _buildCheckbox(
                          'Use AutoFilter',
                          _useAutoFilter,
                          (v) => setState(() => _useAutoFilter = v ?? false),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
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
                      onPressed: _handleProtect,
                      child: const Text('Protect Sheet'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCheckbox(
    String label,
    bool value,
    ValueChanged<bool?> onChanged,
  ) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Row(
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: Checkbox(
                value: value,
                onChanged: onChanged,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
