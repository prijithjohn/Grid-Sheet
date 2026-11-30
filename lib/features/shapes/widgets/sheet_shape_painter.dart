import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/domain.dart';

/// Custom painter for rendering spreadsheet shapes on canvas.
class SheetShapePainter extends CustomPainter {
  const SheetShapePainter({required this.shape});

  final SheetShape shape;

  @override
  void paint(Canvas canvas, Size size) {
    final strokePaint = Paint()
      ..color = Color(shape.borderColor)
      ..style = PaintingStyle.stroke
      ..strokeWidth = shape.borderWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = shape.hasFill
        ? (Paint()
            ..color = Color(shape.fillColor!)
            ..style = PaintingStyle.fill)
        : null;

    final inset = shape.borderWidth / 2.0;
    final rect = Rect.fromLTWH(
      inset,
      inset,
      math.max(1.0, size.width - inset * 2),
      math.max(1.0, size.height - inset * 2),
    );

    switch (shape.type) {
      case ShapeType.rectangle:
        if (fillPaint != null) {
          canvas.drawRect(rect, fillPaint);
        }
        canvas.drawRect(rect, strokePaint);
        break;

      case ShapeType.roundedRectangle:
        final rrect = RRect.fromRectAndRadius(
          rect,
          Radius.circular(shape.cornerRadius),
        );
        if (fillPaint != null) {
          canvas.drawRRect(rrect, fillPaint);
        }
        canvas.drawRRect(rrect, strokePaint);
        break;

      case ShapeType.ellipse:
        if (fillPaint != null) {
          canvas.drawOval(rect, fillPaint);
        }
        canvas.drawOval(rect, strokePaint);
        break;

      case ShapeType.line:
        final p1 = Offset(
          (shape.startX ?? shape.left) - shape.left,
          (shape.startY ?? shape.top) - shape.top,
        );
        final p2 = Offset(
          (shape.endX ?? (shape.left + shape.width)) - shape.left,
          (shape.endY ?? (shape.top + shape.height)) - shape.top,
        );
        canvas.drawLine(p1, p2, strokePaint);
        break;

      case ShapeType.arrow:
        final p1 = Offset(
          (shape.startX ?? shape.left) - shape.left,
          (shape.startY ?? shape.top) - shape.top,
        );
        final p2 = Offset(
          (shape.endX ?? (shape.left + shape.width)) - shape.left,
          (shape.endY ?? (shape.top + shape.height)) - shape.top,
        );

        _drawArrow(canvas, p1, p2, strokePaint);
        break;
    }
  }

  void _drawArrow(Canvas canvas, Offset p1, Offset p2, Paint strokePaint) {
    final dx = p2.dx - p1.dx;
    final dy = p2.dy - p1.dy;
    final length = math.sqrt(dx * dx + dy * dy);

    if (length < 2.0) {
      canvas.drawLine(p1, p2, strokePaint);
      return;
    }

    final theta = math.atan2(dy, dx);
    final arrowHeadLength = (shape.borderWidth * 4.5).clamp(12.0, 28.0);
    const arrowHeadAngle = 0.45; // ~26 degrees

    // If arrow is shorter than arrowhead, scale arrowhead down
    final effectiveHeadLength = math.min(arrowHeadLength, length * 0.7);

    // Arrowhead wing coordinates
    final leftWing = Offset(
      p2.dx - effectiveHeadLength * math.cos(theta - arrowHeadAngle),
      p2.dy - effectiveHeadLength * math.sin(theta - arrowHeadAngle),
    );
    final rightWing = Offset(
      p2.dx - effectiveHeadLength * math.cos(theta + arrowHeadAngle),
      p2.dy - effectiveHeadLength * math.sin(theta + arrowHeadAngle),
    );

    // Arrowhead base center point
    final baseCenter = Offset(
      p2.dx - effectiveHeadLength * math.cos(theta),
      p2.dy - effectiveHeadLength * math.sin(theta),
    );

    // Draw the shaft line from p1 to baseCenter
    canvas.drawLine(p1, baseCenter, strokePaint);

    // Draw and fill the arrowhead triangle
    final arrowPath = Path()
      ..moveTo(p2.dx, p2.dy)
      ..lineTo(leftWing.dx, leftWing.dy)
      ..lineTo(rightWing.dx, rightWing.dy)
      ..close();

    final arrowFillPaint = Paint()
      ..color = Color(shape.borderColor)
      ..style = PaintingStyle.fill;

    canvas.drawPath(arrowPath, arrowFillPaint);
    canvas.drawPath(arrowPath, strokePaint);
  }

  @override
  bool shouldRepaint(covariant SheetShapePainter oldDelegate) {
    return oldDelegate.shape.left != shape.left ||
        oldDelegate.shape.top != shape.top ||
        oldDelegate.shape.width != shape.width ||
        oldDelegate.shape.height != shape.height ||
        oldDelegate.shape.startX != shape.startX ||
        oldDelegate.shape.startY != shape.startY ||
        oldDelegate.shape.endX != shape.endX ||
        oldDelegate.shape.endY != shape.endY ||
        oldDelegate.shape.fillColor != shape.fillColor ||
        oldDelegate.shape.borderColor != shape.borderColor ||
        oldDelegate.shape.borderWidth != shape.borderWidth ||
        oldDelegate.shape.cornerRadius != shape.cornerRadius ||
        oldDelegate.shape.type != shape.type;
  }
}
