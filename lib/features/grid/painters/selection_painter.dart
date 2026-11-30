import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../../app/state/selection_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../domain/domain.dart';

/// CustomPainter rendering the active cell ring, range selection fill, autofill handle,
/// and live formula reference highlight boxes.
class SelectionPainter extends CustomPainter {
  SelectionPainter({
    required this.worksheet,
    required this.selection,
    required this.scrollX,
    required this.scrollY,
    this.formulaReferences = const [],
    this.isTouchMode = false,
  });

  final Worksheet worksheet;
  final SelectionState selection;
  final double scrollX;
  final double scrollY;
  final List<FormulaReferenceHighlight> formulaReferences;
  final bool isTouchMode;

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Render Excel-style formula reference highlights if any
    for (final ref in formulaReferences) {
      final r = ref.range;
      final int rLeft = r.leftCol;
      final int rRight = r.rightCol;
      final int rTop = r.topRow;
      final int rBottom = r.bottomRow;

      final sX = rLeft < worksheet.frozenCols
          ? worksheet.getColumnOffset(rLeft)
          : worksheet.getColumnOffset(rLeft) - scrollX;
      final eX = rRight + 1 < worksheet.frozenCols
          ? worksheet.getColumnOffset(rRight + 1)
          : worksheet.getColumnOffset(rRight + 1) - scrollX;
      final sY = rTop < worksheet.frozenRows
          ? worksheet.getRowOffset(rTop)
          : worksheet.getRowOffset(rTop) - scrollY;
      final eY = rBottom + 1 < worksheet.frozenRows
          ? worksheet.getRowOffset(rBottom + 1)
          : worksheet.getRowOffset(rBottom + 1) - scrollY;

      final refRect = Rect.fromLTRB(sX, sY, eX, eY);

      // Translucent fill
      final fillPaint = Paint()
        ..color = ref.color.withValues(alpha: 0.15)
        ..style = PaintingStyle.fill;
      canvas.drawRect(refRect, fillPaint);

      // Colored border
      final borderPaint = Paint()
        ..color = ref.color
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke;
      canvas.drawRect(refRect, borderPaint);

      // 4 Corner handles (like Excel)
      final handlePaint = Paint()
        ..color = ref.color
        ..style = PaintingStyle.fill;
      const hSize = 4.0;
      for (final pt in [
        refRect.topLeft,
        refRect.topRight,
        refRect.bottomLeft,
        refRect.bottomRight,
      ]) {
        canvas.drawRect(
          Rect.fromCenter(center: pt, width: hSize, height: hSize),
          handlePaint,
        );
      }
    }

    final range = selection.activeRange;

    int leftCol = range.leftCol;
    int rightCol = range.rightCol;
    int topRow = range.topRow;
    int bottomRow = range.bottomRow;

    for (final m in worksheet.mergedRanges) {
      if (m.intersects(range)) {
        if (m.leftCol < leftCol) leftCol = m.leftCol;
        if (m.rightCol > rightCol) rightCol = m.rightCol;
        if (m.topRow < topRow) topRow = m.topRow;
        if (m.bottomRow > bottomRow) bottomRow = m.bottomRow;
      }
    }

    // Calculate selection bounding box in pixel coordinates
    final startX = leftCol < worksheet.frozenCols
        ? worksheet.getColumnOffset(leftCol)
        : worksheet.getColumnOffset(leftCol) - scrollX;
    final endX = rightCol + 1 < worksheet.frozenCols
        ? worksheet.getColumnOffset(rightCol + 1)
        : worksheet.getColumnOffset(rightCol + 1) - scrollX;
    final startY = topRow < worksheet.frozenRows
        ? worksheet.getRowOffset(topRow)
        : worksheet.getRowOffset(topRow) - scrollY;
    final endY = bottomRow + 1 < worksheet.frozenRows
        ? worksheet.getRowOffset(bottomRow + 1)
        : worksheet.getRowOffset(bottomRow + 1) - scrollY;

    final rect = Rect.fromLTRB(startX, startY, endX, endY);

    // Multi-cell translucent fill
    if (range.cellCount > 1) {
      final fillPaint = Paint()
        ..color = AppColors.selectionFill.withValues(alpha: 0.35)
        ..style = PaintingStyle.fill;
      canvas.drawRect(rect, fillPaint);
    }

    // Active Selection Ring (2px solid green border)
    final borderPaint = Paint()
      ..color = AppColors.primaryContainer
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;
    canvas.drawRect(rect, borderPaint);

    if (isTouchMode) {
      // Touch-friendly circular handles (Excel Mobile / Google Sheets Mobile style)
      final touchHandlePaint = Paint()
        ..color = AppColors.primaryContainer
        ..style = PaintingStyle.fill;
      final touchHandleBorderPaint = Paint()
        ..color = Colors.white
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke;

      final handles = range.cellCount > 1
          ? [rect.topLeft, rect.bottomRight]
          : [rect.bottomRight];
      for (final pt in handles) {
        canvas.drawCircle(pt, 6.5, touchHandlePaint);
        canvas.drawCircle(pt, 6.5, touchHandleBorderPaint);
      }
    } else {
      // Desktop Autofill handle (5x5px filled square at bottom-right corner)
      final handlePaint = Paint()
        ..color = AppColors.primaryContainer
        ..style = PaintingStyle.fill;
      final handleRect = Rect.fromCenter(
        center: Offset(rect.right, rect.bottom),
        width: AppDimensions.autofillHandleSize,
        height: AppDimensions.autofillHandleSize,
      );
      canvas.drawRect(handleRect, handlePaint);
    }
  }

  @override
  bool shouldRepaint(covariant SelectionPainter oldDelegate) {
    return oldDelegate.selection != selection ||
        oldDelegate.scrollX != scrollX ||
        oldDelegate.scrollY != scrollY ||
        oldDelegate.worksheet != worksheet ||
        oldDelegate.isTouchMode != isTouchMode ||
        !listEquals(oldDelegate.formulaReferences, formulaReferences);
  }
}
