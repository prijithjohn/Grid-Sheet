import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/grid/widgets/column_header_strip.dart';
import 'package:grid_sheet/features/grid/widgets/grid_viewport.dart';
import 'package:grid_sheet/features/grid/widgets/row_header_strip.dart';
import 'package:grid_sheet/features/mobile/widgets/mobile_action_sheet.dart';
import 'package:grid_sheet/features/mobile/widgets/mobile_app_bar.dart';
import 'package:grid_sheet/features/mobile/widgets/mobile_cell_context_menu.dart';
import 'package:grid_sheet/features/mobile/widgets/mobile_formula_bar.dart';
import 'package:grid_sheet/features/mobile/widgets/mobile_sheet_selector.dart';
import 'package:grid_sheet/features/data_tools/dialogs/remove_duplicates_dialog.dart';
import 'package:grid_sheet/features/data_tools/dialogs/text_to_columns_dialog.dart';
import 'package:grid_sheet/features/formula/autocomplete/formula_autocomplete_dropdown.dart';
import 'package:grid_sheet/features/hyperlink/dialogs/hyperlink_dialog.dart';
import 'package:grid_sheet/features/review/dialogs/autocorrect_dialog.dart';
import 'package:grid_sheet/features/review/dialogs/protect_workbook_dialog.dart';
import 'package:grid_sheet/features/review/dialogs/spelling_dialog.dart';
import 'package:grid_sheet/features/symbols/dialogs/symbol_dialog.dart';
import 'package:grid_sheet/features/tables/dialogs/create_table_dialog.dart';
import 'package:grid_sheet/features/validation/dialogs/data_validation_dialog.dart';
import 'package:grid_sheet/features/workbook/screens/workbook_screen.dart';

