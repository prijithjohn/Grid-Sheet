import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:grid_sheet/app/state/selection_state.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/pictures/services/picture_service.dart';
import 'package:grid_sheet/features/pictures/widgets/sheet_picture_item_widget.dart';
import 'package:grid_sheet/features/workbook/screens/workbook_screen.dart';
import 'package:grid_sheet/features/workbook/widgets/ribbon_bar.dart';

void main() {
  final samplePngBytes = Uint8List.fromList(const [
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

  group('Picture Widgets Workflow Tests', () {
    late WorkbookState state;

    setUp(() {
      final sheet = Worksheet(id: 'sheet1', name: 'Sheet1');
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Data'));

      final workbook = Workbook(
        id: 'wb1',
        title: 'PictureTest.xlsx',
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

    testWidgets(
      'SheetPictureItemWidget renders image, selection border, and deletes cleanly',
      (tester) async {
        final picture = SheetPicture(
          id: 'pic_1',
          bytes: samplePngBytes,
          format: 'png',
          name: 'test_image.png',
          left: 30.0,
          top: 40.0,
          width: 160.0,
          height: 120.0,
          originalWidth: 320.0,
          originalHeight: 240.0,
        );

        state.activeWorksheet.addPicture(picture);
        state.selectPicture('pic_1');

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Stack(
                children: [
                  SheetPictureItemWidget(
                    state: state,
                    picture: picture,
                    isSelected: true,
                    scrollX: 0,
                    scrollY: 0,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Image is rendered
        expect(find.byType(Image), findsOneWidget);

        // Delete action button is present because isSelected == true
        expect(find.byTooltip('Delete Picture'), findsOneWidget);

        // Tap delete button
        await tester.tap(find.byTooltip('Delete Picture'));
        await tester.pumpAndSettle();

        // Picture removed from worksheet
        expect(state.activeWorksheet.pictures.isEmpty, isTrue);

        // Undo restores it
        state.undo();
        expect(state.activeWorksheet.pictures.length, 1);
      },
    );

    testWidgets(
      'SheetPictureItemWidget drag handle resizes while preserving aspect ratio',
      (tester) async {
        final picture = SheetPicture(
          id: 'pic_resize',
          bytes: samplePngBytes,
          format: 'png',
          name: 'resize_test.png',
          left: 50.0,
          top: 50.0,
          width: 200.0,
          height: 100.0, // Aspect ratio = 2.0
          originalWidth: 200.0,
          originalHeight: 100.0,
        );

        state.activeWorksheet.addPicture(picture);
        state.selectPicture('pic_resize');

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Stack(
                children: [
                  SheetPictureItemWidget(
                    state: state,
                    picture: picture,
                    isSelected: true,
                    scrollX: 0,
                    scrollY: 0,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Find bottom-right corner resize handle
        final resizeHandle = find.byKey(const Key('picture_resize_handle'));
        expect(resizeHandle, findsOneWidget);

        // Drag resize handle outwards (increase width by 100)
        await tester.drag(resizeHandle, const Offset(100, 0));
        await tester.pumpAndSettle();

        final current = state.activeWorksheet.getPicture('pic_resize')!;
        // Width increased to ~300, and height scaled proportionally to ~150 (aspect ratio 2.0)
        expect(current.width, greaterThan(250.0));
        expect(current.height, closeTo(current.width / 2.0, 1.0));
      },
    );

    testWidgets('RibbonBar Insert tab exposes enabled Pictures button', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      bool insertPictureCalled = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RibbonBar(
              state: state,
              onInsertPicture: () {
                insertPictureCalled = true;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Insert tab
      await tester.tap(find.text('Insert'));
      await tester.pumpAndSettle();

      // Verify Pictures button exists
      expect(find.text('Pictures'), findsOneWidget);

      // Tap Pictures button
      await tester.tap(find.text('Pictures'));
      await tester.pumpAndSettle();

      expect(insertPictureCalled, isTrue);
    });

    testWidgets(
      'PictureService inserts picture from bytes with sensible placement',
      (tester) async {
        SheetPicture? inserted;
        await tester.runAsync(() async {
          inserted = await PictureService.insertPictureFromBytes(
            state: state,
            bytes: samplePngBytes,
            fileName: 'imported.png',
          );
        });

        expect(inserted, isNotNull);
        final picture = inserted!;
        expect(picture.name, 'imported.png');
        expect(picture.width, greaterThan(0));
        expect(picture.height, greaterThan(0));
        expect(state.activeWorksheet.pictures.length, 1);
        expect(state.selectedPictureId, picture.id);

        // Undo removes picture
        state.undo();
        expect(state.activeWorksheet.pictures.isEmpty, isTrue);

        // Redo restores picture
        state.redo();
        expect(state.activeWorksheet.pictures.length, 1);
      },
    );

    testWidgets('GridViewport hotkeys handle picture deletion and deselect', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final picture = SheetPicture(
        id: 'pic_hotkey',
        bytes: samplePngBytes,
        left: 60.0,
        top: 60.0,
        width: 150.0,
        height: 100.0,
        originalWidth: 150.0,
        originalHeight: 100.0,
      );

      state.activeWorksheet.addPicture(picture);
      state.selectPicture('pic_hotkey');

      await tester.pumpWidget(MaterialApp(home: WorkbookScreen(state: state)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(state.selectedPictureId, 'pic_hotkey');

      // Press Delete key
      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Picture deleted
      expect(state.activeWorksheet.pictures.isEmpty, isTrue);
      expect(state.selectedPictureId, isNull);

      // Undo restores it
      state.undo();
      expect(state.activeWorksheet.pictures.length, 1);

      // Select again and test Escape key deselect
      state.selectPicture('pic_hotkey');
      expect(state.selectedPictureId, 'pic_hotkey');

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(state.selectedPictureId, isNull);
    });

    testWidgets(
      'Full Grid interaction: clicking unselected picture selects it, drag moves it, handle resizes without moving, empty cell deselects, and undo reverts',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final picture = SheetPicture(
          id: 'pic_interactive',
          bytes: samplePngBytes,
          left: 100.0,
          top: 100.0,
          width: 200.0,
          height: 100.0,
          originalWidth: 200.0,
          originalHeight: 100.0,
        );

        state.activeWorksheet.addPicture(picture);
        // Start UNSELECTED
        state.selectPicture(null);
        expect(state.selectedPictureId, isNull);

        await tester.pumpWidget(
          MaterialApp(home: WorkbookScreen(state: state)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        // 1. SELECT: Click on image selects picture
        final imageFinder = find.byType(Image);
        expect(imageFinder, findsOneWidget);

        await tester.tap(imageFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(state.selectedPictureId, 'pic_interactive');
        expect(find.byKey(const Key('picture_resize_handle')), findsOneWidget);
        expect(find.byKey(const Key('picture_delete_button')), findsOneWidget);

        // Underlying cell contents are not edited
        expect(state.isEditing, isFalse);

        // 2. MOVE: Dragging picture body moves it smoothly
        await tester.drag(imageFinder, const Offset(50, 40));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final moved = state.activeWorksheet.getPicture('pic_interactive')!;
        final movedLeft = moved.left;
        final movedTop = moved.top;
        expect(movedLeft, greaterThan(100.0));
        expect(movedTop, greaterThan(100.0));
        expect(moved.width, 200.0);
        expect(moved.height, 100.0);

        // 3. RESIZE: Dragging resize handle resizes picture WITHOUT moving position
        final handleFinder = find.byKey(const Key('picture_resize_handle'));
        expect(handleFinder, findsOneWidget);

        await tester.drag(handleFinder, const Offset(60, 30));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        final resized = state.activeWorksheet.getPicture('pic_interactive')!;
        expect(resized.left, equals(movedLeft)); // position DID NOT move
        expect(resized.top, equals(movedTop)); // position DID NOT move
        expect(resized.width, greaterThan(200.0));
        expect(
          resized.height,
          closeTo(resized.width / 2.0, 1.0),
        ); // aspect preserved

        // 4. UNDO / REDO restores geometry
        state.undo(); // undo resize
        await tester.pump();
        expect(
          state.activeWorksheet.getPicture('pic_interactive')!.width,
          200.0,
        );

        state.undo(); // undo move
        await tester.pump();
        expect(
          state.activeWorksheet.getPicture('pic_interactive')!.left,
          100.0,
        );
        expect(state.activeWorksheet.getPicture('pic_interactive')!.top, 100.0);

        state.redo(); // redo move
        await tester.pump();
        expect(
          state.activeWorksheet.getPicture('pic_interactive')!.left,
          equals(movedLeft),
        );

        // 5. DESELECT: Clicking outside on an empty grid area deselects picture
        // Top-left cell header area or distant cell at (600, 400)
        await tester.tapAt(const Offset(600, 400));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(state.selectedPictureId, isNull);
        expect(find.byKey(const Key('picture_resize_handle')), findsNothing);

        // 6. DELETE BUTTON: Re-select and click delete button removes picture
        await tester.tap(imageFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(state.selectedPictureId, 'pic_interactive');

        await tester.tap(find.byKey(const Key('picture_delete_button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        expect(state.activeWorksheet.pictures.isEmpty, isTrue);
        expect(state.selectedPictureId, isNull);

        // Undo restores deleted picture
        state.undo();
        await tester.pump();
        expect(state.activeWorksheet.pictures.length, 1);
      },
    );
  });
}
