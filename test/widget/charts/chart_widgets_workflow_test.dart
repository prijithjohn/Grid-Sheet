import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:grid_sheet/app/state/selection_state.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/charts/dialogs/chart_config_dialog.dart';
import 'package:grid_sheet/features/charts/widgets/sheet_chart_item_widget.dart';
import 'package:grid_sheet/features/workbook/widgets/ribbon_bar.dart';

void main() {
  group('ChartConfigDialog & Chart Widgets Workflow', () {
    late WorkbookState state;

    setUp(() {
      final sheet = Worksheet(id: 'sheet1', name: 'Sheet1');
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Product'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'Revenue'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'Apple'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 1), '120'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(2, 0), 'Banana'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(2, 1), '180'));

      final workbook = Workbook(
        id: 'wb1',
        title: 'ChartTest.xlsx',
        initialSheets: [sheet],
      );

      state = WorkbookState(
        initialWorkbook: workbook,
        initialSelection: SelectionState(
          primaryCell: const CellCoordinate(0, 0),
          activeRange: CellRange.fromBounds(
            topRow: 0,
            bottomRow: 2,
            leftCol: 0,
            rightCol: 1,
          ),
        ),
      );
    });

    testWidgets(
      'ChartConfigDialog displays options, preview, and cancels cleanly',
      (tester) async {
        SheetChart? result;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () async {
                    result = await ChartConfigDialog.show(
                      context,
                      state: state,
                      initialRange: state.selection.activeRange,
                      initialType: ChartType.column,
                    );
                  },
                  child: const Text('Insert Chart'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Insert Chart'));
        await tester.pumpAndSettle();

        expect(find.text('Insert Chart'), findsAtLeastNWidgets(1));
        expect(find.text('Data Range'), findsOneWidget);
        expect(find.text('First row as headers'), findsOneWidget);
        expect(find.text('First col as labels'), findsOneWidget);
        expect(find.text('Legend'), findsOneWidget);
        expect(find.byType(CustomPaint), findsWidgets);

        // Verify chart type toggle buttons exist
        expect(find.text('Column'), findsWidgets);
        expect(find.text('Bar'), findsWidgets);
        expect(find.text('Line'), findsWidgets);
        expect(find.text('Pie'), findsWidgets);

        // Cancel dialog
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        expect(result, isNull);
        expect(state.activeWorksheet.charts.isEmpty, isTrue);
      },
    );

    testWidgets('ChartConfigDialog validates invalid range input', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => ChartConfigDialog.show(
                  context,
                  state: state,
                  initialRange: state.selection.activeRange,
                  initialType: ChartType.column,
                ),
                child: const Text('Open Dialog'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      // Enter an invalid range in the textfield
      final rangeField = find.byType(TextField).first;
      await tester.enterText(rangeField, 'NOT_A_RANGE');
      await tester.pumpAndSettle();

      // Preview displays guidance to enter a valid range
      expect(find.textContaining('valid range'), findsOneWidget);

      // Attempting to confirm displays error message
      await tester.tap(find.text('Insert Chart').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('Invalid range'), findsOneWidget);
    });

    testWidgets('ChartConfigDialog creates and returns chart on confirmation', (
      tester,
    ) async {
      SheetChart? inserted;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  inserted = await ChartConfigDialog.show(
                    context,
                    state: state,
                    initialRange: state.selection.activeRange,
                    initialType: ChartType.bar,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Change title
      final titleField = find.byType(TextField).at(1);
      await tester.enterText(titleField, 'Fruit Sales');
      await tester.pumpAndSettle();

      // Confirm
      await tester.tap(find.text('Insert Chart').last);
      await tester.pumpAndSettle();

      expect(inserted, isNotNull);
      expect(inserted!.type, ChartType.bar);
      expect(inserted!.title, 'Fruit Sales');
      expect(state.activeWorksheet.charts.length, 1);
      expect(state.activeWorksheet.charts.first.title, 'Fruit Sales');
    });

    testWidgets(
      'RibbonBar Insert tab exposes Column, Bar, Line, Pie triggers',
      (tester) async {
        tester.view.physicalSize = const Size(1920, 1080);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: RibbonBar(state: state)),
          ),
        );
        await tester.pumpAndSettle();

        // Switch to Insert tab
        await tester.tap(find.text('Insert'));
        await tester.pumpAndSettle();

        // Verify Column, Bar, Line, Pie buttons exist
        expect(find.text('Column'), findsOneWidget);
        expect(find.text('Bar'), findsOneWidget);
        expect(find.text('Line'), findsOneWidget);
        expect(find.text('Pie'), findsOneWidget);

        // Tap Column
        await tester.tap(find.text('Column'));
        await tester.pumpAndSettle();

        // ChartConfigDialog opens
        expect(find.text('Insert Chart'), findsAtLeastNWidgets(1));
        expect(find.text('Cancel'), findsOneWidget);

        // Cancel to close
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'SheetChartItemWidget renders selection border, toolbar, and deletes cleanly',
      (tester) async {
        final chart = SheetChart(
          id: 'c1',
          type: ChartType.column,
          sourceRange: CellRange.fromBounds(
            topRow: 0,
            bottomRow: 2,
            leftCol: 0,
            rightCol: 1,
          ),
          left: 20,
          top: 30,
          width: 360,
          height: 240,
          title: 'Product Revenue',
          hasSeriesHeaders: true,
          hasCategoryLabels: true,
          showLegend: true,
        );

        state.activeWorksheet.addChart(chart);
        state.selectChart('c1');

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Stack(
                children: [
                  SheetChartItemWidget(
                    state: state,
                    chart: chart,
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

        // Custom painter is present
        expect(find.byType(CustomPaint), findsWidgets);

        // Action toolbar is present because isSelected == true
        expect(find.byTooltip('Edit Chart'), findsOneWidget);
        expect(find.byTooltip('Delete Chart'), findsOneWidget);

        // Tap delete button
        await tester.tap(find.byTooltip('Delete Chart'));
        await tester.pumpAndSettle();

        // Chart should be removed from activeSheet
        expect(state.activeWorksheet.charts.isEmpty, isTrue);

        // Undo restores it
        state.undo();
        expect(state.activeWorksheet.charts.length, 1);
      },
    );
  });
}
