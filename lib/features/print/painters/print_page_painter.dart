import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/domain.dart';

/// CustomPainter rendering a single printed page of a worksheet onto canvas.
class PrintPagePainter extends CustomPainter {
  final Worksheet worksheet;
  final PageSetupModel setup;
  final PrintPageSlice slice;
  final int totalPages;
  final double displayScale;

  PrintPagePainter({
    required this.worksheet,
    required this.setup,
    required this.slice,
    required this.totalPages,
    this.displayScale = 1.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(displayScale, displayScale);

    final layout = PrintPageLayout(setup);
    final marginRect = Rect.fromLTRB(
      setup.marginInsets.left,
      setup.marginInsets.top,
      setup.pageWidth - setup.marginInsets.right,
      setup.pageHeight - setup.marginInsets.bottom,
    );

    // Top document header: Sheet name & Date
    _drawPageHeader(canvas, marginRect);

    // Bottom document footer: Page X of Y
    _drawPageFooter(canvas, marginRect);

    // Clip to printable bounds
    canvas.save();
    canvas.clipRect(
      Rect.fromLTWH(
        layout.contentLeft,
        layout.contentTop,
        layout.contentWidth,
        layout.contentHeight,
      ),
    );

    canvas.translate(layout.contentLeft, layout.contentTop);
    canvas.scale(slice.scale, slice.scale);

    final headerColWidth = layout.rowHeadingWidth;
    final headerRowHeight = layout.columnHeadingHeight;

    final gridlinePaint = Paint()
      ..color = const Color(0xFFD0D7DE)
      ..strokeWidth = 0.5
      ..style = PaintingStyle.stroke;

    final headerBgPaint = Paint()
      ..color = const Color(0xFFF6F8FA)
      ..style = PaintingStyle.fill;

    // A. Column Headings
    if (setup.showHeadings) {
      // Corner header cell
      canvas.drawRect(
        Rect.fromLTWH(0, 0, headerColWidth, headerRowHeight),
        headerBgPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(0, 0, headerColWidth, headerRowHeight),
        gridlinePaint,
      );

      double colX = headerColWidth;
      for (int c = slice.startCol; c <= slice.endCol; c++) {
        final w = worksheet.getColumnWidth(c);
        final colRect = Rect.fromLTWH(colX, 0, w, headerRowHeight);
        canvas.drawRect(colRect, headerBgPaint);
        canvas.drawRect(colRect, gridlinePaint);

        final colLetter = CellCoordinate.columnToLetters(c);
        _drawAlignedText(
          canvas,
          colLetter,
          colRect,
          isBold: true,
          fontSize: 10,
          color: const Color(0xFF57606A),
          align: TextAlign.center,
        );
        colX += w;
      }
    }

    // B. Rows & Cells
    double curY = headerRowHeight;
    for (int r = slice.startRow; r <= slice.endRow; r++) {
      final rowH = worksheet.getRowHeight(r);

      // Row Heading
      if (setup.showHeadings) {
        final rowHeaderRect = Rect.fromLTWH(0, curY, headerColWidth, rowH);
        canvas.drawRect(rowHeaderRect, headerBgPaint);
        canvas.drawRect(rowHeaderRect, gridlinePaint);

        _drawAlignedText(
          canvas,
          '${r + 1}',
          rowHeaderRect,
          isBold: true,
          fontSize: 10,
          color: const Color(0xFF57606A),
          align: TextAlign.center,
        );
      }

      double curX = headerColWidth;
      for (int c = slice.startCol; c <= slice.endCol; c++) {
        final colW = worksheet.getColumnWidth(c);
        final cellRect = Rect.fromLTWH(curX, curY, colW, rowH);
        final coord = CellCoordinate(r, c);
        final cell = worksheet.getCell(coord);
        final effectiveStyle = worksheet.getEffectiveStyle(coord);

        // Fill background
        if (effectiveStyle.fillColor != null) {
          final fillPaint = Paint()
            ..color = Color(effectiveStyle.fillColor!)
            ..style = PaintingStyle.fill;
          canvas.drawRect(cellRect, fillPaint);
        }

        // Gridlines
        if (setup.showGridlines) {
          canvas.drawRect(cellRect, gridlinePaint);
        }
        _drawCellBorders(canvas, effectiveStyle.borders, cellRect);

        // Cell content
        if (cell != null && cell.formattedText.isNotEmpty) {
          final textColor = Color(effectiveStyle.textColor);

          _drawAlignedText(
            canvas,
            cell.formattedText,
            cellRect.deflate(3),
            isBold: effectiveStyle.isBold,
            isItalic: effectiveStyle.isItalic,
            fontSize: effectiveStyle.fontSize.clamp(8.0, 14.0),
            color: textColor,
            align:
                effectiveStyle.horizontalAlignment ==
                    CellHorizontalAlignment.center
                ? TextAlign.center
                : (effectiveStyle.horizontalAlignment ==
                          CellHorizontalAlignment.right
                      ? TextAlign.right
                      : TextAlign.left),
          );
        }

        curX += colW;
      }
      curY += rowH;
    }

    canvas.restore();
    canvas.restore();
  }

  void _drawPageHeader(Canvas canvas, Rect marginRect) {
    // Sheet name top left
    _drawText(
      canvas,
      worksheet.name,
      Offset(marginRect.left, marginRect.top),
      isBold: true,
      fontSize: 11,
      color: const Color(0xFF24292F),
    );

    // Current Date top right
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final textPainter = TextPainter(
      text: TextSpan(
        text: dateStr,
        style: const TextStyle(
          fontFamily: AppTypography.monoFontFamily,
          fontSize: 10,
          color: Color(0xFF57606A),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    textPainter.paint(
      canvas,
      Offset(marginRect.right - textPainter.width, marginRect.top),
    );
  }

  void _drawPageFooter(Canvas canvas, Rect marginRect) {
    final footerStr = 'Page ${slice.pageIndex + 1} of $totalPages';
    final textPainter = TextPainter(
      text: TextSpan(
        text: footerStr,
        style: const TextStyle(
          fontFamily: AppTypography.monoFontFamily,
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: Color(0xFF57606A),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final x = marginRect.left + (marginRect.width - textPainter.width) / 2;
    final y = marginRect.bottom - textPainter.height;
    textPainter.paint(canvas, Offset(x, y));
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset offset, {
    bool isBold = false,
    bool isItalic = false,
    double fontSize = 11,
    Color color = AppColors.textPrimary,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: AppTypography.uiFontFamily,
          fontSize: fontSize,
          fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
          fontStyle: isItalic ? FontStyle.italic : FontStyle.normal,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, offset);
  }

  void _drawAlignedText(
    Canvas canvas,
    String text,
    Rect rect, {
    bool isBold = false,
    bool isItalic = false,
    double fontSize = 11,
    Color color = AppColors.textPrimary,
    TextAlign align = TextAlign.left,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: AppTypography.uiFontFamily,
          fontSize: fontSize,
          fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
          fontStyle: isItalic ? FontStyle.italic : FontStyle.normal,
          color: color,
        ),
      ),
      textAlign: align,
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '...',
    )..layout(maxWidth: rect.width);

    double x = rect.left;
    if (align == TextAlign.center) {
      x = rect.left + (rect.width - painter.width) / 2;
    } else if (align == TextAlign.right) {
      x = rect.right - painter.width;
    }

    final y = rect.top + (rect.height - painter.height) / 2;
    painter.paint(canvas, Offset(x, y));
  }

  void _drawCellBorders(Canvas canvas, CellBorders borders, Rect rect) {
    void drawSide(CellBorderSide side, Offset start, Offset end) {
      if (side.style == CellBorderStyle.none) return;
      final paint = Paint()
        ..color = Color(side.color)
        ..strokeWidth = switch (side.style) {
          CellBorderStyle.medium => 2,
          CellBorderStyle.thick || CellBorderStyle.doubleBorder => 3,
          _ => 1,
        };
      canvas.drawLine(start, end, paint);
      if (side.style == CellBorderStyle.doubleBorder) {
        const inset = 2.0;
        if (start.dx == end.dx) {
          canvas.drawLine(
            Offset(start.dx + inset, start.dy),
            Offset(end.dx + inset, end.dy),
            paint,
          );
        } else {
          canvas.drawLine(
            Offset(start.dx, start.dy + inset),
            Offset(end.dx, end.dy + inset),
            paint,
          );
        }
      }
    }

    drawSide(borders.top, rect.topLeft, rect.topRight);
    drawSide(borders.right, rect.topRight, rect.bottomRight);
    drawSide(borders.bottom, rect.bottomLeft, rect.bottomRight);
    drawSide(borders.left, rect.topLeft, rect.bottomLeft);
  }

  @override
  bool shouldRepaint(covariant PrintPagePainter oldDelegate) {
    return oldDelegate.worksheet != worksheet ||
        oldDelegate.setup != setup ||
        oldDelegate.slice != slice ||
        oldDelegate.totalPages != totalPages ||
        oldDelegate.displayScale != displayScale;
  }
}