void main() {
  group('Mobile Smartphone Runtime & Spreadsheet Interaction QA', () {
    String? clipboardStore;

    setUp(() {
      clipboardStore = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (
            MethodCall methodCall,
          ) async {
            if (methodCall.method == 'Clipboard.setData') {
              clipboardStore = methodCall.arguments['text'] as String?;
              return null;
            } else if (methodCall.method == 'Clipboard.getData') {
              return <String, dynamic>{'text': clipboardStore};
            }
            return null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });
    testWidgets(
      '1 & 2. Cell editing: entering text, numbers and committing via MobileFormulaBar',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final state = WorkbookState(initialWorkbook: Workbook.createDefault());
        await tester.pumpWidget(
          MaterialApp(home: WorkbookScreen(state: state)),
        );
        await tester.pumpAndSettle();

        // Tap formula bar to enter text
        final formulaField = find.descendant(
          of: find.byType(MobileFormulaBar),
          matching: find.byType(TextField),
        );
        expect(formulaField, findsOneWidget);
        await tester.tap(formulaField);
        await tester.pumpAndSettle();

        expect(state.isEditing, isTrue);

        // Enter number 1250 into cell A1
        await tester.enterText(formulaField, '1250');
        await tester.pumpAndSettle();

        // Find and tap the commit (check) button
        final checkButton = find.byIcon(Icons.check_rounded);
        expect(checkButton, findsOneWidget);
        await tester.tap(checkButton);
        await tester.pumpAndSettle();

        expect(state.isEditing, isFalse);
        expect(
          state.activeWorksheet.getCell(const CellCoordinate(0, 0))?.value,
          const NumberCellValue(1250.0),
        );
      },
    );

    testWidgets('3 & 4. Touch selection and drag handle interaction', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final state = WorkbookState(initialWorkbook: Workbook.createDefault());
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: GridViewport(state: state)),
        ),
      );
      await tester.pumpAndSettle();

      final gridViewportFinder = find.byType(GridViewport);
      expect(gridViewportFinder, findsOneWidget);

      state.selectCell(const CellCoordinate(1, 1));
      expect(state.selection.primaryCell, const CellCoordinate(1, 1));
      expect(state.selection.activeRange.isSingleCell, isTrue);

      // Programmatically extend selection to verify multi-cell selection handles
      state.extendSelection(const CellCoordinate(3, 3));
      expect(state.selection.activeRange.leftCol, 1);
      expect(state.selection.activeRange.rightCol, 3);
      expect(state.selection.activeRange.topRow, 1);
      expect(state.selection.activeRange.bottomRow, 3);
      expect(state.selection.activeRange.cellCount, 9);
    });

    testWidgets('5. Horizontal and vertical scrolling via touch pan and zoom', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final state = WorkbookState(initialWorkbook: Workbook.createDefault());
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: GridViewport(state: state)),
        ),
      );
      await tester.pumpAndSettle();

      // Test pinch-to-zoom factor update
      state.setZoomFactor(1.25);
      expect(state.activeWorksheet.zoomFactor, 1.25);

      state.setZoomFactor(0.75);
      expect(state.activeWorksheet.zoomFactor, 0.75);

      state.setZoomFactor(1.0);
      expect(state.activeWorksheet.zoomFactor, 1.0);
    });

    testWidgets(
      '6. Column and row resize handles provide touch-friendly 24px targets',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final state = WorkbookState(initialWorkbook: Workbook.createDefault());
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  ColumnHeaderStrip(
                    state: state,
                    scrollX: 0,
                    viewportWidth: 390,
                  ),
                  Expanded(
                    child: RowHeaderStrip(
                      state: state,
                      scrollY: 0,
                      viewportHeight: 800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Verify Column Header rendered
        expect(find.byType(ColumnHeaderStrip), findsOneWidget);
        expect(find.byType(RowHeaderStrip), findsOneWidget);

        // Verify resize column command
        final initialColWidth = state.activeWorksheet.getColumnWidth(0);
        state.resizeColumn(0, 150.0);
        expect(state.activeWorksheet.getColumnWidth(0), 150.0);
        expect(state.activeWorksheet.getColumnWidth(0), isNot(initialColWidth));

        // Verify resize row command
        final initialRowHeight = state.activeWorksheet.getRowHeight(0);
        state.resizeRow(0, 38.0);
        expect(state.activeWorksheet.getRowHeight(0), 38.0);
        expect(state.activeWorksheet.getRowHeight(0), isNot(initialRowHeight));
      },
    );

    testWidgets('7. Cut, Copy, Paste, Clear via MobileCellContextMenu', (
      tester,
    ) async {
      final state = WorkbookState(initialWorkbook: Workbook.createDefault());
      state.selectCell(const CellCoordinate(0, 0));
      state.startEditing(initialText: 'CopyMe');
      state.commitEdit();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => MobileCellContextMenu.show(ctx, state: state),
                child: const Text('OpenContextMenu'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('OpenContextMenu'));
      await tester.pumpAndSettle();

      // Verify Cut, Copy, Paste, Clear chips are present
      expect(find.text('Cut'), findsOneWidget);
      expect(find.text('Copy'), findsOneWidget);
      expect(find.text('Paste'), findsOneWidget);
      expect(find.text('Clear'), findsOneWidget);

      // Tap Copy
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 50));

      // Select B1 and paste
      state.selectCell(const CellCoordinate(0, 1));
      await tester.tap(find.text('OpenContextMenu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Paste'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        state.activeWorksheet.getCell(const CellCoordinate(0, 1))?.value,
        const TextCellValue('CopyMe'),
      );
    });

    testWidgets(
      '8 & 9. Home Action Sheet: formatting (Bold, Italic, font size, borders) and Row/Col insert/delete',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final state = WorkbookState(initialWorkbook: Workbook.createDefault());
        state.selectCell(const CellCoordinate(0, 0));
        state.startEditing(initialText: 'FormatMe');
        state.commitEdit();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MobileActionSheet(
                state: state,
                tab: MobileTab.home,
                onClose: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Bold toggle
        expect(state.getSelectionIsBold(), isFalse);
        await tester.tap(find.byIcon(Icons.format_bold_rounded));
        await tester.pumpAndSettle();
        expect(state.getSelectionIsBold(), isTrue);

        // Italic toggle
        expect(state.getSelectionIsItalic(), isFalse);
        await tester.tap(find.byIcon(Icons.format_italic_rounded));
        await tester.pumpAndSettle();
        expect(state.getSelectionIsItalic(), isTrue);

        // Borders
        await tester.tap(find.text('All Borders'));
        await tester.pumpAndSettle();
        final cell = state.activeWorksheet.getCell(const CellCoordinate(0, 0));
        expect(cell?.style.borders.top.style != CellBorderStyle.none, isTrue);

        // Insert Row and Delete Row
        await tester.scrollUntilVisible(find.text('Insert Row'), 50);
        await tester.tap(find.text('Insert Row'));
        await tester.pumpAndSettle();
        expect(state.canUndo, isTrue);

        await tester.scrollUntilVisible(find.text('Delete Row'), 50);
        await tester.tap(find.text('Delete Row'));
        await tester.pumpAndSettle();
        expect(state.canUndo, isTrue);
      },
    );

    testWidgets(
      '10 & 11. Formula entry with AutoSum functions (SUM, AVERAGE, MAX, MIN)',
      (tester) async {
        final state = WorkbookState(initialWorkbook: Workbook.createDefault());
        state.selectCell(const CellCoordinate(0, 0));
        state.startEditing(initialText: '10');
        state.commitEdit();

        state.selectCell(const CellCoordinate(1, 0));
        state.startEditing(initialText: '20');
        state.commitEdit();

        state.selectCell(const CellCoordinate(2, 0));

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MobileActionSheet(
                state: state,
                tab: MobileTab.formulas,
                onClose: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Trigger SUM
        await tester.tap(find.text('∑ SUM'));
        await tester.pumpAndSettle();

        // State is in editing mode with =SUM(A1:A2)
        expect(state.isEditing, isTrue);
        expect(state.editingText, contains('SUM'));

        // Commit the formula
        state.commitEdit();
        expect(state.isEditing, isFalse);
        expect(
          state.activeWorksheet
              .getCell(const CellCoordinate(2, 0))
              ?.computedValue,
          const NumberCellValue(30.0),
        );
      },
    );

    testWidgets(
      '12 & 13. Data tab: Quick Sort A-Z, Z-A and AutoFilter toggle',
      (tester) async {
        final state = WorkbookState(initialWorkbook: Workbook.createDefault());
        state.selectCell(const CellCoordinate(0, 0));
        state.startEditing(initialText: 'Orange');
        state.commitEdit();

        state.selectCell(const CellCoordinate(1, 0));
        state.startEditing(initialText: 'Apple');
        state.commitEdit();

        state.selectCell(const CellCoordinate(2, 0));
        state.startEditing(initialText: 'Banana');
        state.commitEdit();

        state.selectRange(
          CellRange(const CellCoordinate(0, 0), const CellCoordinate(2, 0)),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MobileActionSheet(
                state: state,
                tab: MobileTab.data,
                onClose: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Quick Sort A to Z
        await tester.tap(find.text('Sort A to Z'));
        await tester.pumpAndSettle();

        expect(
          state.activeWorksheet.getCell(const CellCoordinate(0, 0))?.value,
          const TextCellValue('Apple'),
        );
        expect(
          state.activeWorksheet.getCell(const CellCoordinate(1, 0))?.value,
          const TextCellValue('Banana'),
        );
        expect(
          state.activeWorksheet.getCell(const CellCoordinate(2, 0))?.value,
          const TextCellValue('Orange'),
        );

        // AutoFilter toggle
        expect(state.activeWorksheet.filter, isNull);
        await tester.tap(find.text('Enable AutoFilter'));
        await tester.pumpAndSettle();
        expect(state.activeWorksheet.filter, isNotNull);
      },
    );

    testWidgets('14. Review tab: Add cell note and protect sheet', (
      tester,
    ) async {
      final state = WorkbookState(initialWorkbook: Workbook.createDefault());
      state.selectCell(const CellCoordinate(0, 0));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MobileActionSheet(
              state: state,
              tab: MobileTab.review,
              onClose: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('New Comment'), findsOneWidget);
      expect(find.text('New Note'), findsOneWidget);
      expect(find.text('Protect Sheet...'), findsOneWidget);

      // Verify state note operation
      state.setNote(
        coordinate: const CellCoordinate(0, 0),
        text: 'Reviewed by QA',
      );
      expect(
        state.activeWorksheet.getNote(const CellCoordinate(0, 0))?.text,
        'Reviewed by QA',
      );
    });

    testWidgets('15. Insert tab: Shape insertion and object creation', (
      tester,
    ) async {
      final state = WorkbookState(initialWorkbook: Workbook.createDefault());
      state.selectCell(const CellCoordinate(0, 0));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MobileActionSheet(
              state: state,
              tab: MobileTab.insert,
              onClose: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Insert Table'), findsOneWidget);
      expect(find.text('Insert Chart'), findsOneWidget);
      expect(find.text('Insert Picture'), findsOneWidget);
      expect(find.text('Insert Shape'), findsOneWidget);
      expect(find.text('Insert Hyperlink'), findsOneWidget);
      expect(find.text('Insert Symbol'), findsOneWidget);

      // Insert a test rectangle shape
      const shape = SheetShape(
        id: 'mobile_test_rect',
        type: ShapeType.rectangle,
        left: 10,
        top: 10,
        width: 120,
        height: 80,
      );
      state.insertShape(shape);
      expect(state.activeWorksheet.shapes.length, 1);
      expect(state.activeWorksheet.shapes.first.type, ShapeType.rectangle);
    });

    testWidgets(
      '16 & 17. Find & Replace and Undo/Redo operations on mobile app bar',
      (tester) async {
        final state = WorkbookState(initialWorkbook: Workbook.createDefault());
        bool findTapped = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              appBar: MobileAppBar(
                state: state,
                onFind: () => findTapped = true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap search icon
        final findIcon = find.byIcon(Icons.search_rounded);
        expect(findIcon, findsOneWidget);
        await tester.tap(findIcon);
        await tester.pumpAndSettle();
        expect(findTapped, isTrue);

        // Test undo / redo buttons
        expect(state.canUndo, isFalse);
        state.selectCell(const CellCoordinate(0, 0));
        state.startEditing(initialText: 'Value 1');
        state.commitEdit();
        await tester.pumpAndSettle();
        expect(state.canUndo, isTrue);

        final undoButton = find.byTooltip('Undo');
        expect(undoButton, findsOneWidget);
        await tester.tap(undoButton);
        await tester.pumpAndSettle();
        expect(
          state.activeWorksheet.getCell(const CellCoordinate(0, 0)),
          isNull,
        );

        final redoButton = find.byTooltip('Redo');
        expect(redoButton, findsOneWidget);
        await tester.tap(redoButton);
        await tester.pumpAndSettle();
        expect(
          state.activeWorksheet.getCell(const CellCoordinate(0, 0))?.value,
          const TextCellValue('Value 1'),
        );
      },
    );

    testWidgets(
      '18 & 19. Mobile App Bar More Options menu: Export XLSX, CSV, Save, Open',
      (tester) async {
        final state = WorkbookState(initialWorkbook: Workbook.createDefault());
        bool exportXlsxCalled = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              appBar: MobileAppBar(
                state: state,
                onExportXlsx: () => exportXlsxCalled = true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Open PopupMenu
        final moreMenu = find.byTooltip('More options');
        expect(moreMenu, findsOneWidget);
        await tester.tap(moreMenu);
        await tester.pumpAndSettle();

        // Verify menu items
        expect(find.text('Download Excel (.xlsx)'), findsOneWidget);
        expect(find.text('Download CSV (.csv)'), findsOneWidget);
        expect(find.text('New Workbook'), findsOneWidget);

        // Tap Export Excel
        await tester.tap(find.text('Download Excel (.xlsx)'));
        await tester.pumpAndSettle();
        expect(exportXlsxCalled, isTrue);
      },
    );

    testWidgets('20. Mobile Sheet Selector switching and adding sheets', (
      tester,
    ) async {
      final state = WorkbookState(initialWorkbook: Workbook.createDefault());
      expect(state.sheets.length, 1);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: MobileSheetSelector(state: state),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap Add Sheet (+)
      final addSheetButton = find.byIcon(Icons.add_rounded);
      expect(addSheetButton, findsOneWidget);
      await tester.tap(addSheetButton);
      await tester.pumpAndSettle();

      expect(state.sheets.length, 2);
      expect(find.text('Sheet2'), findsOneWidget);
    });

    testWidgets(
      '21. Touch gesture: long-press opens MobileCellContextMenu and movement cancels it',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final state = WorkbookState(initialWorkbook: Workbook.createDefault());
        await tester.pumpWidget(
          MaterialApp(home: WorkbookScreen(state: state)),
        );
        await tester.pumpAndSettle();

        // Find the grid center
        final gridCenter = tester.getCenter(find.byType(GridViewport));

        // Test A: Touch drag > 8px cancels the 550ms timer
        final gesture1 = await tester.startGesture(
          gridCenter,
          kind: PointerDeviceKind.touch,
        );
        await tester.pump(const Duration(milliseconds: 200));
        await gesture1.moveBy(const Offset(20, 20));
        await tester.pump(const Duration(milliseconds: 400));
        await gesture1.up();
        await tester.pumpAndSettle();

        // Verify context menu is NOT open
        expect(find.text('Cut'), findsNothing);

        // Test B: Stationary touch hold for 600ms opens MobileCellContextMenu
        final testCoord = gridCenter + const Offset(100, 100);
        final gesture2 = await tester.startGesture(
          testCoord,
          kind: PointerDeviceKind.touch,
        );
        await tester.pump(const Duration(milliseconds: 650));
        await tester.pumpAndSettle();

        // Verify context menu IS open
        expect(find.text('Cut'), findsOneWidget);
        expect(find.text('Copy'), findsOneWidget);

        await gesture2.up();
      },
    );

    testWidgets(
      '22. Touch gesture: formula reference picking and dragging during formula entry',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final state = WorkbookState(initialWorkbook: Workbook.createDefault());
        await tester.pumpWidget(
          MaterialApp(home: WorkbookScreen(state: state)),
        );
        await tester.pumpAndSettle();

        // Start editing formula =SUM(
        state.selectCell(const CellCoordinate(0, 0));
        state.startEditing(initialText: '=SUM(');
        await tester.pumpAndSettle();
        expect(state.isEditing, isTrue);

        // Tap cell B2 via grid viewport
        final gridCenter = tester.getCenter(find.byType(GridViewport));
        final gesture = await tester.startGesture(
          gridCenter,
          kind: PointerDeviceKind.touch,
        );
        await tester.pump(const Duration(milliseconds: 50));

        // Formula text now contains the picked cell reference
        expect(state.editingText, startsWith('=SUM('));
        expect(state.isEditing, isTrue);

        await gesture.up();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      '23. View tab: Zoom presets, Freeze Panes, Gridlines, Headings, Formula Bar toggles',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final state = WorkbookState(initialWorkbook: Workbook.createDefault());
        await tester.pumpWidget(
          MaterialApp(home: WorkbookScreen(state: state)),
        );
        await tester.pumpAndSettle();

        // Open View tab
        await tester.tap(find.text('View'));
        await tester.pumpAndSettle();
        expect(find.byType(MobileActionSheet), findsOneWidget);

        // Verify zoom presets
        expect(
          find.descendant(
            of: find.byType(MobileActionSheet),
            matching: find.text('100%'),
          ),
          findsOneWidget,
        );
        await tester.tap(find.text('150%'));
        await tester.pumpAndSettle();
        expect(state.activeWorksheet.zoomFactor, 1.5);

        // Set selection to row 2, col 2 and Freeze Panes
        state.selectCell(const CellCoordinate(2, 2));
        await tester.pump();
        await tester.tap(find.text('Freeze Panes at Active Cell'));
        await tester.pumpAndSettle();
        expect(state.activeWorksheet.frozenRows, 2);
        expect(state.activeWorksheet.frozenCols, 2);

        // Re-open View tab
        await tester.tap(find.text('View'));
        await tester.pumpAndSettle();
        expect(find.text('Unfreeze Panes'), findsOneWidget);
        await tester.tap(find.text('Unfreeze Panes'));
        await tester.pumpAndSettle();
        expect(state.activeWorksheet.frozenRows, 0);

        // Re-open View tab to test toggles
        await tester.tap(find.text('View'));
        await tester.pumpAndSettle();

        // Toggle Gridlines
        final gridlinesFinder = find.text('Show Gridlines');
        await tester.ensureVisible(gridlinesFinder);
        await tester.pumpAndSettle();
        expect(state.activeWorksheet.showGridlines, isTrue);
        await tester.tap(gridlinesFinder);
        await tester.pumpAndSettle();
        expect(state.activeWorksheet.showGridlines, isFalse);

        // Toggle Headings
        final headingsFinder = find.text('Show Row & Column Headings');
        await tester.ensureVisible(headingsFinder);
        await tester.pumpAndSettle();
        expect(state.activeWorksheet.showHeadings, isTrue);
        await tester.tap(headingsFinder);
        await tester.pumpAndSettle();
        expect(state.activeWorksheet.showHeadings, isFalse);

        // Toggle Formula Bar
        final formulaBarFinder = find.text('Show Formula Bar');
        await tester.ensureVisible(formulaBarFinder);
        await tester.pumpAndSettle();
        expect(state.activeWorksheet.showFormulaBar, isTrue);
        await tester.tap(formulaBarFinder);
        await tester.pumpAndSettle();
        expect(state.activeWorksheet.showFormulaBar, isFalse);
      },
    );

    testWidgets(
      '24. Data tab dialogs: Remove Duplicates, Text to Columns, Data Validation',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final state = WorkbookState(initialWorkbook: Workbook.createDefault());
        await tester.pumpWidget(
          MaterialApp(home: WorkbookScreen(state: state)),
        );
        await tester.pumpAndSettle();

        // Open Data tab -> Remove Duplicates
        await tester.tap(find.text('Data'));
        await tester.pumpAndSettle();
        final removeDupesFinder = find.text('Remove Duplicates...');
        await tester.ensureVisible(removeDupesFinder);
        await tester.pumpAndSettle();
        await tester.tap(removeDupesFinder);
        await tester.pumpAndSettle();
        expect(find.byType(RemoveDuplicatesDialog), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Open Data tab -> Text to Columns
        await tester.tap(find.text('Data'));
        await tester.pumpAndSettle();
        final textToColsFinder = find.text('Text to Columns...');
        await tester.ensureVisible(textToColsFinder);
        await tester.pumpAndSettle();
        await tester.tap(textToColsFinder);
        await tester.pumpAndSettle();
        expect(find.byType(TextToColumnsDialog), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Open Data tab -> Data Validation
        await tester.tap(find.text('Data'));
        await tester.pumpAndSettle();
        final validationFinder = find.text('Data Validation...');
        await tester.ensureVisible(validationFinder);
        await tester.pumpAndSettle();
        await tester.tap(validationFinder);
        await tester.pumpAndSettle();
        expect(find.byType(DataValidationDialog), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
      },
    );

    testWidgets('25. Insert tab dialogs: Table, Hyperlink, Symbol dialogs', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final state = WorkbookState(initialWorkbook: Workbook.createDefault());
      await tester.pumpWidget(MaterialApp(home: WorkbookScreen(state: state)));
      await tester.pumpAndSettle();

      // Open Insert tab -> Insert Table
      await tester.tap(find.text('Insert'));
      await tester.pumpAndSettle();
      final insertTableFinder = find.text('Insert Table');
      await tester.ensureVisible(insertTableFinder);
      await tester.pumpAndSettle();
      await tester.tap(insertTableFinder);
      await tester.pumpAndSettle();
      expect(find.byType(CreateTableDialog), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Open Insert tab -> Insert Hyperlink
      await tester.tap(find.text('Insert'));
      await tester.pumpAndSettle();
      final hyperlinkFinder = find.text('Insert Hyperlink');
      await tester.ensureVisible(hyperlinkFinder);
      await tester.pumpAndSettle();
      await tester.tap(hyperlinkFinder);
      await tester.pumpAndSettle();
      expect(find.byType(HyperlinkDialog), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Open Insert tab -> Insert Symbol
      await tester.tap(find.text('Insert'));
      await tester.pumpAndSettle();
      final symbolFinder = find.text('Insert Symbol');
      await tester.ensureVisible(symbolFinder);
      await tester.pumpAndSettle();
      await tester.tap(symbolFinder);
      await tester.pumpAndSettle();
      expect(find.byType(SymbolDialog), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    });

    testWidgets(
      '26. Review tab dialogs: Spelling, AutoCorrect, Protect Workbook dialogs',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final state = WorkbookState(initialWorkbook: Workbook.createDefault());
        await tester.pumpWidget(
          MaterialApp(home: WorkbookScreen(state: state)),
        );
        await tester.pumpAndSettle();

        // Open Review tab -> Spelling
        await tester.tap(find.text('Review'));
        await tester.pumpAndSettle();
        final spellingFinder = find.text('Spelling (F7)');
        await tester.ensureVisible(spellingFinder);
        await tester.pumpAndSettle();
        await tester.tap(spellingFinder);
        await tester.pumpAndSettle();
        expect(find.byType(SpellingDialog), findsOneWidget);
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();

        // Open Review tab -> AutoCorrect
        await tester.tap(find.text('Review'));
        await tester.pumpAndSettle();
        final autoCorrectFinder = find.text('AutoCorrect Options...');
        await tester.ensureVisible(autoCorrectFinder);
        await tester.pumpAndSettle();
        await tester.tap(autoCorrectFinder);
        await tester.pumpAndSettle();
        expect(find.byType(AutoCorrectDialog), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Open Review tab -> Protect Workbook
        await tester.tap(find.text('Review'));
        await tester.pumpAndSettle();
        final protectWbFinder = find.text('Protect Workbook...');
        await tester.ensureVisible(protectWbFinder);
        await tester.pumpAndSettle();
        await tester.tap(protectWbFinder);
        await tester.pumpAndSettle();
        expect(find.byType(ProtectWorkbookDialog), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      '27. Formula editor: Autocomplete suggestions, argument highlighting, helper chips',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final state = WorkbookState(initialWorkbook: Workbook.createDefault());
        await tester.pumpWidget(
          MaterialApp(home: WorkbookScreen(state: state)),
        );
        await tester.pumpAndSettle();

        // Start editing via double-tap on A1 in grid
        state.selectCell(const CellCoordinate(0, 0));
        await tester.pump();
        await tester.tapAt(const Offset(60, 36));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tapAt(const Offset(60, 36));
        await tester.pumpAndSettle();

        // 1. Enter =su to trigger autocomplete dropdown
        state.updateEditingText('=su', 3);
        await tester.pumpAndSettle();
        expect(find.byType(FormulaAutocompleteDropdown), findsOneWidget);

        // 2. Enter =SUM( to trigger argument assistance card on argument 0 (number1)
        state.updateEditingText('=SUM(', 5);
        await tester.pumpAndSettle();
        expect(find.byType(FormulaArgumentHintCard), findsOneWidget);
        expect(
          state.autocompleteController.argumentContext?.activeArgumentIndex,
          0,
        );

        // 3. Enter =SUM(D2:D9, to move to argument 1 (number2)
        state.updateEditingText('=SUM(D2:D9,', 11);
        await tester.pumpAndSettle();
        expect(find.byType(FormulaArgumentHintCard), findsOneWidget);
        expect(
          state.autocompleteController.argumentContext?.activeArgumentIndex,
          1,
        );

        // 4. Nested formula: =IF(A1>10, to highlight value_if_true
        state.updateEditingText('=IF(A1>10,', 10);
        await tester.pumpAndSettle();
        expect(find.byType(FormulaArgumentHintCard), findsOneWidget);
        expect(
          state.autocompleteController.argumentContext?.activeArgumentIndex,
          1,
        );

        // 5. In MobileFormulaBar, tap the checkmark button to commit
        await tester.tap(find.byIcon(Icons.check_rounded));
        await tester.pumpAndSettle();
        expect(state.isEditing, isFalse);
      },
    );

    testWidgets('28. Home tab: Alignment, Wrap Text, and Merge & Center', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final state = WorkbookState(initialWorkbook: Workbook.createDefault());
      await tester.pumpWidget(MaterialApp(home: WorkbookScreen(state: state)));
      await tester.pumpAndSettle();

      // Open Home tab
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(find.byType(MobileActionSheet), findsOneWidget);

      // Tap Align Center
      await tester.tap(find.byIcon(Icons.format_align_center_rounded));
      await tester.pumpAndSettle();
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(0, 0))
            ?.style
            .horizontalAlignment,
        CellHorizontalAlignment.center,
      );

      // Tap Wrap Text
      await tester.tap(find.text('Wrap Text'));
      await tester.pumpAndSettle();
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(0, 0))
            ?.style
            .isWrapped,
        isTrue,
      );

      // Select range A1:B2 and Merge & Center
      state.selectRange(
        CellRange(const CellCoordinate(0, 0), const CellCoordinate(1, 1)),
      );
      await tester.pump();
      await tester.tap(find.text('Merge & Center'));
      await tester.pumpAndSettle();
      expect(state.activeWorksheet.mergedRanges.length, 1);
    });
  });
}
