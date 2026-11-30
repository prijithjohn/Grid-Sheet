import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../domain/cell/cell_coordinate.dart';
import '../../../domain/cell/cell_range.dart';

enum AccessibilitySeverity { error, warning, tip }

class AccessibilityIssue {
  final AccessibilitySeverity severity;
  final String category;
  final String title;
  final String description;
  final String recommendation;
  final CellCoordinate? coordinate;
  final CellRange? range;

  const AccessibilityIssue({
    required this.severity,
    required this.category,
    required this.title,
    required this.description,
    required this.recommendation,
    this.coordinate,
    this.range,
  });
}

/// Modal dialog providing comprehensive accessibility auditing for the active sheet.
class AccessibilityDialog extends StatefulWidget {
  const AccessibilityDialog({super.key, required this.state});

  final WorkbookState state;

  static Future<void> show(BuildContext context, WorkbookState state) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => AccessibilityDialog(state: state),
    );
  }

  @override
  State<AccessibilityDialog> createState() => _AccessibilityDialogState();
}

class _AccessibilityDialogState extends State<AccessibilityDialog> {
  final List<AccessibilityIssue> _issues = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _runAudit();
  }

  void _runAudit() {
    _issues.clear();
    final sheet = widget.state.activeWorksheet;

    // 1. Check Sheet Name
    if (RegExp(r'^Sheet\d+$', caseSensitive: false).hasMatch(sheet.name)) {
      _issues.add(
        AccessibilityIssue(
          severity: AccessibilitySeverity.tip,
          category: 'Names & Labels',
          title: 'Default sheet tab name ("${sheet.name}")',
          description: 'Screen reader users rely on descriptive sheet tab names to navigate workbooks.',
          recommendation: 'Right-click the sheet tab and rename it to describe its content (e.g. "Q1 Financials").',
        ),
      );
    }

    // 2. Check Merged Cells
    for (final mergedRange in sheet.mergedRanges) {
      _issues.add(
        AccessibilityIssue(
          severity: AccessibilitySeverity.warning,
          category: 'Sheet Structure',
          title: 'Merged cells at ${mergedRange.a1}',
          description: 'Merged cells can cause screen readers to announce content repeatedly or skip columns.',
          recommendation: 'Consider using Center Across Selection or normal formatting instead of merging cells.',
          range: mergedRange,
        ),
      );
    }

    // 3. Check Cell Contrast & Blank Headers
    int maxCol = -1;
    for (final cell in sheet.populatedCells) {
      final coord = cell.coordinate;
      if (coord.col > maxCol) maxCol = coord.col;

      final style = cell.style;
      final textColor = style.textColor;
      final fillColor = style.fillColor ?? 0xFFFFFFFF;

      final ratio = _calculateContrastRatio(textColor, fillColor);
      if (ratio < 3.0 && cell.formattedText.isNotEmpty) {
        _issues.add(
          AccessibilityIssue(
            severity: AccessibilitySeverity.error,
            category: 'Color & Contrast',
            title: 'Hard-to-read text contrast at ${coord.a1}',
            description:
                'Contrast ratio is ${ratio.toStringAsFixed(1)}:1, below the minimum recommendation of 4.5:1.',
            recommendation: 'Use darker text or a lighter cell fill to ensure text is legible.',
            coordinate: coord,
          ),
        );
      }
    }

    // 4. Check for Blank Headers in Top Row
    if (sheet.populatedCells.isNotEmpty && maxCol >= 1) {
      for (int c = 0; c <= maxCol; c++) {
        final topCell = sheet.getCell(CellCoordinate(0, c));
        if (topCell == null || topCell.formattedText.isEmpty) {
          // Check if column has data below
          bool hasDataBelow = false;
          for (int r = 1; r < 20; r++) {
            if (sheet.getCell(CellCoordinate(r, c))?.formattedText.isNotEmpty ??
                false) {
              hasDataBelow = true;
              break;
            }
          }
          if (hasDataBelow) {
            _issues.add(
              AccessibilityIssue(
                severity: AccessibilitySeverity.warning,
                category: 'Sheet Structure',
                title: 'Missing header at ${CellCoordinate(0, c).a1}',
                description: 'Column has data cells below row 1 but lacks a header cell in row 1.',
                recommendation: 'Add a descriptive header in row 1 to identify the column for assistive tools.',
                coordinate: CellCoordinate(0, c),
              ),
            );
          }
        }
      }
    }

    setState(() {
      _isLoading = false;
    });
  }

  double _calculateContrastRatio(int color1, int color2) {
    final l1 = _relativeLuminance(color1);
    final l2 = _relativeLuminance(color2);
    final lighter = math.max(l1, l2);
    final darker = math.min(l1, l2);
    return (lighter + 0.05) / (darker + 0.05);
  }

  double _relativeLuminance(int color) {
    double transform(int c) {
      final s = c / 255.0;
      return s <= 0.03928
          ? s / 12.92
          : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
    }

    final r = transform((color >> 16) & 0xFF);
    final g = transform((color >> 8) & 0xFF);
    final b = transform(color & 0xFF);
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
  }

  void _navigateToIssue(AccessibilityIssue issue) {
    if (issue.coordinate != null) {
      widget.state.selectCell(issue.coordinate!);
    } else if (issue.range != null) {
      widget.state.selectRange(issue.range!);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      backgroundColor: AppColors.canvasWhite,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 600),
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
                    Icons.accessibility_new,
                    color: AppColors.primaryContainer,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'Accessibility Checker',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.refresh, size: 20),
                    tooltip: 'Re-scan worksheet',
                    onPressed: _runAudit,
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (_isLoading)
                const Center(child: CircularProgressIndicator())
              else if (_issues.isEmpty)
                _buildCleanView()
              else
                _buildIssuesList(),

              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryContainer,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCleanView() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.canvasWhite,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.neutralBorder),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.check_circle_outline,
            color: AppColors.excelGreen,
            size: 40,
          ),
          SizedBox(height: 12),
          Text(
            'No accessibility issues found.',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'People using screen readers and high contrast should not have difficulty reading this worksheet.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildIssuesList() {
    final errors = _issues
        .where((i) => i.severity == AccessibilitySeverity.error)
        .length;
    final warnings = _issues
        .where((i) => i.severity == AccessibilitySeverity.warning)
        .length;
    final tips = _issues
        .where((i) => i.severity == AccessibilitySeverity.tip)
        .length;

    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (errors > 0) ...[
                _buildBadge(
                  Icons.error,
                  Colors.red,
                  '$errors Error${errors > 1 ? 's' : ''}',
                ),
                const SizedBox(width: 8),
              ],
              if (warnings > 0) ...[
                _buildBadge(
                  Icons.warning,
                  Colors.amber.shade800,
                  '$warnings Warning${warnings > 1 ? 's' : ''}',
                ),
                const SizedBox(width: 8),
              ],
              if (tips > 0) ...[
                _buildBadge(
                  Icons.info,
                  Colors.blue,
                  '$tips Tip${tips > 1 ? 's' : ''}',
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ListView.separated(
              itemCount: _issues.length,
              separatorBuilder: (ctx, index) => const Divider(height: 1),
              itemBuilder: (ctx, i) {
                final issue = _issues[i];
                return ListTile(
                  dense: true,
                  leading: _buildSeverityIcon(issue.severity),
                  title: Text(
                    issue.title,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        issue.description,
                        style: const TextStyle(fontSize: 11),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Fix: ${issue.recommendation}',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.blue.shade800,
                        ),
                      ),
                    ],
                  ),
                  trailing: (issue.coordinate != null || issue.range != null)
                      ? const Icon(Icons.arrow_forward_ios, size: 12)
                      : null,
                  onTap: () => _navigateToIssue(issue),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBadge(IconData icon, Color color, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSeverityIcon(AccessibilitySeverity severity) {
    switch (severity) {
      case AccessibilitySeverity.error:
        return const Icon(Icons.error, color: Colors.red, size: 18);
      case AccessibilitySeverity.warning:
        return Icon(Icons.warning, color: Colors.amber.shade800, size: 18);
      case AccessibilitySeverity.tip:
        return const Icon(Icons.info, color: Colors.blue, size: 18);
    }
  }
}
