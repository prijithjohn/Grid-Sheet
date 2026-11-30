import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/grid/widgets/grid_viewport.dart';
import 'package:grid_sheet/features/workbook/screens/workbook_screen.dart';

void main() {
  testWidgets(
    'Pictures and shapes coexist with cell selection, scrolling, and keyboard navigation',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);

      final state = WorkbookState();
      final picture = SheetPicture(
        id: 'integration_picture',
        bytes: _samplePng,
        name: 'integration.png',
        left: 140,
        top: 100,
        width: 120,
        height: 80,
        originalWidth: 120,
        originalHeight: 80,
      );
      const shape = SheetShape(
        id: 'integration_shape',
        type: ShapeType.rectangle,
        left: 360,
        top: 100,
        width: 120,
        height: 80,
      );
      state.insertPicture(picture);
      state.insertShape(shape);

      await tester.pumpWidget(MaterialApp(home: WorkbookScreen(state: state)));
      await tester.pumpAndSettle();

      final pictureFinder = find.byType(Image);
      expect(pictureFinder, findsOneWidget);
      await tester.tap(pictureFinder);
      await tester.pumpAndSettle();
      expect(state.selectedPictureId, picture.id);

      await tester.drag(pictureFinder, const Offset(30, 20));
      await tester.pumpAndSettle();
      final movedPicture = state.activeWorksheet.getPicture(picture.id)!;
      expect(movedPicture.left, greaterThan(picture.left));
      expect(movedPicture.top, greaterThan(picture.top));

      final pictureResize = find.byKey(const Key('picture_resize_handle'));
      await tester.drag(pictureResize, const Offset(30, 20));
      await tester.pumpAndSettle();
      expect(
        state.activeWorksheet.getPicture(picture.id)!.width,
        greaterThan(movedPicture.width),
      );

      final shapeBody = find.byKey(const Key('shape_body_integration_shape'));
      await tester.tap(shapeBody);
      await tester.pumpAndSettle();
      expect(state.selectedShapeId, shape.id);

      await tester.drag(shapeBody, const Offset(25, 15));
      await tester.pumpAndSettle();
      final movedShape = state.activeWorksheet.getShape(shape.id)!;
      expect(movedShape.left, greaterThan(shape.left));
      expect(movedShape.top, greaterThan(shape.top));

      await tester.drag(
        find.byKey(const Key('shape_handle_br_integration_shape')),
        const Offset(20, 15),
      );
      await tester.pumpAndSettle();
      expect(
        state.activeWorksheet.getShape(shape.id)!.width,
        greaterThan(movedShape.width),
      );

      final gridOrigin = tester.getTopLeft(find.byType(GridViewport));
      await tester.tapAt(gridOrigin + const Offset(60, 36));
      await tester.pumpAndSettle();
      expect(state.selection.primaryCell, const CellCoordinate(0, 0));
      expect(state.selectedPictureId, isNull);
      expect(state.selectedShapeId, isNull);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(state.selection.primaryCell, const CellCoordinate(0, 1));

      state.selectCell(const CellCoordinate(100, 30));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(state.selection.primaryCell, const CellCoordinate(100, 29));
      expect(state.activeWorksheet.getPicture(picture.id), isNotNull);
      expect(state.activeWorksheet.getShape(shape.id), isNotNull);

      state.deletePicture(picture.id);
      state.deleteShape(shape.id);
      expect(state.activeWorksheet.pictures, isEmpty);
      expect(state.activeWorksheet.shapes, isEmpty);
    },
  );
}

final Uint8List _samplePng = Uint8List.fromList([
  137,
  80,
  78,
  71,
  13,
  10,
  26,
  10,
  0,
  0,
  0,
  13,
  73,
  72,
  68,
  82,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  1,
  8,
  6,
  0,
  0,
  0,
  31,
  21,
  196,
  137,
  0,
  0,
  0,
  10,
  73,
  68,
  65,
  84,
  120,
  156,
  99,
  0,
  1,
  0,
  0,
  5,
  0,
  1,
  13,
  10,
  45,
  180,
  0,
  0,
  0,
  0,
  73,
  69,
  78,
  68,
  174,
  66,
  96,
  130,
]);
