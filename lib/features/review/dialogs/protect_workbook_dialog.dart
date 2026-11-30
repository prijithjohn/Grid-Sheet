import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';

/// Modal dialog for protecting or unprotecting the workbook structure.
class ProtectWorkbookDialog extends StatefulWidget {
  const ProtectWorkbookDialog({super.key, required this.state});

  final WorkbookState state;

  static Future<void> show(BuildContext context, WorkbookState state) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => ProtectWorkbookDialog(state: state),
    );
  }

  @override
  State<ProtectWorkbookDialog> createState() => _ProtectWorkbookDialogState();
}

class _ProtectWorkbookDialogState extends State<ProtectWorkbookDialog> {
  late final TextEditingController _passwordController;
  String? _errorMessage;
  bool _protectStructure = true;
  bool _protectWindows = false;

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
    final ok = widget.state.unprotectWorkbook(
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
      const SnackBar(
        content: Text('Workbook structure is now unprotected.'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _handleProtect() {
    final password = _passwordController.text.trim();
    widget.state.protectWorkbook(password: password.isEmpty ? null : password);
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Workbook structure is now protected.'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isProtected = widget.state.isWorkbookProtected;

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
                    Icons.security,
                    color: AppColors.primaryContainer,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isProtected ? 'Unprotect Workbook' : 'Protect Workbook',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (isProtected) ...[
                const Text(
                  'Workbook structure is currently protected.',
                  style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Unprotecting will allow adding, deleting, hiding, and renaming worksheets.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Password to unprotect workbook:',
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
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryContainer,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _handleUnprotect,
                      child: const Text('Unprotect Workbook'),
                    ),
                  ],
                ),
              ] else ...[
                const Text(
                  'Protect workbook for:',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: () =>
                      setState(() => _protectStructure = !_protectStructure),
                  child: Row(
                    children: [
                      Checkbox(
                        value: _protectStructure,
                        onChanged: (v) =>
                            setState(() => _protectStructure = v ?? true),
                      ),
                      const SizedBox(width: 4),
                      const Expanded(
                        child: Text(
                          'Structure (prevent sheet modifications)',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  onTap: () =>
                      setState(() => _protectWindows = !_protectWindows),
                  child: Row(
                    children: [
                      Checkbox(
                        value: _protectWindows,
                        onChanged: (v) =>
                            setState(() => _protectWindows = v ?? false),
                      ),
                      const SizedBox(width: 4),
                      const Expanded(
                        child: Text('Windows', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Password (optional):',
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
                    hintText: 'Enter password (optional)',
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
                const SizedBox(height: 20),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryContainer,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _protectStructure ? _handleProtect : null,
                      child: const Text('Protect Workbook'),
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
}
