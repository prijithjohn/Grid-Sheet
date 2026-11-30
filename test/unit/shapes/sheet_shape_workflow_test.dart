import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/data/serialization/workbook_serializer.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('SheetShape Domain Model & Geometry', () {
    test(
      'Rectangle shape initializes with correct dimensions and properties',
      () {
        const shape = SheetShape(
          id: 'rect_1',
          type: ShapeType.rectangle,
          left: 50.0,
          top: 60.0,
          width: 150.0,
          height: 100.0,
          fillColor: 0xFF4A90E2,
          borderColor: 0xFF1B365D,
          borderWidth: 2.0,
        );

        expect(shape.id, 'rect_1');
        expect(shape.type, ShapeType.rectangle);
        expect(shape.left, 50.0);
        expect(shape.top, 60.0);
        expect(shape.width, 150.0);
        expect(shape.height, 100.0);
        expect(shape.isLineOrArrow, isFalse);
        expect(shape.hasFill, isTrue);
        expect(shape.fillColor, 0xFF4A90E2);
        expect(shape.borderColor, 0xFF1B365D);
        expect(shape.borderWidth, 2.0);
      },
    );

    test('Rounded rectangle, Ellipse, Line, and Arrow are supported', () {
      const rounded = SheetShape(
        id: 'rounded_1',
        type: ShapeType.roundedRectangle,
        left: 10.0,
        top: 20.0,
        width: 120.0,
        height: 80.0,
        cornerRadius: 12.0,
      );
      expect(rounded.type, ShapeType.roundedRectangle);
      expect(rounded.cornerRadius, 12.0);
      expect(rounded.hasFill, isTrue);

      const ellipse = SheetShape(
        id: 'ellipse_1',
        type: ShapeType.ellipse,
        left: 20.0,
        top: 30.0,
        width: 100.0,
        height: 100.0,
      );
      expect(ellipse.type, ShapeType.ellipse);
      expect(ellipse.isLineOrArrow, isFalse);

      final line = SheetShape.fromDrag(
        id: 'line_1',
        type: ShapeType.line,
        x1: 50.0,
        y1: 100.0,
        x2: 250.0,
        y2: 180.0,
      );
      expect(line.type, ShapeType.line);
      expect(line.isLineOrArrow, isTrue);
      expect(line.hasFill, isFalse);
      expect(line.startX, 50.0);
      expect(line.startY, 100.0);
      expect(line.endX, 250.0);
      expect(line.endY, 180.0);
      expect(line.left, 50.0);
      expect(line.top, 100.0);
      expect(line.width, 200.0);
      expect(line.height, 80.0);

      final arrow = SheetShape.fromDrag(
        id: 'arrow_1',
        type: ShapeType.arrow,
        x1: 200.0,
        y1: 300.0,
        x2: 100.0,
        y2: 150.0,
      );
      expect(arrow.type, ShapeType.arrow);
      expect(arrow.isLineOrArrow, isTrue);
      expect(arrow.left, 100.0);
      expect(arrow.top, 150.0);
      expect(arrow.width, 100.0);
      expect(arrow.height, 150.0);
    });

    test('copyWith enforces minimum dimensions and allows clearing fill', () {
      const shape = SheetShape(
        id: 's1',
        type: ShapeType.rectangle,
        left: 10,
        top: 10,
        width: 100,
        height: 100,
        fillColor: 0xFF123456,
      );

      final updated = shape.copyWith(
        width: 2.0, // should be clamped to minDimension (10.0)
        height: -5.0, // should be clamped to minDimension (10.0)
        clearFillColor: true,
      );

      expect(updated.width, SheetShape.minDimension);
      expect(updated.height, SheetShape.minDimension);
      expect(updated.fillColor, isNull);
      expect(updated.hasFill, isFalse);
    });
  });

  group('SheetShape Serialization and Persistence', () {
    test('JSON round-trip preserves all shape properties', () {
      const original = SheetShape(
        id: 'arrow_test_1',
        type: ShapeType.arrow,
        left: 40.0,
        top: 50.0,
        width: 120.0,
        height: 60.0,
        startX: 40.0,
        startY: 50.0,
        endX: 160.0,
        endY: 110.0,
        fillColor: null,
        borderColor: 0xFFD32F2F,
        borderWidth: 3.5,
        cornerRadius: 6.0,
        rotation: 0.25,
      );

      final json = original.toJson();
      final restored = SheetShape.fromJson(json);

      expect(restored.id, original.id);
      expect(restored.type, original.type);
      expect(restored.left, original.left);
      expect(restored.top, original.top);
      expect(restored.width, original.width);
      expect(restored.height, original.height);
      expect(restored.startX, original.startX);
      expect(restored.startY, original.startY);
      expect(restored.endX, original.endX);
      expect(restored.endY, original.endY);
      expect(restored.fillColor, original.fillColor);
      expect(restored.borderColor, original.borderColor);
      expect(restored.borderWidth, original.borderWidth);
      expect(restored.cornerRadius, original.cornerRadius);
      expect(restored.rotation, original.rotation);
    });

    test('WorkbookSerializer correctly saves and loads multiple shapes with backward compatibility', () {
      final serializer = const WorkbookSerializer();
      final wb = Workbook.createDefault();
      final sheet = wb.activeSheet;

      // Add a rectangle and an arrow
      const rect = SheetShape(
        id: 'shape_rect',
        type: ShapeType.rectangle,
        left: 30.0,
        top: 40.0,
        width: 150.0,
        height: 90.0,
        fillColor: 0xFF4A90E2,
        borderColor: 0xFF1B365D,
      );
      final arrow = SheetShape.fromDrag(
        id: 'shape_arrow',
        type: ShapeType.arrow,
        x1: 50,
        y1: 50,
        x2: 200,
        y2: 120,
      );

      sheet.addShape(rect);
      sheet.addShape(arrow);

      final jsonString = serializer.encode(wb);
      final decodedWb = serializer.decode(jsonString);
      final decodedSheet = decodedWb.activeSheet;

      expect(decodedSheet.shapes.length, 2);
      expect(decodedSheet.shapes[0].id, 'shape_rect');
      expect(decodedSheet.shapes[0].type, ShapeType.rectangle);
      expect(decodedSheet.shapes[1].id, 'shape_arrow');
      expect(decodedSheet.shapes[1].type, ShapeType.arrow);
      expect(decodedSheet.shapes[1].startX, 50.0);
      expect(decodedSheet.shapes[1].endX, 200.0);

      // Verify backward compatibility: older files without "shapes" key decode cleanly
      final oldWb = serializer.decode(
        '{"schemaVersion": 1, "workbook": {"id": "wb_old", "title": "Old File", "activeSheetIndex": 0, "sheets": [{"id": "s1", "name": "Sheet1", "cells": []}]}}',
      );
      expect(oldWb.activeSheet.shapes, isEmpty);
    });
  });

  group('Shape Commands and Undo/Redo', () {
    test('Insert, Update, and Delete Shape Commands support Undo and Redo', () {
      final state = WorkbookState();
      final sheet = state.activeWorksheet;

      const shape = SheetShape(
        id: 'sh_1',
        type: ShapeType.roundedRectangle,
        left: 50,
        top: 50,
        width: 100,
        height: 60,
      );

      // 1. Insert
      state.insertShape(shape);
      expect(sheet.shapes.length, 1);
      expect(state.selectedShapeId, 'sh_1');
      expect(state.selectedShape?.type, ShapeType.roundedRectangle);

      // 2. Update (move / format)
      final movedShape = shape.copyWith(
        left: 150,
        top: 200,
        borderColor: 0xFFFF0000,
      );
      state.updateShape(movedShape);
      expect(sheet.getShape('sh_1')?.left, 150);
      expect(sheet.getShape('sh_1')?.borderColor, 0xFFFF0000);

      // 3. Undo update
      state.undo();
      expect(sheet.getShape('sh_1')?.left, 50);
      expect(sheet.getShape('sh_1')?.borderColor, 0xFF1B365D);

      // 4. Redo update
      state.redo();
      expect(sheet.getShape('sh_1')?.left, 150);

      // 5. Delete
      state.deleteShape('sh_1');
      expect(sheet.shapes, isEmpty);
      expect(state.selectedShapeId, isNull);

      // 6. Undo delete
      state.undo();
      expect(sheet.shapes.length, 1);
      expect(sheet.getShape('sh_1')?.left, 150);

      // 7. Redo delete
      state.redo();
      expect(sheet.shapes, isEmpty);
    });
  });
}
