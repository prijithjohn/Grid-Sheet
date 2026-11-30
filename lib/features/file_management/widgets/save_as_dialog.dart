import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';

/// Supported Save As formats in Grid Sheet.
enum SaveAsFormat {
  /// Native Grid Sheet JSON format (.gsheet).
  gsheet(
    label: 'Grid Sheet Workbook (*.gsheet)',
    extension: 'gsheet',
    mimeType: 'application/json',
    badgeText: 'GSHEET',
    badgeColor: Color(0xFF0F9D58),
  ),

  /// Genuine Microsoft Excel Open XML format (.xlsx).
  xlsx(
    label: 'Excel Workbook (*.xlsx)',
    extension: 'xlsx',
    mimeType:
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    badgeText: 'XLSX',
    badgeColor: Color(0xFF107C41),
  ),

  /// Comma-separated values UTF-8 format (.csv).
  csv(
    label: 'CSV UTF-8 (*.csv)',
    extension: 'csv',
    mimeType: 'text/csv; charset=utf-8',
    badgeText: 'CSV',
    badgeColor: Color(0xFF0078D4),
  ),

  /// Tab-delimited values UTF-8 format (.tsv).
  tsv(
    label: 'Tab Delimited (*.tsv)',
    extension: 'tsv',
    mimeType: 'text/tab-separated-values; charset=utf-8',
    badgeText: 'TSV',
    badgeColor: Color(0xFF5A6268),
  ),

  /// PDF Document format (.pdf).
  pdf(
    label: 'PDF Document (*.pdf)',
    extension: 'pdf',
    mimeType: 'application/pdf',
    badgeText: 'PDF',
    badgeColor: Color(0xFFD32F2F),
  );

  const SaveAsFormat({
    required this.label,
    required this.extension,
    required this.mimeType,
    required this.badgeText,
    required this.badgeColor,
  });

  final String label;
  final String extension;
  final String mimeType;
  final String badgeText;
  final Color badgeColor;

  /// Returns the format matching [ext] (with or without leading dot).
  static SaveAsFormat? fromExtension(String? ext) {
    if (ext == null || ext.isEmpty) return null;
    final clean = ext.startsWith('.')
        ? ext.substring(1).toLowerCase()
        : ext.toLowerCase();
    for (final fmt in SaveAsFormat.values) {
      if (fmt.extension == clean) return fmt;
    }
    if (clean == 'xls') return SaveAsFormat.xlsx;
    return null;
  }
}

/// Result returned from [SaveAsDialog].
class SaveAsResult {
  final String fileName;
  final SaveAsFormat format;

  const SaveAsResult({required this.fileName, required this.format});

  @override
  String toString() =>
      'SaveAsResult(fileName: $fileName, format: ${format.extension})';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SaveAsResult &&
          runtimeType == other.runtimeType &&
          fileName == other.fileName &&
          format == other.format;

  @override
  int get hashCode => fileName.hashCode ^ format.hashCode;
}

