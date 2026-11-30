import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/domain.dart';

/// High-performance CustomPainter rendering visible grid cells, gridlines, and cell values.
class GridPainter extends CustomPainter {
  GridPainter({
    required this.worksheet,
    required this.scrollX,
    required this.scrollY,
    required this.viewportWidth,
    required this.viewportHeight,
    this.showGridlines = true,
    this.traceCoordinates = const [],
    this.selectedCoordinate,
    this.traceTowardsSelection = false,
    this.findMatches = const [],
    this.currentFindMatch,
  }) : _worksheetVersion = worksheet.version,
       _showFormulas = worksheet.showFormulas;

  final Worksheet worksheet;
  final double scrollX;
  final double scrollY;
  final double viewportWidth;
  final double viewportHeight;
  final bool showGridlines;
  final List<CellCoordinate> traceCoordinates;
  final CellCoordinate? selectedCoordinate;
  final bool traceTowardsSelection;
  final List<CellCoordinate> findMatches;
  final CellCoordinate? currentFindMatch;
  final int _worksheetVersion;
  final bool _showFormulas;

  @override
  void paint(Canvas canvas, Size size) {
    // Clip to viewport
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width, size.height));

    final gridlinePaint = Paint()
      ..color = AppColors.gridline
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final frozenCols = worksheet.frozenCols;
    final frozenRows = worksheet.frozenRows;

    final frozenWidth = worksheet.getColumnOffset(frozenCols);
    final frozenHeight = worksheet.getRowOffset(frozenRows);

    // Calculate visible columns (0-indexed)
    final visibleCols = <int, double>{};
    for (int c = 0; c < frozenCols; c++) {
      visibleCols[c] = worksheet.getColumnOffset(c);
    }

    int startCol = worksheet.getColumnAtOffset(scrollX + frozenWidth);
    if (startCol < frozenCols) startCol = frozenCols;
    double currentX = worksheet.getColumnOffset(startCol);
    int col = startCol;
    while (currentX < scrollX + viewportWidth && col < CellCoordinate.maxCols) {
      final colWidth = worksheet.getColumnWidth(col);
      if (currentX + colWidth >= scrollX + frozenWidth) {
        visibleCols[col] = currentX - scrollX;
      }
      currentX += colWidth;
      col++;
    }

    // Calculate visible rows (0-indexed)
    final visibleRows = <int, double>{};
    for (int r = 0; r < frozenRows; r++) {
      final h = worksheet.getRowHeight(r);
      if (h > 0) {
        visibleRows[r] = worksheet.getRowOffset(r);
      }
    }

    int startRow = worksheet.getRowAtOffset(scrollY + frozenHeight);
    if (startRow < frozenRows) startRow = frozenRows;
    double currentY = worksheet.getRowOffset(startRow);
    int row = startRow;
    while (currentY < scrollY + viewportHeight &&
        row < CellCoordinate.maxRows) {
      final rowHeight = worksheet.getRowHeight(row);
      if (rowHeight > 0 && currentY + rowHeight >= scrollY + frozenHeight) {
        visibleRows[row] = currentY - scrollY;
      }
      currentY += rowHeight;
      row++;
    }

    // Determine visible column & row range to detect intersecting merged cells
    final visibleMergedRanges = <CellRange>[];
    if (worksheet.mergedRanges.isNotEmpty &&
        visibleCols.isNotEmpty &&
        visibleRows.isNotEmpty) {
      final minCol = visibleCols.keys.first;
      final maxCol = visibleCols.keys.last;
      final minRow = visibleRows.keys.first;
      final maxRow = visibleRows.keys.last;
      for (final m in worksheet.mergedRanges) {
        if (m.rightCol >= minCol &&
            m.leftCol <= maxCol &&
            m.bottomRow >= minRow &&
            m.topRow <= maxRow) {
          visibleMergedRanges.add(m);
        }
      }
    }

    CellRange? getMergedRangeFor(int r, int c) {
      for (final m in visibleMergedRanges) {
        if (r >= m.topRow &&
            r <= m.bottomRow &&
            c >= m.leftCol &&
            c <= m.rightCol) {
          return m;
        }
      }
      return null;
    }

    Rect getMergedRect(CellRange m) {
      final startCol = m.leftCol;
      final endCol = m.rightCol;
      final startRow = m.topRow;
      final endRow = m.bottomRow;

      final x = worksheet.getColumnOffset(startCol);
      double width = 0;
      for (int c = startCol; c <= endCol; c++) {
        width += worksheet.getColumnWidth(c);
      }

      final y = worksheet.getRowOffset(startRow);
      double height = 0;
      for (int r = startRow; r <= endRow; r++) {
        height += worksheet.getRowHeight(r);
      }

      final offsetX = startCol < frozenCols ? x : x - scrollX;
      final offsetY = startRow < frozenRows ? y : y - scrollY;

      return Rect.fromLTWH(offsetX, offsetY, width, height);
    }

    void renderUnmergedCellBackground(
      int rowIdx,
      int colIdx,
      double startX,
      double startY,
    ) {
      final colWidth = worksheet.getColumnWidth(colIdx);
      final rowHeight = worksheet.getRowHeight(rowIdx);
      if (rowHeight <= 0) return;

      final cellRect = Rect.fromLTWH(startX, startY, colWidth, rowHeight);
      final coord = CellCoordinate(rowIdx, colIdx);
      final effectiveStyle = worksheet.getEffectiveStyle(coord);
      final isFrozen = rowIdx < frozenRows || colIdx < frozenCols;

      if (effectiveStyle.fillColor != null) {
        final fillPaint = Paint()
          ..color = Color(effectiveStyle.fillColor!)
          ..style = PaintingStyle.fill;
        canvas.drawRect(cellRect, fillPaint);
      } else if (isFrozen) {
        final bgPaint = Paint()
          ..color = AppColors.canvasWhite
          ..style = PaintingStyle.fill;
        canvas.drawRect(cellRect, bgPaint);
      }
    }

    void renderMergedBackground(CellRange m) {
      final renderRect = getMergedRect(m);
      final anchorCoord = CellCoordinate(m.topRow, m.leftCol);
      final anchorStyle = worksheet.getEffectiveStyle(anchorCoord);
      final isFrozen = m.topRow < frozenRows || m.leftCol < frozenCols;

      if (anchorStyle.fillColor != null) {
        final fillPaint = Paint()
          ..color = Color(anchorStyle.fillColor!)
          ..style = PaintingStyle.fill;
        canvas.drawRect(renderRect, fillPaint);
      } else if (isFrozen) {
        final bgPaint = Paint()
          ..color = AppColors.canvasWhite
          ..style = PaintingStyle.fill;
        canvas.drawRect(renderRect, bgPaint);
      }
    }

    void renderGridlinesForCell(
      int rowIdx,
      int colIdx,
      double startX,
      double startY,
      CellRange? m,
    ) {
      final colWidth = worksheet.getColumnWidth(colIdx);
      final rowHeight = worksheet.getRowHeight(rowIdx);
      if (rowHeight <= 0) return;

      final drawBottomGridline = m == null || rowIdx == m.bottomRow;
      final drawRightGridline = m == null || colIdx == m.rightCol;

      if (showGridlines && drawBottomGridline) {
        canvas.drawLine(
          Offset(startX, startY + rowHeight),
          Offset(startX + colWidth, startY + rowHeight),
          gridlinePaint,
        );
      }
      if (showGridlines && drawRightGridline) {
        canvas.drawLine(
          Offset(startX + colWidth, startY),
          Offset(startX + colWidth, startY + rowHeight),
          gridlinePaint,
        );
      }
    }

    void renderUnmergedCellContent(
      int rowIdx,
      int colIdx,
      double startX,
      double startY,
    ) {
      final colWidth = worksheet.getColumnWidth(colIdx);
      final rowHeight = worksheet.getRowHeight(rowIdx);
      if (rowHeight <= 0) return;

      final cellRect = Rect.fromLTWH(startX, startY, colWidth, rowHeight);
      final coord = CellCoordinate(rowIdx, colIdx);
      final cell = worksheet.getCell(coord);
      final effectiveStyle = worksheet.getEffectiveStyle(coord);

      // Visual match highlight for Find & Replace operations
      if (findMatches.isNotEmpty && findMatches.contains(coord)) {
        final isCurrent = coord == currentFindMatch;
        final highlightPaint = Paint()
          ..color = isCurrent
              ? const Color(0x66FFB300)
              : const Color(0x33FFE082)
          ..style = PaintingStyle.fill;
        canvas.drawRect(cellRect, highlightPaint);
        if (isCurrent) {
          final borderPaint = Paint()
            ..color = const Color(0xFFFF8F00)
            ..strokeWidth = 2.0
            ..style = PaintingStyle.stroke;
          canvas.drawRect(cellRect.deflate(1.0), borderPaint);
        }
      }

      if (cell != null && _displayText(cell).isNotEmpty) {
        _drawCellText(canvas, cell, effectiveStyle, cellRect, rowIdx, colIdx);
      }
      if (cell != null && cell.style.borders != CellBorders.none) {
        _drawCellBorders(canvas, cell.style.borders, cellRect);
      }
      if (worksheet.getNote(coord) != null) {
        _drawNoteIndicator(canvas, cellRect);
      }
      if (worksheet.getComment(coord) != null) {
        _drawCommentIndicator(canvas, cellRect);
      }
    }

    void renderMergedCellContent(CellRange m) {
      final renderRect = getMergedRect(m);
      final anchorCoord = CellCoordinate(m.topRow, m.leftCol);
      final anchorCell = worksheet.getCell(anchorCoord);
      final anchorStyle = worksheet.getEffectiveStyle(anchorCoord);

      if (anchorCell != null && _displayText(anchorCell).isNotEmpty) {
        _drawCellText(
          canvas,
          anchorCell,
          anchorStyle,
          renderRect,
          m.topRow,
          m.leftCol,
        );
      }
      if (anchorCell != null && anchorCell.style.borders != CellBorders.none) {
        _drawCellBorders(canvas, anchorCell.style.borders, renderRect);
      }
      if (worksheet.getNote(anchorCoord) != null) {
        _drawNoteIndicator(canvas, renderRect);
      }
      if (worksheet.getComment(anchorCoord) != null) {
        _drawCommentIndicator(canvas, renderRect);
      }
    }

    // Separate visible merged ranges into scrolled body and frozen
    final scrolledMergedRanges = <CellRange>[];
    final frozenMergedRanges = <CellRange>[];
    for (final m in visibleMergedRanges) {
      if (m.topRow < frozenRows || m.leftCol < frozenCols) {
        frozenMergedRanges.add(m);
      } else {
        scrolledMergedRanges.add(m);
      }
    }

    final hasFrozen = frozenCols > 0 || frozenRows > 0;

    // -------------------------------------------------------------------------
    // 1. Scrolled body cells
    // -------------------------------------------------------------------------
    if (hasFrozen) {
      canvas.save();
      canvas.clipRect(
        Rect.fromLTWH(
          frozenWidth,
          frozenHeight,
          viewportWidth - frozenWidth,
          viewportHeight - frozenHeight,
        ),
      );
    }

    // 1A. Scrolled body backgrounds: unmerged cells
    for (final colEntry in visibleCols.entries) {
      if (colEntry.key < frozenCols) continue;
      for (final rowEntry in visibleRows.entries) {
        if (rowEntry.key < frozenRows) continue;
        final m = getMergedRangeFor(rowEntry.key, colEntry.key);
        if (m == null) {
          renderUnmergedCellBackground(
            rowEntry.key,
            colEntry.key,
            colEntry.value,
            rowEntry.value,
          );
        }
      }
    }

    // 1B. Scrolled body backgrounds: merged cells
    for (final m in scrolledMergedRanges) {
      renderMergedBackground(m);
    }

    // 1C. Scrolled body gridlines
    for (final colEntry in visibleCols.entries) {
      if (colEntry.key < frozenCols) continue;
      for (final rowEntry in visibleRows.entries) {
        if (rowEntry.key < frozenRows) continue;
        final m = getMergedRangeFor(rowEntry.key, colEntry.key);
        renderGridlinesForCell(
          rowEntry.key,
          colEntry.key,
          colEntry.value,
          rowEntry.value,
          m,
        );
      }
    }

    // 1D. Scrolled body cell contents: unmerged cells
    for (final colEntry in visibleCols.entries) {
      if (colEntry.key < frozenCols) continue;
      for (final rowEntry in visibleRows.entries) {
        if (rowEntry.key < frozenRows) continue;
        final m = getMergedRangeFor(rowEntry.key, colEntry.key);
        if (m == null) {
          renderUnmergedCellContent(
            rowEntry.key,
            colEntry.key,
            colEntry.value,
            rowEntry.value,
          );
        }
      }
    }

    // 1E. Scrolled body cell contents & borders: merged cells
    for (final m in scrolledMergedRanges) {
      renderMergedCellContent(m);
    }

    if (hasFrozen) {
      canvas.restore();
    }

    // -------------------------------------------------------------------------
    // 2. Frozen rows and columns on top
    // -------------------------------------------------------------------------
    if (hasFrozen) {
      // 2A. Frozen cell backgrounds: unmerged cells
      for (final colEntry in visibleCols.entries) {
        for (final rowEntry in visibleRows.entries) {
          if (colEntry.key < frozenCols || rowEntry.key < frozenRows) {
            final m = getMergedRangeFor(rowEntry.key, colEntry.key);
            if (m == null) {
              renderUnmergedCellBackground(
                rowEntry.key,
                colEntry.key,
                colEntry.value,
                rowEntry.value,
              );
            }
          }
        }
      }

      // 2B. Frozen merged cell backgrounds
      for (final m in frozenMergedRanges) {
        renderMergedBackground(m);
      }

      // 2C. Frozen gridlines
      for (final colEntry in visibleCols.entries) {
        for (final rowEntry in visibleRows.entries) {
          if (colEntry.key < frozenCols || rowEntry.key < frozenRows) {
            final m = getMergedRangeFor(rowEntry.key, colEntry.key);
            renderGridlinesForCell(
              rowEntry.key,
              colEntry.key,
              colEntry.value,
              rowEntry.value,
              m,
            );
          }
        }
      }

      // 2D. Frozen cell contents: unmerged cells
      for (final colEntry in visibleCols.entries) {
        for (final rowEntry in visibleRows.entries) {
          if (colEntry.key < frozenCols || rowEntry.key < frozenRows) {
            final m = getMergedRangeFor(rowEntry.key, colEntry.key);
            if (m == null) {
              renderUnmergedCellContent(
                rowEntry.key,
                colEntry.key,
                colEntry.value,
                rowEntry.value,
              );
            }
          }
        }
      }

      // 2E. Frozen merged cell contents & borders
      for (final m in frozenMergedRanges) {
        renderMergedCellContent(m);
      }

      // 2F. Draw freeze split borders
      final freezeBorderPaint = Paint()
        ..color = AppColors.neutralBorder
        ..strokeWidth = 2.0;

      if (frozenRows > 0 && frozenHeight > 0) {
        canvas.drawLine(
          Offset(0, frozenHeight),
          Offset(viewportWidth, frozenHeight),
          freezeBorderPaint,
        );
      }
      if (frozenCols > 0 && frozenWidth > 0) {
        canvas.drawLine(
          Offset(frozenWidth, 0),
          Offset(frozenWidth, viewportHeight),
          freezeBorderPaint,
        );
      }
    }

    _drawFormulaTraces(canvas);
  }

  void _drawFormulaTraces(Canvas canvas) {
    final selected = selectedCoordinate;
    if (selected == null || traceCoordinates.isEmpty) return;
    final paint = Paint()
      ..color = const Color(0xFF1565C0)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    Offset centerOf(CellCoordinate coordinate) {
      final x =
          worksheet.getColumnOffset(coordinate.col) +
          worksheet.getColumnWidth(coordinate.col) / 2 -
          (coordinate.col < worksheet.frozenCols ? 0 : scrollX);
      final y =
          worksheet.getRowOffset(coordinate.row) +
          worksheet.getRowHeight(coordinate.row) / 2 -
          (coordinate.row < worksheet.frozenRows ? 0 : scrollY);
      return Offset(x, y);
    }

    for (final coordinate in traceCoordinates) {
      final start = traceTowardsSelection
          ? centerOf(coordinate)
          : centerOf(selected);
      final end = traceTowardsSelection
          ? centerOf(selected)
          : centerOf(coordinate);
      final direction = end - start;
      if (direction.distance < 1) continue;
      canvas.drawLine(start, end, paint);
      final angle = math.atan2(direction.dy, direction.dx);
      const arrowLength = 9.0;
      const arrowAngle = math.pi / 6;
      final path = Path()
        ..moveTo(end.dx, end.dy)
        ..lineTo(
          end.dx - arrowLength * math.cos(angle - arrowAngle),
          end.dy - arrowLength * math.sin(angle - arrowAngle),
        )
        ..moveTo(end.dx, end.dy)
        ..lineTo(
          end.dx - arrowLength * math.cos(angle + arrowAngle),
          end.dy - arrowLength * math.sin(angle + arrowAngle),
        );
      canvas.drawPath(path, paint);
    }
  }

  void _drawCellBorders(Canvas canvas, CellBorders borders, Rect cellRect) {
    void drawSide(
      CellBorderSide side,
      Offset p1,
      Offset p2,
      bool isHorizontal,
      bool isTopOrLeft,
    ) {
      if (side.style == CellBorderStyle.none) return;
      final baseColor = Color(side.color);

      if (side.style == CellBorderStyle.doubleBorder) {
        final paint = Paint()
          ..color = baseColor
          ..strokeWidth = 1.0
          ..style = PaintingStyle.stroke;

        canvas.drawLine(p1, p2, paint);
        final offset = isHorizontal
            ? Offset(0, isTopOrLeft ? 2.0 : -2.0)
            : Offset(isTopOrLeft ? 2.0 : -2.0, 0);
        canvas.drawLine(p1 + offset, p2 + offset, paint);
        return;
      }

      if (side.style == CellBorderStyle.dashed) {
        final paint = Paint()
          ..color = baseColor
          ..strokeWidth = 1.0
          ..style = PaintingStyle.stroke;

        final dx = p2.dx - p1.dx;
        final dy = p2.dy - p1.dy;
        final dist = math.sqrt(dx * dx + dy * dy);
        if (dist <= 0) return;
        final nx = dx / dist;
        final ny = dy / dist;

        double cur = 0;
        const dashLen = 3.0;
        const gapLen = 2.0;
        while (cur < dist) {
          final end = math.min(cur + dashLen, dist);
          canvas.drawLine(
            Offset(p1.dx + nx * cur, p1.dy + ny * cur),
            Offset(p1.dx + nx * end, p1.dy + ny * end),
            paint,
          );
          cur += dashLen + gapLen;
        }
        return;
      }

      double width = 1.0;
      if (side.style == CellBorderStyle.medium) width = 2.0;
      if (side.style == CellBorderStyle.thick) width = 3.0;

      final paint = Paint()
        ..color = baseColor
        ..strokeWidth = width
        ..style = PaintingStyle.stroke;
      canvas.drawLine(p1, p2, paint);
    }

    drawSide(borders.top, cellRect.topLeft, cellRect.topRight, true, true);
    drawSide(
      borders.bottom,
      cellRect.bottomLeft,
      cellRect.bottomRight,
      true,
      false,
    );
    drawSide(borders.left, cellRect.topLeft, cellRect.bottomLeft, false, true);
    drawSide(
      borders.right,
      cellRect.topRight,
      cellRect.bottomRight,
      false,
      false,
    );
  }

  void _drawCellText(
    Canvas canvas,
    Cell cell,
    CellStyle style,
    Rect cellRect,
    int rowIdx,
    int colIdx,
  ) {
    final displayText = _displayText(cell);
    final textColor = Color(style.textColor);

    TextAlign textAlign = TextAlign.left;
    if (cell.value is NumberCellValue) {
      textAlign = TextAlign.right;
    }
    if (style.horizontalAlignment == CellHorizontalAlignment.center) {
      textAlign = TextAlign.center;
    } else if (style.horizontalAlignment == CellHorizontalAlignment.right) {
      textAlign = TextAlign.right;
    } else if (style.horizontalAlignment == CellHorizontalAlignment.left) {
      textAlign = TextAlign.left;
    }

    TextDecoration decoration = TextDecoration.none;
    if (style.isUnderline && style.isStrikethrough) {
      decoration = TextDecoration.combine([
        TextDecoration.underline,
        TextDecoration.lineThrough,
      ]);
    } else if (style.isUnderline) {
      decoration = TextDecoration.underline;
    } else if (style.isStrikethrough) {
      decoration = TextDecoration.lineThrough;
    }

    final family = AppTypography.resolveFontFamily(style.fontFamily);
    final fallbacks = AppTypography.getFallbacksForFamily(family);
    final isMono = AppTypography.isMonoFamily(family);

    // Excel standard large-number behavior:
    // Numbers exceeding column width must display '###' rather than being silently clipped
    // or truncated with ellipsis to prevent dangerous financial errors.
    String renderedText = displayText;
    final isMerged =
        worksheet.getMergedRange(CellCoordinate(rowIdx, colIdx)) != null;
    final isNumber = cell.value is NumberCellValue;

    if (isNumber && !style.isWrapped && !isMerged) {
      final cellWidth = (cellRect.width - 8).clamp(0.0, double.infinity);
      final testPainter = TextPainter(
        text: TextSpan(
          text: displayText,
          style: TextStyle(
            fontFamily: family,
            fontFamilyFallback: fallbacks,
            fontSize: style.fontSize,
            fontWeight: style.isBold ? FontWeight.w700 : FontWeight.w400,
            fontStyle: style.isItalic ? FontStyle.italic : FontStyle.normal,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      if (testPainter.width > cellWidth && cellWidth > 0) {
        final hashPainter = TextPainter(
          text: TextSpan(
            text: '#',
            style: TextStyle(
              fontFamily: family,
              fontFamilyFallback: fallbacks,
              fontSize: style.fontSize,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final hashWidth = hashPainter.width > 0 ? hashPainter.width : 7.0;
        final count = (cellWidth / hashWidth).floor().clamp(1, 40);
        renderedText = '#' * count;
      }
    }

    final textSpan = TextSpan(
      text: renderedText,
      style: TextStyle(
        fontFamily: family,
        fontFamilyFallback: fallbacks,
        fontSize: style.fontSize,
        fontWeight: style.isBold ? FontWeight.w700 : FontWeight.w400,
        fontStyle: style.isItalic ? FontStyle.italic : FontStyle.normal,
        decoration: decoration,
        color: textColor,
        fontFeatures: isMono ? const [FontFeature.tabularFigures()] : null,
      ),
    );

    // Calculate available width. If unwrapped and left-aligned, standard spreadsheet
    // behavior allows text to overflow into adjacent empty cells until an occupied cell is hit.
    double availableWidth = (cellRect.width - 8).clamp(0, double.infinity);
    if (!isMerged && !style.isWrapped && textAlign == TextAlign.left) {
      int nextCol = colIdx + 1;
      while (nextCol < CellCoordinate.maxCols) {
        final nextCoord = CellCoordinate(rowIdx, nextCol);
        final nextCell = worksheet.getCell(nextCoord);
        final nextStyle = worksheet.getEffectiveStyle(nextCoord);
        if (nextCell != null && _displayText(nextCell).isNotEmpty) {
          break; // Populated neighbor stops overflow
        }
        if (nextStyle.fillColor != null) {
          break; // Styled neighbor stops overflow
        }
        availableWidth += worksheet.getColumnWidth(nextCol);
        nextCol++;
        if (availableWidth >= 1200) break;
      }
    }

    final textPainter = TextPainter(
      text: textSpan,
      textAlign: textAlign,
      textDirection: TextDirection.ltr,
      maxLines: style.isWrapped
          ? null
          : (displayText.contains('\n') ? null : 1),
      ellipsis: style.isWrapped
          ? null
          : (isNumber || (textAlign == TextAlign.left && !isMerged)
                ? null
                : '…'),
    )..layout(maxWidth: availableWidth);

    double xOffset = cellRect.left + 4;
    if (textAlign == TextAlign.right) {
      xOffset = cellRect.right - textPainter.width - 4;
    } else if (textAlign == TextAlign.center) {
      xOffset = cellRect.left + (cellRect.width - textPainter.width) / 2;
    }

    double yOffset = cellRect.top + (cellRect.height - textPainter.height) / 2;
    if (style.verticalAlignment == CellVerticalAlignment.top) {
      yOffset = cellRect.top + 2;
    } else if (style.verticalAlignment == CellVerticalAlignment.bottom) {
      yOffset = cellRect.bottom - textPainter.height - 2;
    }

    // Clip to available width and row height bounds
    canvas.save();
    canvas.clipRect(
      Rect.fromLTWH(
        cellRect.left,
        cellRect.top,
        isMerged ? cellRect.width : (availableWidth + 8),
        cellRect.height,
      ),
    );
    textPainter.paint(canvas, Offset(xOffset, yOffset));
    canvas.restore();
  }

  String _displayText(Cell cell) =>
      _showFormulas && cell.isFormula ? cell.rawInput : cell.formattedText;

  void _drawNoteIndicator(Canvas canvas, Rect cellRect) {
    const size = 6.0;
    final path = Path()
      ..moveTo(cellRect.right, cellRect.top)
      ..lineTo(cellRect.right - size, cellRect.top)
      ..lineTo(cellRect.right, cellRect.top + size)
      ..close();
    final paint = Paint()
      ..color = const Color(0xFFC62828)
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, paint);
  }

  void _drawCommentIndicator(Canvas canvas, Rect cellRect) {
    const size = 6.0;
    final path = Path()
      ..moveTo(cellRect.left, cellRect.top)
      ..lineTo(cellRect.left + size, cellRect.top)
      ..lineTo(cellRect.left, cellRect.top + size)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF1565C0)
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant GridPainter oldDelegate) {
    return oldDelegate.scrollX != scrollX ||
        oldDelegate.scrollY != scrollY ||
        oldDelegate.viewportWidth != viewportWidth ||
        oldDelegate.viewportHeight != viewportHeight ||
        oldDelegate.showGridlines != showGridlines ||
        oldDelegate._showFormulas != _showFormulas ||
        oldDelegate.selectedCoordinate != selectedCoordinate ||
        oldDelegate.traceTowardsSelection != traceTowardsSelection ||
        !listEquals(oldDelegate.traceCoordinates, traceCoordinates) ||
        !listEquals(oldDelegate.findMatches, findMatches) ||
        oldDelegate.currentFindMatch != currentFindMatch ||
        oldDelegate.worksheet != worksheet ||
        oldDelegate._worksheetVersion != _worksheetVersion;
  }
}
