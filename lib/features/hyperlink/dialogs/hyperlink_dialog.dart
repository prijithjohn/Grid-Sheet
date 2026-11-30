import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../domain/domain.dart';

/// Modal dialog for inserting or editing cell hyperlinks.
class HyperlinkDialog extends StatefulWidget {
  const HyperlinkDialog({
    super.key,
    required this.state,
    required this.coordinate,
    this.initialHyperlink,
  });

  final WorkbookState state;
  final CellCoordinate coordinate;
  final CellHyperlink? initialHyperlink;

  /// Shows the dialog modally.
  static Future<void> show(
    BuildContext context,
    WorkbookState state, {
    CellCoordinate? coordinate,
  }) {
    final targetCoord = coordinate ?? state.selection.primaryCell;
    final existing = state.getHyperlink(targetCoord);

    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (context) => HyperlinkDialog(
        state: state,
        coordinate: targetCoord,
        initialHyperlink: existing,
      ),
    );
  }

  @override
  State<HyperlinkDialog> createState() => _HyperlinkDialogState();
}

class _HyperlinkDialogState extends State<HyperlinkDialog> {
  late final TextEditingController _textController;
  late final TextEditingController _urlController;
  late final TextEditingController _tooltipController;

  final _formKey = GlobalKey<FormState>();
  String? _urlValidationError;

  @override
  void initState() {
    super.initState();
    final cell = widget.state.activeWorksheet.getCell(widget.coordinate);
    final initialText = cell?.rawInput ?? '';
    final existing = widget.initialHyperlink;

    _textController = TextEditingController(
      text: initialText.isNotEmpty ? initialText : (existing?.url ?? ''),
    );
    _urlController = TextEditingController(
      text:
          existing?.url ??
          (initialText.startsWith('http://') ||
                  initialText.startsWith('https://')
              ? initialText
              : 'https://'),
    );
    _tooltipController = TextEditingController(text: existing?.tooltip ?? '');
  }

  @override
  void dispose() {
    _textController.dispose();
    _urlController.dispose();
    _tooltipController.dispose();
    super.dispose();
  }

  void _onUrlChanged(String value) {
    if (_urlValidationError != null) {
      setState(() {
        _urlValidationError = null;
      });
    }
  }

  void _submit() {
    final urlText = _urlController.text.trim();
    final result = HyperlinkValidator.validate(urlText);

    if (!result.isValid) {
      setState(() {
        _urlValidationError = result.errorMessage;
      });
      return;
    }

    final displayText = _textController.text.trim();
    final tooltipText = _tooltipController.text.trim();

    widget.state.setHyperlink(
      coordinate: widget.coordinate,
      url: result.normalizedUrl!,
      displayText: displayText.isNotEmpty ? displayText : result.normalizedUrl!,
      tooltip: tooltipText.isNotEmpty ? tooltipText : null,
    );

    Navigator.of(context).pop();
  }

  void _remove() {
    widget.state.removeHyperlink(widget.coordinate);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.initialHyperlink != null;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Row(
                  children: [
                    const Icon(Icons.link, color: AppColors.primary, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isEditing ? 'Edit Hyperlink' : 'Insert Hyperlink',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      splashRadius: 18,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Attach a web link to cell ${widget.coordinate.toA1()}.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 20),

                // Display Text field
                const Text(
                  'Text to display:',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  key: const Key('hyperlink_display_text_field'),
                  controller: _textController,
                  decoration: InputDecoration(
                    hintText: 'Enter text to display in cell',
                    hintStyle: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                      borderSide: const BorderSide(
                        color: AppColors.neutralBorder,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                      borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 1.5,
                      ),
                    ),
                  ),
                  style: const TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 16),

                // URL field
                const Text(
                  'Address (URL):',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  key: const Key('hyperlink_url_field'),
                  controller: _urlController,
                  onChanged: _onUrlChanged,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: 'https://www.example.com',
                    hintStyle: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                    errorText: _urlValidationError,
                    errorMaxLines: 2,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                      borderSide: const BorderSide(
                        color: AppColors.neutralBorder,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                      borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 1.5,
                      ),
                    ),
                  ),
                  style: const TextStyle(fontSize: 13),
                  onFieldSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: 16),

                // Optional ScreenTip / Tooltip field
                const Text(
                  'ScreenTip / Tooltip (optional):',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  key: const Key('hyperlink_tooltip_field'),
                  controller: _tooltipController,
                  decoration: InputDecoration(
                    hintText: 'Hint displayed on hover',
                    hintStyle: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                      borderSide: const BorderSide(
                        color: AppColors.neutralBorder,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                      borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 1.5,
                      ),
                    ),
                  ),
                  style: const TextStyle(fontSize: 13),
                  onFieldSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: 24),

                // Action buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (isEditing) ...[
                      TextButton.icon(
                        key: const Key('hyperlink_remove_button'),
                        icon: const Icon(
                          Icons.link_off,
                          size: 16,
                          color: AppColors.errorRed,
                        ),
                        label: const Text(
                          'Remove Link',
                          style: TextStyle(
                            color: AppColors.errorRed,
                            fontSize: 13,
                          ),
                        ),
                        onPressed: _remove,
                      ),
                      const Spacer(),
                    ],
                    OutlinedButton(
                      key: const Key('hyperlink_cancel_button'),
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        side: const BorderSide(color: AppColors.neutralBorder),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      key: const Key('hyperlink_submit_button'),
                      onPressed: _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                      ),
                      child: Text(
                        isEditing ? 'Save' : 'Insert',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
