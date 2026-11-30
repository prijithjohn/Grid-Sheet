import 'package:flutter_test/flutter_test.dart';

import 'package:grid_sheet/core/commands/commands.dart';
import 'package:grid_sheet/data/serialization/workbook_serializer.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('SheetChart Data Extraction & Validation', () {
    late Worksheet sheet;

    setUp(() {
      sheet = Worksheet(id: 'sheet1', name: 'Sheet1');
    });

    test('Extracts single-series data with category labels and headers', () {
      // Product | Revenue
      // Apple   | 120
      // Banana  | 180
      // Orange  | 90
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Product'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'Revenue'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'Apple'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 1), '120'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(2, 0), 'Banana'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(2, 1), '180'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(3, 0), 'Orange'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(3, 1), '90'));

      final range = CellRange.fromBounds(
        topRow: 0,
        bottomRow: 3,
        leftCol: 0,
        rightCol: 1,
      );

      final result = ChartDataExtractor.extract(
        sheet,
        range,
        type: ChartType.column,
        hasSeriesHeaders: true,
        hasCategoryLabels: true,
      );

      expect(result.isValid, isTrue);
      expect(result.validationError, isNull);
      expect(result.categories, ['Apple', 'Banana', 'Orange']);
      expect(result.series.length, 1);
      expect(result.series[0].name, 'Revenue');
      expect(result.series[0].values, [120.0, 180.0, 90.0]);
    });

    test('Extracts multiple-series data for Column, Bar, and Line charts', () {
      // Month | 2023 | 2024
      // Jan   | 100  | 150
      // Feb   | 120  | 160
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Month'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), '2023'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 2), '2024'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'Jan'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 1), '100'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 2), '150'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(2, 0), 'Feb'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(2, 1), '120'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(2, 2), '160'));

      final range = CellRange.fromBounds(
        topRow: 0,
        bottomRow: 2,
        leftCol: 0,
        rightCol: 2,
      );

      for (final type in [ChartType.column, ChartType.bar, ChartType.line]) {
        final result = ChartDataExtractor.extract(
          sheet,
          range,
          type: type,
          hasSeriesHeaders: true,
          hasCategoryLabels: true,
        );

        expect(result.isValid, isTrue, reason: 'Failed for type $type');
        expect(result.categories, ['Jan', 'Feb']);
        expect(result.series.length, 2);
        expect(result.series[0].name, '2023');
        expect(result.series[0].values, [100.0, 120.0]);
        expect(result.series[1].name, '2024');
        expect(result.series[1].values, [150.0, 160.0]);
      }
    });

    test('Validates Pie chart single series constraint', () {
      // Month | 2023 | 2024
      // Jan   | 100  | 150
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Month'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), '2023'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 2), '2024'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'Jan'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 1), '100'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 2), '150'));

      final range = CellRange.fromBounds(
        topRow: 0,
        bottomRow: 1,
        leftCol: 0,
        rightCol: 2,
      );

      final result = ChartDataExtractor.extract(
        sheet,
        range,
        type: ChartType.pie,
        hasSeriesHeaders: true,
        hasCategoryLabels: true,
      );

      expect(result.isValid, isFalse);
      expect(result.validationError, contains('single numerical series'));
    });

    test('Validates Pie chart with non-positive values', () {
      // Product | Share
      // A       | -50
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Product'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'Share'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'A'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 1), '-50'));

      final range = CellRange.fromBounds(
        topRow: 0,
        bottomRow: 1,
        leftCol: 0,
        rightCol: 1,
      );

      final result = ChartDataExtractor.extract(
        sheet,
        range,
        type: ChartType.pie,
        hasSeriesHeaders: true,
        hasCategoryLabels: true,
      );

      expect(result.isValid, isFalse);
      expect(result.validationError, contains('positive numerical value'));
    });

    test(
      'Handles blank and non-numeric cells gracefully without fabrication',
      () {
        // Item | Sales
        // A    | 100
        // B    | [blank]
        // C    | "Not a number"
        // D    | "$250.50"
        // E    | "1,200"
        sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Item'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'Sales'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'A'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(1, 1), '100'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(2, 0), 'B'));
        // B1 left blank
        sheet.setCell(Cell.fromInput(const CellCoordinate(3, 0), 'C'));
        sheet.setCell(
          Cell.fromInput(const CellCoordinate(3, 1), 'Not a number'),
        );
        sheet.setCell(Cell.fromInput(const CellCoordinate(4, 0), 'D'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(4, 1), '\$250.50'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(5, 0), 'E'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(5, 1), '1,200'));

        final range = CellRange.fromBounds(
          topRow: 0,
          bottomRow: 5,
          leftCol: 0,
          rightCol: 1,
        );

        final result = ChartDataExtractor.extract(
          sheet,
          range,
          type: ChartType.column,
          hasSeriesHeaders: true,
          hasCategoryLabels: true,
        );

        expect(result.isValid, isTrue);
        expect(result.categories, ['A', 'B', 'C', 'D', 'E']);
        final values = result.series[0].values;
        expect(values[0], 100.0);
        expect(values[1], isNull); // Blank cell is null, not 0
        expect(values[2], isNull); // Invalid text is null, not fabricated
        expect(values[3], 250.50); // Currency parsed
        expect(values[4], 1200.0); // Thousands separator parsed
      },
    );

    test('Fails validation when no numerical data exists', () {
      // Just text in range
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Header1'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'Header2'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'Word1'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 1), 'Word2'));

      final range = CellRange.fromBounds(
        topRow: 0,
        bottomRow: 1,
        leftCol: 0,
        rightCol: 1,
      );

      final result = ChartDataExtractor.extract(
        sheet,
        range,
        type: ChartType.column,
        hasSeriesHeaders: true,
        hasCategoryLabels: true,
      );

      expect(result.isValid, isFalse);
      expect(result.validationError, contains('no numerical data'));
    });

    test('Data updates reflect dynamically without recreating chart model', () {
      // Initially: Apple -> 100
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Fruit'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'Qty'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'Apple'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 1), '100'));

      final range = CellRange.fromBounds(
        topRow: 0,
        bottomRow: 1,
        leftCol: 0,
        rightCol: 1,
      );

      final initialData = ChartDataExtractor.extract(
        sheet,
        range,
        type: ChartType.column,
        hasSeriesHeaders: true,
        hasCategoryLabels: true,
      );
      expect(initialData.series[0].values[0], 100.0);

      // Mutate cell value in worksheet
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 1), '350'));

      final updatedData = ChartDataExtractor.extract(
        sheet,
        range,
        type: ChartType.column,
        hasSeriesHeaders: true,
        hasCategoryLabels: true,
      );
      expect(updatedData.series[0].values[0], 350.0);
    });
  });

  group('SheetChart Commands & Undo/Redo', () {
    late Worksheet sheet;
    late CommandStack commandStack;

    setUp(() {
      sheet = Worksheet(id: 'sheet1', name: 'Sheet1');
      commandStack = CommandStack();
    });

    test(
      'InsertChartCommand adds chart, undo removes it, redo restores it',
      () {
        final chart = SheetChart(
          id: 'chart_1',
          type: ChartType.column,
          sourceRange: CellRange.fromBounds(
            topRow: 0,
            bottomRow: 3,
            leftCol: 0,
            rightCol: 1,
          ),
          left: 50,
          top: 60,
          width: 400,
          height: 250,
          title: 'Quarterly Sales',
          hasSeriesHeaders: true,
          hasCategoryLabels: true,
          showLegend: true,
        );

        final insertCmd = InsertChartCommand(worksheet: sheet, chart: chart);
        commandStack.execute(insertCmd);

        expect(sheet.charts.length, 1);
        expect(sheet.charts.first.id, 'chart_1');
        expect(sheet.charts.first.title, 'Quarterly Sales');

        // Undo
        commandStack.undo();
        expect(sheet.charts.isEmpty, isTrue);

        // Redo
        commandStack.redo();
        expect(sheet.charts.length, 1);
        expect(sheet.charts.first.id, 'chart_1');
      },
    );

    test(
      'DeleteChartCommand removes chart, undo restores it, redo deletes it',
      () {
        final chart = SheetChart(
          id: 'chart_del',
          type: ChartType.pie,
          sourceRange: CellRange.fromBounds(
            topRow: 0,
            bottomRow: 2,
            leftCol: 0,
            rightCol: 1,
          ),
          left: 100,
          top: 100,
          width: 350,
          height: 250,
          title: 'Market Share',
          hasSeriesHeaders: true,
          hasCategoryLabels: true,
          showLegend: true,
        );

        sheet.addChart(chart);
        expect(sheet.charts.length, 1);

        final delCmd = DeleteChartCommand(worksheet: sheet, chart: chart);
        commandStack.execute(delCmd);

        expect(sheet.charts.isEmpty, isTrue);

        // Undo restores chart
        commandStack.undo();
        expect(sheet.charts.length, 1);
        expect(sheet.charts.first.id, 'chart_del');
        expect(sheet.charts.first.title, 'Market Share');

        // Redo deletes chart again
        commandStack.redo();
        expect(sheet.charts.isEmpty, isTrue);
      },
    );

    test('UpdateChartCommand changes properties and restores previous state on undo', () {
      final initialChart = SheetChart(
        id: 'chart_upd',
        type: ChartType.column,
        sourceRange: CellRange.fromBounds(
          topRow: 0,
          bottomRow: 3,
          leftCol: 0,
          rightCol: 1,
        ),
        left: 20,
        top: 30,
        width: 400,
        height: 250,
        title: 'Old Title',
        hasSeriesHeaders: true,
        hasCategoryLabels: true,
        showLegend: true,
      );

      sheet.addChart(initialChart);

      final updatedChart = initialChart.copyWith(
        type: ChartType.line,
        title: 'New Line Title',
        left: 80,
        top: 90,
        width: 500,
        height: 300,
        showLegend: false,
      );

      final updateCmd = UpdateChartCommand(
        worksheet: sheet,
        oldChart: initialChart,
        newChart: updatedChart,
      );
      commandStack.execute(updateCmd);

      var current = sheet.getChart('chart_upd')!;
      expect(current.type, ChartType.line);
      expect(current.title, 'New Line Title');
      expect(current.left, 80);
      expect(current.top, 90);
      expect(current.width, 500);
      expect(current.height, 300);
      expect(current.showLegend, isFalse);

      // Undo restores original
      commandStack.undo();
      current = sheet.getChart('chart_upd')!;
      expect(current.type, ChartType.column);
      expect(current.title, 'Old Title');
      expect(current.left, 20);
      expect(current.top, 30);
      expect(current.width, 400);
      expect(current.height, 250);
      expect(current.showLegend, isTrue);

      // Redo reapplies modifications
      commandStack.redo();
      current = sheet.getChart('chart_upd')!;
      expect(current.type, ChartType.line);
      expect(current.title, 'New Line Title');
    });

    test('Chart commands never change or corrupt unrelated cell data', () {
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'KeepMeSafe'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(10, 10), '9999'));

      final chart = SheetChart(
        id: 'chart_safe',
        type: ChartType.bar,
        sourceRange: CellRange.fromBounds(
          topRow: 0,
          bottomRow: 1,
          leftCol: 0,
          rightCol: 1,
        ),
        left: 50,
        top: 50,
        width: 300,
        height: 200,
        title: 'Safe Test',
        hasSeriesHeaders: true,
        hasCategoryLabels: true,
        showLegend: true,
      );

      commandStack.execute(InsertChartCommand(worksheet: sheet, chart: chart));
      commandStack.execute(
        UpdateChartCommand(
          worksheet: sheet,
          oldChart: chart,
          newChart: chart.copyWith(title: 'Updated Safe Test'),
        ),
      );
      commandStack.execute(DeleteChartCommand(worksheet: sheet, chart: chart));
      commandStack.undo();
      commandStack.undo();
      commandStack.undo();

      expect(
        sheet.getCell(const CellCoordinate(0, 0))?.formattedText,
        'KeepMeSafe',
      );
      expect(
        sheet.getCell(const CellCoordinate(10, 10))?.formattedText,
        '9999',
      );
    });
  });

  group('SheetChart Persistence (.gsheet round-trip)', () {
    test('Serializes and deserializes charts in workbook JSON', () {
      final workbook = Workbook.createDefault(title: 'ChartWorkbook.xlsx');
      final sheet = workbook.sheets.first;

      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Month'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'Sales'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'Jan'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 1), '100'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(2, 0), 'Feb'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(2, 1), '200'));

      final chart1 = SheetChart(
        id: 'chart_col',
        type: ChartType.column,
        sourceRange: CellRange.fromBounds(
          topRow: 0,
          bottomRow: 2,
          leftCol: 0,
          rightCol: 1,
        ),
        left: 60,
        top: 80,
        width: 420,
        height: 260,
        title: 'Sales by Month',
        hasSeriesHeaders: true,
        hasCategoryLabels: true,
        showLegend: true,
      );

      final chart2 = SheetChart(
        id: 'chart_pie',
        type: ChartType.pie,
        sourceRange: CellRange.fromBounds(
          topRow: 0,
          bottomRow: 2,
          leftCol: 0,
          rightCol: 1,
        ),
        left: 500,
        top: 80,
        width: 320,
        height: 260,
        title: 'Share by Month',
        hasSeriesHeaders: true,
        hasCategoryLabels: true,
        showLegend: false,
      );

      sheet.addChart(chart1);
      sheet.addChart(chart2);

      // Serialize to JSON
      const serializer = WorkbookSerializer();
      final jsonStr = serializer.encode(workbook);
      expect(jsonStr, contains('chart_col'));
      expect(jsonStr, contains('chart_pie'));
      expect(jsonStr, contains('Sales by Month'));
      expect(jsonStr, contains('Share by Month'));

      // Deserialize back
      final restored = serializer.decode(jsonStr);
      final restoredSheet = restored.sheets.first;

      expect(restoredSheet.charts.length, 2);

      final restoredCol = restoredSheet.getChart('chart_col')!;
      expect(restoredCol.type, ChartType.column);
      expect(restoredCol.title, 'Sales by Month');
      expect(restoredCol.left, 60);
      expect(restoredCol.top, 80);
      expect(restoredCol.width, 420);
      expect(restoredCol.height, 260);
      expect(restoredCol.hasSeriesHeaders, isTrue);
      expect(restoredCol.hasCategoryLabels, isTrue);
      expect(restoredCol.showLegend, isTrue);
      expect(restoredCol.sourceRange.topRow, 0);
      expect(restoredCol.sourceRange.bottomRow, 2);
      expect(restoredCol.sourceRange.leftCol, 0);
      expect(restoredCol.sourceRange.rightCol, 1);

      final restoredPie = restoredSheet.getChart('chart_pie')!;
      expect(restoredPie.type, ChartType.pie);
      expect(restoredPie.title, 'Share by Month');
      expect(restoredPie.showLegend, isFalse);
    });
  });
}
