import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../core/theme/app_typography.dart';
import '../../domain/domain.dart';

/// Accurate text metric measurer and dimension auto-sizer for spreadsheet rows and columns.
class WorksheetAutoSizer {
  WorksheetAutoSizer._();

  /// Vertical padding in logical pixels added to cell text (top: 2, bottom: 2).
  static const double cellVerticalPadding = 4.0;

  /// Horizontal padding in logical pixels added to cell text (left: 4, right: 4 + 4 border margin).
  static const double cellHorizontalPadding = 12.0;

  /// Calculates the required height for row [rowIndex] based on all populated cells.
  ///
  /// Returns at least [Worksheet.defaultRowHeight] (20.0).
  static double calculateAutoRowHeight(Worksheet worksheet, int rowIndex) {
    final rowCells = worksheet.getRowCells(rowIndex);
    if (rowCells.isEmpty) return Worksheet.defaultRowHeight;

    double maxContentHeight = Worksheet.defaultRowHeight;

    for (final entry in rowCells.entries) {
      final colIndex = entry.key;
      final cell = entry.value;
      if (cell.isEmpty && cell.style.fontSize <= 11.0) continue;

      final text = cell.formattedText;
      final fontSize = cell.style.fontSize;
      final fontFamily = AppTypography.resolveFontFamily(cell.style.fontFamily);
      final fallbacks = AppTypography.getFallbacksForFamily(fontFamily);
      final isBold = cell.style.isBold;
      final isItalic = cell.style.isItalic;
      final isWrapped = cell.style.isWrapped;

      final textSpan = TextSpan(
        text: text.isEmpty ? 'M' : text,
        style: TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fallbacks,
          fontSize: fontSize,
          fontWeight: isBold ? FontWeight.w700 : FontWeight.w400,
          fontStyle: isItalic ? FontStyle.italic : FontStyle.normal,
        ),
      );

      final colWidth = worksheet.getColumnWidth(colIndex);
      final maxWidth = isWrapped
          ? math.max(10.0, colWidth - 8.0)
          : double.infinity;

      final textPainter = TextPainter(
        text: textSpan,
        textDirection: TextDirection.ltr,
        maxLines: isWrapped ? null : (text.contains('\n') ? null : 1),
      )..layout(maxWidth: maxWidth);

      final cellHeight = (textPainter.height + cellVerticalPadding)
          .ceilToDouble();
      if (cellHeight > maxContentHeight) {
        maxContentHeight = cellHeight;
      }
    }

    return math.max(Worksheet.defaultRowHeight, maxContentHeight);
  }

  /// Automatically updates the height of row [rowIndex] unless it has been manually resized by the user.
  ///
  /// If the required height matches or is less than the default, any custom height override is removed
  /// to ensure shrinking occurs immediately when font size or text length is reduced.
  static void autoRecalculateRowHeight(Worksheet worksheet, int rowIndex) {
    if (worksheet.isRowManuallyResized(rowIndex)) return;

    final neededHeight = calculateAutoRowHeight(worksheet, rowIndex);
    if (neededHeight > Worksheet.defaultRowHeight) {
      worksheet.setRowHeight(rowIndex, neededHeight);
    } else {
      worksheet.resetRowHeight(rowIndex);
    }
  }

  /// Calculates the optimal width for column [colIndex] by measuring all populated cells.
  ///
  /// Returns at least [Worksheet.minColumnWidth].
  static double calculateAutoColWidth(Worksheet worksheet, int colIndex) {
    final colCells = worksheet.getColumnCells(colIndex);
    if (colCells.isEmpty) return Worksheet.defaultColumnWidth;

    double maxContentWidth = Worksheet.minColumnWidth;

    for (final cell in colCells) {
      final text = cell.formattedText;
      if (text.isEmpty) continue;

      final fontSize = cell.style.fontSize;
      final fontFamily = AppTypography.resolveFontFamily(cell.style.fontFamily);
      final fallbacks = AppTypography.getFallbacksForFamily(fontFamily);
      final isBold = cell.style.isBold;
      final isItalic = cell.style.isItalic;

      // Handle multiline text: measure longest line
      final lines = text.split('\n');
      for (final line in lines) {
        final textSpan = TextSpan(
          text: line,
          style: TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fallbacks,
            fontSize: fontSize,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w400,
            fontStyle: isItalic ? FontStyle.italic : FontStyle.normal,
          ),
        );

        final textPainter = TextPainter(
          text: textSpan,
          textDirection: TextDirection.ltr,
        )..layout();

        final cellWidth = (textPainter.width + cellHorizontalPadding)
            .ceilToDouble();
        if (cellWidth > maxContentWidth) {
          maxContentWidth = cellWidth;
        }
      }
    }

    return math.max(Worksheet.minColumnWidth, maxContentWidth);
  }

  /// Resizes column [colIndex] to perfectly fit its content and recalculates any affected wrapped rows.
  static void autoFitColumn(Worksheet worksheet, int colIndex) {
    final width = calculateAutoColWidth(worksheet, colIndex);
    worksheet.setColumnWidth(colIndex, width);
    worksheet.setColManuallyResized(colIndex, false);

    // Any wrapped cells in this column may have changed row height
    final colCells = worksheet.getColumnCells(colIndex);
    for (final cell in colCells) {
      if (cell.style.isWrapped) {
        autoRecalculateRowHeight(worksheet, cell.coordinate.row);
      }
    }
  }

  /// Auto-fits row [rowIndex] to its content, clearing any manual resize flag.
  static void autoFitRow(Worksheet worksheet, int rowIndex) {
    worksheet.setRowManuallyResized(rowIndex, false);
    autoRecalculateRowHeight(worksheet, rowIndex);
  }
}
