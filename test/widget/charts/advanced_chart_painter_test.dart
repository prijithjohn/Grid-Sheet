import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/charts/widgets/sheet_chart_painter.dart';

void main() {
  group('Advanced Chart Painter Widget Tests', () {
    late Worksheet sheet;

    setUp(() {
      sheet = Worksheet(id: 's1', name: 'Sales');

      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(0, 0),
          rawInput: 'Quarter',
          computedValue: TextCellValue('Quarter'),
        ),
      );
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(0, 1),
          rawInput: 'Revenue',
          computedValue: TextCellValue('Revenue'),
        ),
      );
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(0, 2),
          rawInput: 'Expenses',
          computedValue: TextCellValue('Expenses'),
        ),
      );

      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(1, 0),
          rawInput: 'Q1',
          computedValue: TextCellValue('Q1'),
        ),
      );
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(1, 1),
          rawInput: '500',
          computedValue: NumberCellValue(500),
        ),
      );
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(1, 2),
          rawInput: '300',
          computedValue: NumberCellValue(300),
        ),
      );

      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(2, 0),
          rawInput: 'Q2',
          computedValue: TextCellValue('Q2'),
        ),
      );
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(2, 1),
          rawInput: '600',
          computedValue: NumberCellValue(600),
        ),
      );
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(2, 2),
          rawInput: '400',
          computedValue: NumberCellValue(400),
        ),
      );
    });

    testWidgets(
      'paints Area, Doughnut, Scatter, and Combo charts cleanly without error',
      (tester) async {
        final multiRange = CellRange(
          const CellCoordinate(0, 0),
          const CellCoordinate(2, 2),
        );
        final singleRange = CellRange(
          const CellCoordinate(0, 0),
          const CellCoordinate(2, 1),
        );

        for (final type in [
          ChartType.area,
          ChartType.doughnut,
          ChartType.scatter,
          ChartType.combo,
        ]) {
          final chart = SheetChart(
            id: 'test_${type.name}',
            type: type,
            sourceRange: type == ChartType.doughnut ? singleRange : multiRange,
            title: '${type.displayName} Test',
            width: 400,
            height: 300,
          );

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: CustomPaint(
                  size: const Size(400, 300),
                  painter: SheetChartPainter(worksheet: sheet, chart: chart),
                ),
              ),
            ),
          );

          // Verification: painted successfully without exception
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