/// Strips any known spreadsheet extensions and path separators to obtain a clean base name.
String extractBaseFileName(String input) {
  var name = input.trim();
  if (name.isEmpty) return '';

  if (name.contains('/') || name.contains(r'\')) {
    name = p.basename(name);
  }

  const knownExtensions = [
    '.xlsx',
    '.xls',
    '.gsheet',
    '.csv',
    '.tsv',
    '.txt',
    '.json',
  ];

  var stripped = true;
  while (stripped && name.isNotEmpty) {
    stripped = false;
    for (final ext in knownExtensions) {
      if (name.toLowerCase().endsWith(ext)) {
        name = name.substring(0, name.length - ext.length);
        stripped = true;
      }
    }
  }

  while (name.endsWith('.')) {
    name = name.substring(0, name.length - 1);
  }

  return name.trim();
}

/// Synchronizes [input] with [format]'s extension, eliminating duplicate extensions
/// while strictly preserving internal spaces.
String syncFileNameExtension(String input, SaveAsFormat format) {
  final base = extractBaseFileName(input);
  if (base.isEmpty) {
    return '.${format.extension}';
  }
  return '$base.${format.extension}';
}

/// Validates a potential filename. Returns an error message if invalid, or `null` if valid.
String? validateFileName(String? input) {
  if (input == null || input.trim().isEmpty) {
    return 'File name cannot be empty.';
  }

  final trimmed = input.trim();

  // Check forbidden file system characters: \ / : * ? " < > |
  if (RegExp(r'[\\/:*?"<>|]').hasMatch(trimmed)) {
    return r'A file name cannot contain any of the following characters: \ / : * ? " < > |';
  }

  // Check control characters (0x00 - 0x1F)
  if (RegExp(r'[\x00-\x1F]').hasMatch(trimmed)) {
    return 'File name contains invalid control characters.';
  }

  // Check Windows reserved device names
  final base = extractBaseFileName(trimmed).toUpperCase();
  const reserved = {
    'CON',
    'PRN',
    'AUX',
    'NUL',
    'COM1',
    'COM2',
    'COM3',
    'COM4',
    'COM5',
    'COM6',
    'COM7',
    'COM8',
    'COM9',
    'LPT1',
    'LPT2',
    'LPT3',
    'LPT4',
    'LPT5',
    'LPT6',
    'LPT7',
    'LPT8',
    'LPT9',
  };
  if (reserved.contains(base)) {
    return '"$base" is a reserved system file name.';
  }

  if (trimmed.length > 255) {
    return 'File name cannot exceed 255 characters.';
  }

  return null;
}

/// Excel-style Save As dialog allowing users to edit the filename, choose from
/// genuinely supported formats, and auto-synchronize extensions.
class SaveAsDialog extends StatefulWidget {
  const SaveAsDialog({
    super.key,
    required this.initialFileName,
    this.activeSheetName,
    this.initialFormat,
  });

  final String initialFileName;
  final String? activeSheetName;
  final SaveAsFormat? initialFormat;

  static Future<SaveAsResult?> show(
    BuildContext context, {
    required String initialFileName,
    String? activeSheetName,
    SaveAsFormat? initialFormat,
  }) {
    return showDialog<SaveAsResult>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => SaveAsDialog(
        initialFileName: initialFileName,
        activeSheetName: activeSheetName,
        initialFormat: initialFormat,
      ),
    );
  }

  @override
  State<SaveAsDialog> createState() => _SaveAsDialogState();
}

class _SaveAsDialogState extends State<SaveAsDialog> {
  late TextEditingController _nameController;
  late SaveAsFormat _selectedFormat;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();

    final lower = widget.initialFileName.toLowerCase();
    if (widget.initialFormat != null) {
      _selectedFormat = widget.initialFormat!;
    } else if (lower.endsWith('.gsheet')) {
      _selectedFormat = SaveAsFormat.gsheet;
    } else if (lower.endsWith('.csv')) {
      _selectedFormat = SaveAsFormat.csv;
    } else if (lower.endsWith('.tsv')) {
      _selectedFormat = SaveAsFormat.tsv;
    } else {
      _selectedFormat = SaveAsFormat.xlsx;
    }

    final initialName = widget.initialFileName.trim().isNotEmpty
        ? syncFileNameExtension(widget.initialFileName, _selectedFormat)
        : 'Book1.${_selectedFormat.extension}';

