import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/import_export/xlsx_service.dart';

/// Dialog displaying an honest summary of the exported XLSX workbook,
/// including counts of sheets, cells, formulas, preserved styles,
/// and explicit limitations if any exist.
class ExportSummaryDialog extends StatelessWidget {
  const ExportSummaryDialog({
    super.key,
    required this.summary,
    required this.fileName,
  });

  final XlsxExportSummary summary;
  final String fileName;

  static Future<void> show(
    BuildContext context, {
    required XlsxExportSummary summary,
    required String fileName,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) =>
          ExportSummaryDialog(summary: summary, fileName: fileName),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      backgroundColor: AppColors.canvasWhite,
      elevation: 8,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: Padding(
          padding: const EdgeInsets.all(22),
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
                        color: const Color(0xFF107C41).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Icon(
                        Icons.check_circle_outline,
                        color: Color(0xFF107C41),
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Excel Export Complete',
                            style: TextStyle(
                              fontFamily: AppTypography.uiFontFamily,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            fileName,
                            style: const TextStyle(
                              fontFamily: AppTypography.uiFontFamily,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF107C41),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      color: AppColors.textSecondary,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Export Statistics Table / List
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.recessedChrome,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.neutralBorder),
                  ),
                  child: Column(
                    children: [
                      _buildStatRow(
                        'Worksheets',
                        '${summary.totalSheets} sheets',
                      ),
                      const Divider(height: 12, color: AppColors.neutralBorder),
                      _buildStatRow(
                        'Total Cells',
                        '${summary.totalCells} cells',
                      ),
                      const Divider(height: 12, color: AppColors.neutralBorder),
                      _buildStatRow(
                        'Formulas Exported',
                        '${summary.totalFormulas} formulas',
                      ),
                      const Divider(height: 12, color: AppColors.neutralBorder),
                      _buildStatRow(
                        'Styled Cells',
                        '${summary.totalStyledCells} cells',
                      ),
                      if (summary.totalMergedRanges > 0) ...[
                        const Divider(
                          height: 12,
                          color: AppColors.neutralBorder,
                        ),
                        _buildStatRow(
                          'Merged Ranges',
                          '${summary.totalMergedRanges} ranges',
                        ),
                      ],
                      if (summary.totalFrozenPanes > 0) ...[
                        const Divider(
                          height: 12,
                          color: AppColors.neutralBorder,
                        ),
                        _buildStatRow(
                          'Freeze Panes',
                          '${summary.totalFrozenPanes} sheets',
                        ),
                      ],
                      if (summary.totalDataValidations > 0) ...[
                        const Divider(
                          height: 12,
                          color: AppColors.neutralBorder,
                        ),
                        _buildStatRow(
                          'Data Validations',
                          '${summary.totalDataValidations} rules',
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Preserved Features
                if (summary.preservedFeatures.isNotEmpty) ...[
                  const Text(
                    'Preserved Excel Features:',
                    style: TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    summary.preservedFeatures.join(' • '),
                    style: const TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 10,
                      color: AppColors.textSecondary,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // Limitations / Notice (Honest reporting)
                if (summary.limitations.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF8E1), // Warm amber background
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFFFD54F)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline,
                          color: Color(0xFFF57F17),
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Format Limitations',
                                style: TextStyle(
                                  fontFamily: AppTypography.uiFontFamily,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFFE65100),
                                ),
                              ),
                              const SizedBox(height: 2),
                              ...summary.limitations.map(
                                (lim) => Text(
                                  '• $lim',
                                  style: const TextStyle(
                                    fontFamily: AppTypography.uiFontFamily,
                                    fontSize: 10,
                                    color: Color(0xFF5D4037),
                                    height: 1.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // Action button
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF107C41),
                        foregroundColor: AppColors.canvasWhite,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      child: const Text(
                        'Done',
                        style: TextStyle(
                          fontFamily: AppTypography.uiFontFamily,
                          fontSize: 12,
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
    );
  }

  Widget _buildStatRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: AppTypography.uiFontFamily,
            fontSize: 11,
            color: AppColors.textSecondary,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontFamily: AppTypography.uiFontFamily,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
