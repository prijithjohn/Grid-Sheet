import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/persistence/file_persistence_service.dart';

/// Supported download formats in Grid Sheet.
enum DownloadFormat {
  /// Native Grid Sheet format (.gsheet).
  gsheet,

  /// Genuine Microsoft Excel Open XML format (.xlsx).
  xlsx,
}

/// Dialog presenting the two primary download options:
/// 1. Grid Sheet Workbook (.gsheet) - Native
/// 2. Microsoft Excel Workbook (.xlsx) - Standard Open XML
class DownloadFormatDialog extends StatelessWidget {
  const DownloadFormatDialog({
    super.key,
    required this.state,
    this.onSelectFormat,
  });

  final WorkbookState state;
  final ValueChanged<DownloadFormat>? onSelectFormat;

  static Future<DownloadFormat?> show(
    BuildContext context, {
    required WorkbookState state,
  }) {
    return showDialog<DownloadFormat>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => DownloadFormatDialog(state: state),
    );
  }

  @override
  Widget build(BuildContext context) {
    final baseTitle = state.title.isNotEmpty ? state.title : 'Workbook';
    final gsheetName = formatWorkbookFileName(
      baseTitle,
      targetFormat: 'gsheet',
    );
    final xlsxName = formatWorkbookFileName(baseTitle, targetFormat: 'xlsx');

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      backgroundColor: AppColors.canvasWhite,
      elevation: 8,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580),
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
                        Icons.download_outlined,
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
                            'Download Workbook',
                            style: TextStyle(
                              fontFamily: AppTypography.uiFontFamily,
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Choose the format that best fits your workflow.',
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
                      onPressed: () => Navigator.of(context).pop(),
                      tooltip: 'Close',
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Option 1: Microsoft Excel Workbook (.xlsx)
                _buildFormatOptionCard(
                  context: context,
                  key: const Key('download_option_xlsx_card'),
                  format: DownloadFormat.xlsx,
                  title: 'Microsoft Excel Workbook (.xlsx)',
                  extensionBadge: '.xlsx',
                  description:
                      'Standard Excel Open XML format. Compatible with Microsoft Excel, '
                      'Google Sheets, and LibreOffice Calc.',
                  recommendedFor:
                      'Sharing, external reporting, and opening in Excel.',
                  icon: Icons.table_view_outlined,
                  accentColor: const Color(0xFF107C41), // Excel green
                  previewFileName: xlsxName,
                  isRecommended: true,
                ),

                const SizedBox(height: 14),

                // Option 2: Grid Sheet Workbook (.gsheet)
                _buildFormatOptionCard(
                  context: context,
                  key: const Key('download_option_gsheet_card'),
                  format: DownloadFormat.gsheet,
                  title: 'Grid Sheet Workbook (.gsheet)',
                  extensionBadge: '.gsheet',
                  description:
                      'Native Grid Sheet format. Preserves all Grid Sheet-specific '
                      'features, formatting, and metadata.',
                  recommendedFor:
                      'Continuing work in Grid Sheet with 100% fidelity.',
                  icon: Icons.grid_on_outlined,
                  accentColor: AppColors.primary,
                  previewFileName: gsheetName,
                  isRecommended: false,
                ),

                const SizedBox(height: 20),

                // Bottom Cancel button
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.neutralBorder),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          fontFamily: AppTypography.uiFontFamily,
                          color: AppColors.textPrimary,
                          fontSize: 12,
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
    );
  }

  Widget _buildFormatOptionCard({
    required BuildContext context,
    required Key key,
    required DownloadFormat format,
    required String title,
    required String extensionBadge,
    required String description,
    required String recommendedFor,
    required IconData icon,
    required Color accentColor,
    required String previewFileName,
    required bool isRecommended,
  }) {
    return InkWell(
      key: key,
      onTap: () {
        if (onSelectFormat != null) {
          onSelectFormat!(format);
        } else {
          Navigator.of(context).pop(format);
        }
      },
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.canvasWhite,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isRecommended
                ? accentColor.withValues(alpha: 0.5)
                : AppColors.neutralBorder,
            width: isRecommended ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Format Icon
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(icon, color: accentColor, size: 24),
            ),
            const SizedBox(width: 14),

            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontFamily: AppTypography.uiFontFamily,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          extensionBadge,
                          style: TextStyle(
                            fontFamily: AppTypography.uiFontFamily,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: accentColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: const TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 11,
                      color: AppColors.textSecondary,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Text(
                        'Best for: ',
                        style: TextStyle(
                          fontFamily: AppTypography.uiFontFamily,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          recommendedFor,
                          style: const TextStyle(
                            fontFamily: AppTypography.uiFontFamily,
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Output: $previewFileName',
                    style: const TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 10,
                      fontStyle: FontStyle.italic,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 8),
            // Download Action Indicator
            Icon(
              Icons.chevron_right,
              color: AppColors.textSecondary.withValues(alpha: 0.6),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
