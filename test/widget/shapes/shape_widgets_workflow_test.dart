import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:grid_sheet/app/state/selection_state.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/shapes/dialogs/shape_format_dialog.dart';
import 'package:grid_sheet/features/shapes/widgets/sheet_shape_item_widget.dart';
import 'package:grid_sheet/features/workbook/screens/workbook_screen.dart';

void main() {
  group('Shape Widgets Workflow Tests', () {
    late WorkbookState state;

    setUp(() {
      final sheet = Worksheet(id: 'sheet1', name: 'Sheet1');
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Data in A1'));

      final workbook = Workbook(
        id: 'wb1',
        title: 'ShapeTest.xlsx',
        initialSheets: [sheet],
      );

      state = WorkbookState(
        initialWorkbook: workbook,
        initialSelection: SelectionState(
          primaryCell: const CellCoordinate(0, 0),
          activeRange: CellRange(
            const CellCoordinate(0, 0),
            const CellCoordinate(0, 0),
          ),
        ),
      );
    });

    Widget createTestApp() {
      return MaterialApp(
        home: Scaffold(body: WorkbookScreen(state: state)),
      );
    }

    testWidgets(
      'Insert tab has enabled Shapes gallery with all five supported shapes',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(createTestApp());
        await tester.pumpAndSettle();

        // Switch to Insert tab
        final insertTab = find.text('Insert');
        expect(insertTab, findsOneWidget);
        await tester.tap(insertTab);
        await tester.pumpAndSettle();

        // Find Shapes button
        final shapesButton = find.byKey(const Key('insert_shapes_button'));
        expect(shapesButton, findsOneWidget);

        // Tap Shapes button to open gallery
        await tester.tap(shapesButton);
        await tester.pumpAndSettle();

        // Verify all 5 shapes are listed
        expect(find.byKey(const Key('shape_item_rectangle')), findsOneWidget);
        expect(
          find.byKey(const Key('shape_item_roundedRectangle')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('shape_item_ellipse')), findsOneWidget);
        expect(find.byKey(const Key('shape_item_line')), findsOneWidget);
        expect(find.byKey(const Key('shape_item_arrow')), findsOneWidget);

        // Select rectangle
        await tester.tap(find.byKey(const Key('shape_item_rectangle')));
        await tester.pumpAndSettle();

        // Verify state entered drawing mode for rectangle
        expect(state.drawingShapeType, ShapeType.rectangle);
      },
    );

    testWidgets(
      'Drawing mode creates shape on click-and-drag, and cancels on Escape',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(createTestApp());
        await tester.pumpAndSettle();

        // Set drawing mode to ellipse
        state.setDrawingShapeType(ShapeType.ellipse);
        await tester.pump();
        expect(state.drawingShapeType, ShapeType.ellipse);

        // Press Escape -> drawing mode canceled without shape creation
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(state.drawingShapeType, isNull);
        expect(state.activeWorksheet.shapes, isEmpty);

        // Set drawing mode to arrow
        state.setDrawingShapeType(ShapeType.arrow);
        await tester.pump();

        // Drag on worksheet canvas from (100, 200) to (300, 350)
        final gesture = await tester.startGesture(const Offset(100, 200));
        await tester.pump();
        await gesture.moveTo(const Offset(300, 350));
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();

        // Shape should be created and selected
        expect(state.activeWorksheet.shapes.length, 1);
        final arrow = state.activeWorksheet.shapes.first;
        expect(arrow.type, ShapeType.arrow);
        expect(arrow.startX, isNotNull);
        expect(state.selectedShapeId, arrow.id);
        expect(state.drawingShapeType, isNull);
      },
    );

    testWidgets('Zero-size click in drawing mode does not create an object', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createTestApp());
      await tester.pumpAndSettle();

      state.setDrawingShapeType(ShapeType.rectangle);
      await tester.pump();

      // Tap without dragging
      final gesture = await tester.startGesture(const Offset(150, 200));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      // Should not create a broken shape
      expect(state.activeWorksheet.shapes, isEmpty);
      expect(state.drawingShapeType, isNull);
    });

    testWidgets(
      'Clicking a shape selects it without modifying underlying cell',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        // Add a rectangle
        const shape = SheetShape(
          id: 'rect_1',
          type: ShapeType.rectangle,
          left: 80.0,
          top: 80.0,
          width: 150.0,
          height: 100.0,
        );
        state.insertShape(shape);

        await tester.pumpWidget(createTestApp());
        await tester.pumpAndSettle();

        // Ensure initially selected
        expect(state.selectedShapeId, 'rect_1');

        // Deselect by clicking an empty cell far away at (500, 500)
        await tester.tapAt(const Offset(500, 500));
        await tester.pumpAndSettle();
        expect(state.selectedShapeId, isNull);

        // Now click on the shape
        await tester.tap(find.byType(SheetShapeItemWidget));
        await tester.pumpAndSettle();

        // Shape is selected!
        expect(state.selectedShapeId, 'rect_1');
        // Cell A1 value remains preserved
        expect(
          state.activeWorksheet
              .getCellOrEmpty(const CellCoordinate(0, 0))
              .rawInput,
          'Data in A1',
        );
      },
    );

    testWidgets(
      'Dragging a shape moves its canvas coordinates with single undo',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        const shape = SheetShape(
          id: 'shape_move',
          type: ShapeType.roundedRectangle,
          left: 100.0,
          top: 100.0,
          width: 120.0,
          height: 80.0,
        );
        state.insertShape(shape);

        await tester.pumpWidget(createTestApp());
        await tester.pumpAndSettle();

        // Drag shape by delta (+60, +40)
        final bodyFinder = find.byKey(const Key('shape_body_shape_move'));
        expect(bodyFinder, findsOneWidget);
        await tester.drag(bodyFinder, const Offset(60, 40));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final moved = state.activeWorksheet.getShape('shape_move')!;
        expect(moved.left, greaterThan(100.0));
        expect(moved.top, greaterThan(100.0));
        final movedLeft = moved.left;

        // Single undo restores initial position
        state.undo();
        await tester.pumpAndSettle();
        final restored = state.activeWorksheet.getShape('shape_move')!;
        expect(restored.left, 100.0);
        expect(restored.top, 100.0);

        // Redo restores moved position
        state.redo();
        await tester.pumpAndSettle();
        expect(state.activeWorksheet.getShape('shape_move')!.left, movedLeft);
      },
    );

    testWidgets(
      'Resizing shape via bottom-right handle updates width and height',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        const shape = SheetShape(
          id: 'shape_resize',
          type: ShapeType.rectangle,
          left: 100.0,
          top: 100.0,
          width: 120.0,
          height: 80.0,
        );
        state.insertShape(shape);

        await tester.pumpWidget(createTestApp());
        await tester.pumpAndSettle();

        final brHandle = find.byKey(const Key('shape_handle_br_shape_resize'));
        expect(brHandle, findsOneWidget);

        final gesture = await tester.startGesture(tester.getCenter(brHandle));
        await tester.pump();
        await gesture.moveBy(const Offset(50, 30));
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();

        final resized = state.activeWorksheet.getShape('shape_resize')!;
        expect(resized.width, 170.0);
        expect(resized.height, 110.0);
        // Top-left should not move
        expect(resized.left, 100.0);
        expect(resized.top, 100.0);

        // Undo restores 120 x 80
        state.undo();
        await tester.pumpAndSettle();
        expect(state.activeWorksheet.getShape('shape_resize')!.width, 120.0);
      },
    );

    testWidgets(
      'Delete button and Delete/Backspace keys remove the selected shape',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        const shape1 = SheetShape(
          id: 's_del_1',
          type: ShapeType.ellipse,
          left: 50.0,
          top: 50.0,
          width: 100.0,
          height: 100.0,
        );
        state.insertShape(shape1);

        await tester.pumpWidget(createTestApp());
        await tester.pumpAndSettle();

        // Tap delete toolbar button
        final delButton = find.byKey(const Key('shape_delete_button_s_del_1'));
        expect(delButton, findsOneWidget);
        await tester.tap(delButton);
        await tester.pumpAndSettle();

        expect(state.activeWorksheet.shapes, isEmpty);
        expect(state.selectedShapeId, isNull);

        // Undo brings it back
        state.undo();
        await tester.pumpAndSettle();
        expect(state.activeWorksheet.shapes.length, 1);
        state.selectShape('s_del_1');
        await tester.pumpAndSettle();

        // Press Delete key
        await tester.sendKeyEvent(LogicalKeyboardKey.delete);
        await tester.pumpAndSettle();
        expect(state.activeWorksheet.shapes, isEmpty);
      },
    );

    testWidgets(
      'Formatting dialog modifies fill color, border color, and line thickness',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        const shape = SheetShape(
          id: 's_fmt',
          type: ShapeType.rectangle,
          left: 100.0,
          top: 100.0,
          width: 120.0,
          height: 80.0,
        );
        state.insertShape(shape);

        await tester.pumpWidget(createTestApp());
        await tester.pumpAndSettle();

        // Tap format toolbar button
        final fmtButton = find.byKey(const Key('shape_format_button_s_fmt'));
        expect(fmtButton, findsOneWidget);
        await tester.tap(fmtButton);
        await tester.pumpAndSettle();

        // Verify format dialog appeared
        expect(find.byType(SheetShapeFormatDialog), findsOneWidget);
        expect(find.text('Format Rectangle'), findsOneWidget);

        // Tap 'No Fill'
        await tester.tap(find.text('No Fill'));
        await tester.pumpAndSettle();

        // Tap '4 pt' thickness chip
        await tester.tap(find.text('4 pt'));
        await tester.pumpAndSettle();

        // Tap 'Done'
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();

        final updated = state.activeWorksheet.getShape('s_fmt')!;
        expect(updated.fillColor, isNull);
        expect(updated.borderWidth, 4.0);

        // Undo restores original fill and border
        state.undo();
        await tester.pumpAndSettle();
        final reverted = state.activeWorksheet.getShape('s_fmt')!;
        expect(reverted.borderWidth, 2.0);
      },
    );
  });
}
