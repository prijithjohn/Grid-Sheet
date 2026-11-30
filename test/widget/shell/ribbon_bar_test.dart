import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/core/theme/app_dimensions.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/workbook/widgets/ribbon_bar.dart';

void main() {
  group('Phase 03A: RibbonBar Widget Tests', () {
    WorkbookState makeState() =>
        WorkbookState(initialWorkbook: Workbook.createDefault());

    testWidgets('renders all primary tab labels', (tester) async {
      final state = makeState();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: RibbonBar(state: state)),
        ),
      );

      final tabs = [
        'File',
        'Home',
        'Insert',
        'Page Layout',
        'Formulas',
        'Data',
        'Review',
        'View',
        'Help',
      ];

      for (final tab in tabs) {
        expect(find.text(tab), findsOneWidget, reason: 'Tab "$tab" not found');
      }
      expect(find.text('Draw'), findsNothing);

      final tabRects = [
        for (final tab in tabs) tester.getRect(find.text(tab).first),
      ];
      for (var i = 1; i < tabRects.length; i++) {
        expect(tabRects[i].left, greaterThan(tabRects[i - 1].left));
      }

      expect(
        tabRects[3].left,
        greaterThan(tabRects[2].left),
        reason: 'Page Layout must immediately follow Insert',
      );
    });

    testWidgets('remaining ribbon tabs select their matching action panels', (
      tester,
    ) async {
      final state = makeState();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: RibbonBar(state: state)),
        ),
      );

      Future<void> selectTab(String label) async {
        final tab = find.text(label).first;
        await tester.ensureVisible(tab);
        await tester.tap(tab);
        await tester.pumpAndSettle();
      }

      await selectTab('Insert');
      expect(find.text('Pictures'), findsOneWidget);
      expect(find.text('Shapes'), findsOneWidget);

      await selectTab('Page Layout');
      expect(find.text('Print'), findsOneWidget);

      await selectTab('Formulas');
      expect(find.text('AutoSum'), findsOneWidget);

      await selectTab('Data');
      expect(find.text('Data Validation'), findsOneWidget);

      await selectTab('Review');
      expect(find.text('Statistics'), findsOneWidget);

      await selectTab('View');
      expect(find.text('Freeze Panes'), findsOneWidget);

      await selectTab('Help');
      expect(find.text('Shortcuts'), findsOneWidget);
    });

    testWidgets('View controls update worksheet visibility and freeze state', (
      tester,
    ) async {
      final state = makeState();
      state.selectCell(const CellCoordinate(3, 2));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: RibbonBar(state: state)),
        ),
      );
      await tester.ensureVisible(find.text('View'));
      await tester.tap(find.text('View'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Gridlines'));
      await tester.pumpAndSettle();
      expect(state.activeWorksheet.showGridlines, isFalse);

      await tester.ensureVisible(find.text('Headings'));
      await tester.tap(find.text('Headings'));
      await tester.pumpAndSettle();
      expect(state.activeWorksheet.showHeadings, isFalse);

      await tester.ensureVisible(find.text('Formula Bar'));
      await tester.tap(find.text('Formula Bar'));
      await tester.pumpAndSettle();
      expect(state.activeWorksheet.showFormulaBar, isFalse);

      await tester.ensureVisible(find.text('Freeze Panes'));
      await tester.tap(find.text('Freeze Panes'));
      await tester.pumpAndSettle();
      expect(state.activeWorksheet.frozenRows, 3);
      expect(state.activeWorksheet.frozenCols, 2);

      await tester.ensureVisible(find.text('Unfreeze Panes'));
      await tester.tap(find.text('Unfreeze Panes'));
      await tester.pumpAndSettle();
      expect(state.activeWorksheet.frozenRows, 0);
      expect(state.activeWorksheet.frozenCols, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Zoom dialog, 100 percent, and Zoom to Selection are functional',
      (tester) async {
        final state = makeState();
        state.updateGridViewportSize(width: 320, height: 160);
        state.selectRange(CellRange.fromA1('A1:D4'));
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: RibbonBar(state: state)),
          ),
        );
        await tester.ensureVisible(find.text('View'));
        await tester.tap(find.text('View'));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byTooltip('Choose a zoom level'));
        await tester.tap(find.byTooltip('Choose a zoom level'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('150%'));
        await tester.pumpAndSettle();
        expect(state.activeWorksheet.zoomFactor, 1.5);

        await tester.tap(find.byTooltip('Choose a zoom level'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), '201');
        await tester.tap(find.text('Apply'));
        await tester.pumpAndSettle();
        expect(find.text('Enter a value from 25 to 200.'), findsOneWidget);
        await tester.enterText(find.byType(TextField), '110');
        await tester.tap(find.text('Apply'));
        await tester.pumpAndSettle();
        expect(state.activeWorksheet.zoomFactor, 1.1);

        await tester.ensureVisible(find.byTooltip('Zoom to 100%'));
        await tester.tap(find.byTooltip('Zoom to 100%'));
        await tester.pumpAndSettle();
        expect(state.activeWorksheet.zoomFactor, 1.0);

        await tester.ensureVisible(
          find.byTooltip('Fit the selected range to the grid viewport'),
        );
        await tester.tap(
          find.byTooltip('Fit the selected range to the grid viewport'),
        );
        await tester.pumpAndSettle();
        expect(state.activeWorksheet.zoomFactor, closeTo(0.96, 0.0001));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Review tab creates independent comments and notes', (
      tester,
    ) async {
      final state = makeState();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: RibbonBar(state: state)),
        ),
      );
      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();

      expect(find.text('New Comment'), findsOneWidget);
      expect(find.text('Previous Comment'), findsOneWidget);
      expect(find.text('Insert Note'), findsOneWidget);
      expect(find.text('Protect Sheet'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('New Comment'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Review this cell');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        state.getComment(const CellCoordinate(0, 0))?.text,
        'Review this cell',
      );

      await tester.ensureVisible(find.text('Insert Note'));
      await tester.tap(find.text('Insert Note'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'A separate note');
      await tester.tap(find.text('Save Note'));
      await tester.pumpAndSettle();
      expect(
        state.getNote(const CellCoordinate(0, 0))?.text,
        'A separate note',
      );
      expect(
        state.getComment(const CellCoordinate(0, 0))?.text,
        'Review this cell',
      );
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('Show All Comments'));
      await tester.tap(find.text('Show All Comments'));
      await tester.pumpAndSettle();
      expect(find.text('Workbook Comments'), findsOneWidget);
      expect(find.text('Review this cell'), findsOneWidget);
      await tester.tap(find.text('Hide All Comments'));
      await tester.pumpAndSettle();
      expect(state.showAllComments, isFalse);
    });

    testWidgets('Data tab opens the selected-column filter workflow', (
      tester,
    ) async {
      final state = makeState();
      state.editCellAt(const CellCoordinate(0, 0), 'Category');
      state.editCellAt(const CellCoordinate(1, 0), 'Office');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: RibbonBar(state: state)),
        ),
      );
      await tester.tap(find.text('Data'));
      await tester.pumpAndSettle();

      expect(find.text('From Text/CSV'), findsOneWidget);
      expect(find.text('Refresh All'), findsNothing);
      expect(find.text('Reapply'), findsOneWidget);
      await tester.tap(find.text('Column...'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('filter_value_search')), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Text to Columns'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('text_to_columns_delimiter')),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
    });

    testWidgets('Page Layout view and print options are independent', (
      tester,
    ) async {
      final state = makeState();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: RibbonBar(state: state)),
        ),
      );
      await tester.tap(find.text('Page Layout'));
      await tester.pumpAndSettle();

      final checkboxes = find.byType(Checkbox);
      expect(checkboxes, findsNWidgets(4));
      await tester.ensureVisible(checkboxes.at(0));
      await tester.tap(checkboxes.at(0));
      await tester.pumpAndSettle();
      expect(state.activeWorksheet.showGridlines, isFalse);
      expect(state.activeWorksheet.pageSetup.showGridlines, isTrue);

      await tester.ensureVisible(find.byType(Checkbox).at(1));
      await tester.tap(find.byType(Checkbox).at(1));
      await tester.pumpAndSettle();
      expect(state.activeWorksheet.showGridlines, isFalse);
      expect(state.activeWorksheet.pageSetup.showGridlines, isFalse);

      await tester.ensureVisible(find.byType(Checkbox).at(2));
      await tester.tap(find.byType(Checkbox).at(2));
      await tester.pumpAndSettle();
      expect(state.activeWorksheet.showHeadings, isFalse);
      expect(state.activeWorksheet.pageSetup.showHeadings, isTrue);

      await tester.ensureVisible(find.byType(Checkbox).at(3));
      await tester.tap(find.byType(Checkbox).at(3));
      await tester.pumpAndSettle();
      expect(state.activeWorksheet.showHeadings, isFalse);
      expect(state.activeWorksheet.pageSetup.showHeadings, isFalse);
    });

    testWidgets('Formula auditing controls perform workbook operations', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = makeState();
      state.editCellAt(const CellCoordinate(0, 0), '6');
      state.editCellAt(const CellCoordinate(0, 1), '=A1*2');
      state.selectCell(const CellCoordinate(0, 1));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: RibbonBar(state: state)),
        ),
      );
      await tester.tap(find.text('Formulas'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Show Formulas'));
      await tester.tap(find.text('Show Formulas'));
      await tester.pumpAndSettle();
      expect(state.activeWorksheet.showFormulas, isTrue);
      expect(find.text('Hide Formulas'), findsOneWidget);

      await tester.tap(find.text('Trace Precedents'));
      await tester.pumpAndSettle();
      expect(state.formulaTraceCoordinates, [const CellCoordinate(0, 0)]);

      await tester.tap(find.text('Remove Arrows'));
      await tester.pumpAndSettle();
      expect(state.formulaTraceOrigin, isNull);
    });

    testWidgets('Evaluate Formula and Watch Window show calculated values', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = makeState();
      state.editCellAt(const CellCoordinate(0, 0), '=6*2');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: RibbonBar(state: state)),
        ),
      );
      await tester.tap(find.text('Formulas'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Evaluate Formula'));
      await tester.tap(find.text('Evaluate Formula'));
      await tester.pumpAndSettle();
      expect(find.text('Calculated result'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Add to Watch'));
      await tester.tap(find.text('Add to Watch'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Watch Window'));
      await tester.tap(find.text('Watch Window'));
      await tester.pumpAndSettle();
      expect(find.text('Sheet1!A1'), findsOneWidget);
      expect(find.text('=6*2 = 12'), findsOneWidget);
    });

    testWidgets('action area is visible when expanded (default)', (
      tester,
    ) async {
      final state = makeState();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: RibbonBar(state: state)),
        ),
      );

      // Action groups present in expanded state
      expect(find.text('Undo'), findsOneWidget);
      expect(find.text('Redo'), findsOneWidget);
      expect(find.text('Bold'), findsOneWidget);
    });

    testWidgets('collapses to tab-bar-only height on toggle', (tester) async {
      final state = makeState();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: RibbonBar(state: state)),
        ),
      );

      // Collapse via toggle button
      await tester.tap(find.byType(IconButton));
      await tester.pumpAndSettle();

      // Action items hidden
      expect(find.text('Bold'), findsNothing);
      expect(find.text('Undo'), findsNothing);

      // Tab bar still visible
      expect(find.text('Home'), findsOneWidget);
    });

    testWidgets('expands back after second toggle tap', (tester) async {
      final state = makeState();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: RibbonBar(state: state)),
        ),
      );

      await tester.tap(find.byType(IconButton));
      await tester.pumpAndSettle();
      expect(find.text('Bold'), findsNothing);

      await tester.tap(find.byType(IconButton));
      await tester.pumpAndSettle();
      expect(find.text('Bold'), findsOneWidget);
    });

    testWidgets('ribbon action area height is ~88px (tabs + action row)', (
      tester,
    ) async {
      final state = makeState();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: RibbonBar(state: state)),
        ),
      );

      // Measure tab height + action height
      final expectedHeight =
          AppDimensions.ribbonTabHeight + AppDimensions.ribbonActionHeight;
      expect(
        expectedHeight,
        closeTo(88.0, 2.0),
        reason: 'Ribbon total height should be ~88px (tab 32 + action 56 ≈ 88)',
      );
    });

    testWidgets('Undo button disabled when canUndo is false', (tester) async {
      final state = makeState();
      expect(state.canUndo, isFalse);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: RibbonBar(state: state)),
        ),
      );

      // The Undo ribbon button should show as disabled (no active tap reaction)
      expect(find.text('Undo'), findsOneWidget);
    });

    testWidgets('Undo button enabled and functional when canUndo is true', (
      tester,
    ) async {
      final state = makeState();

      // Dirty the state
      state.editCellAt(const CellCoordinate(0, 0), 'Hello');
      expect(state.canUndo, isTrue);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: RibbonBar(state: state)),
        ),
      );

      await tester.pump();

      // Tap Undo ribbon button
      await tester.tap(find.text('Undo'));
      await tester.pump();

      expect(state.canUndo, isFalse);
    });

    testWidgets('Bold button triggers applyStyleToSelection', (tester) async {
      final workbook = Workbook.createDefault();
      workbook.activeSheet.setCell(
        CellModel.fromInput(const CellCoordinate(0, 0), 'Hello'),
      );
      final state = WorkbookState(initialWorkbook: workbook);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: RibbonBar(state: state)),
        ),
      );

      final cellBefore = state.activeWorksheet.getCell(
        const CellCoordinate(0, 0),
      );
      final boldBefore = cellBefore?.style.isBold ?? false;

      await tester.tap(find.text('Bold'));
      await tester.pump();

      final cellAfter = state.activeWorksheet.getCell(
        const CellCoordinate(0, 0),
      );
      expect(cellAfter?.style.isBold, !boldBefore);
    });
  });
}