    _nameController = TextEditingController(text: initialName);
    _errorMessage = validateFileName(_nameController.text);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _onFormatChanged(SaveAsFormat? newFormat) {
    if (newFormat == null || newFormat == _selectedFormat) return;
    setState(() {
      _selectedFormat = newFormat;
      final synced = syncFileNameExtension(_nameController.text, newFormat);
      _nameController.text = synced;
      final baseLen = extractBaseFileName(synced).length;
      _nameController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: baseLen,
      );
      _errorMessage = validateFileName(_nameController.text);
    });
  }

  void _onNameChanged(String value) {
    setState(() {
      _errorMessage = validateFileName(value);

      // Reactive format sync: If user typed an explicit known extension, update dropdown
      final lower = value.trim().toLowerCase();
      for (final fmt in SaveAsFormat.values) {
        if (lower.endsWith('.${fmt.extension}') && _selectedFormat != fmt) {
          _selectedFormat = fmt;
          break;
        }
      }
    });
  }

  void _submit() {
    final err = validateFileName(_nameController.text);
    if (err != null) {
      setState(() => _errorMessage = err);
      return;
    }

    final cleanName = syncFileNameExtension(
      _nameController.text,
      _selectedFormat,
    );
    Navigator.of(context)
        .pop(SaveAsResult(fileName: cleanName, format: _selectedFormat));
  }

  String _getFormatDescription() {
    final sheetName = widget.activeSheetName ?? 'Sheet1';
    switch (_selectedFormat) {
      case SaveAsFormat.xlsx:
        return 'Saves the complete workbook with all worksheets, formulas, styles, and freeze panes in Microsoft Excel format.';
      case SaveAsFormat.pdf:
        return 'Generates a PDF document with configured scaling, pagination, headers, and footers.';
      case SaveAsFormat.gsheet:
        return 'Saves the complete workbook with all native Grid Sheet metadata, calculations, and application state.';
      case SaveAsFormat.csv:
        return 'Exports the active sheet ("$sheetName") as comma-separated values (UTF-8). Other sheets and cell styling are not preserved in CSV.';
      case SaveAsFormat.tsv:
        return 'Exports the active sheet ("$sheetName") as tab-delimited values (UTF-8). Other sheets and cell styling are not preserved in TSV.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          Navigator.of(context).pop(null);
        },
      },
      child: Dialog(
        key: const Key('save_as_dialog'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        backgroundColor: AppColors.canvasWhite,
        elevation: 12,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(
                          Icons.save_as_outlined,
                          color: AppColors.primary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Save As',
                              style: TextStyle(
                                fontFamily: AppTypography.uiFontFamily,
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Choose a file name and format to save your workbook.',
                              style: TextStyle(
                                fontFamily: AppTypography.uiFontFamily,
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 20),
                        color: AppColors.textSecondary,
                        onPressed: () => Navigator.of(context).pop(null),
                        tooltip: 'Cancel',
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // File Name Field
                  const Text(
                    'File name',
                    style: TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    key: const Key('save_as_filename_input'),
                    controller: _nameController,
                    autofocus: true,
                    style: const TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 13,
                      color: AppColors.textPrimary,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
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
                      errorBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(4),
                        borderSide: const BorderSide(color: AppColors.errorRed),
                      ),
                      focusedErrorBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(4),
                        borderSide: const BorderSide(
                          color: AppColors.errorRed,
                          width: 1.5,
                        ),
                      ),
                      errorText: _errorMessage,
                      errorMaxLines: 2,
                    ),
                    onChanged: _onNameChanged,
                    onSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: 16),

                  // Save as Type Field
                  const Text(
                    'Save as type',
                    style: TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.neutralBorder),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<SaveAsFormat>(
                        key: const Key('save_as_format_dropdown'),
                        value: _selectedFormat,
                        isExpanded: true,
                        items: SaveAsFormat.values.map((fmt) {
                          return DropdownMenuItem<SaveAsFormat>(
                            key: Key('save_as_format_item_${fmt.extension}'),
                            value: fmt,
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: fmt.badgeColor.withValues(
                                      alpha: 0.15,
                                    ),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                  child: Text(
                                    fmt.badgeText,
                                    style: TextStyle(
                                      fontFamily: AppTypography.uiFontFamily,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: fmt.badgeColor,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    fmt.label,
                                    style: const TextStyle(
                                      fontFamily: AppTypography.uiFontFamily,
                                      fontSize: 13,
                                      color: AppColors.textPrimary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: _onFormatChanged,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Format Info Callout
                  Container(
                    key: const Key('save_as_format_info_card'),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8F9FA),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFE9ECEF)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 16,
                          color: _selectedFormat.badgeColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _getFormatDescription(),
                            style: const TextStyle(
                              fontFamily: AppTypography.uiFontFamily,
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Action Buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        key: const Key('save_as_cancel_button'),
                        onPressed: () => Navigator.of(context).pop(null),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(
                            color: AppColors.neutralBorder,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(
                            fontFamily: AppTypography.uiFontFamily,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        key: const Key('save_as_save_button'),
                        onPressed: _errorMessage == null ? _submit : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          disabledBackgroundColor: AppColors.primary.withValues(
                            alpha: 0.4,
                          ),
                          foregroundColor: Colors.white,
                          disabledForegroundColor: Colors.white.withValues(
                            alpha: 0.7,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 22,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                          elevation: 0,
                        ),
                        child: const Text(
                          'Save',
                          style: TextStyle(
                            fontFamily: AppTypography.uiFontFamily,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
