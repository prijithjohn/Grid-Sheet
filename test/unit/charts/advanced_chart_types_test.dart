import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('Feature 11: Advanced Chart Types Tests', () {
    late Worksheet sheet;

    setUp(() {
      sheet = Worksheet(id: 's1', name: 'ChartSheet');

      // Setup table: Month, Sales, Expenses
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(0, 0),
          rawInput: 'Month',
          computedValue: TextCellValue('Month'),
        ),
      );
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(0, 1),
          rawInput: 'Sales',
          computedValue: TextCellValue('Sales'),
        ),
      );
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(0, 2),
          rawInput: 'Expenses',
          computedValue: TextCellValue('Expenses'),
        ),
      );

      final data = [
        ['Jan', 100.0, 60.0],
        ['Feb', 150.0, 80.0],
        ['Mar', 200.0, 110.0],
      ];

      for (var r = 0; r < data.length; r++) {
        sheet.setCell(
          Cell(
            coordinate: CellCoordinate(r + 1, 0),
            rawInput: data[r][0] as String,
            computedValue: TextCellValue(data[r][0] as String),
          ),
        );
        sheet.setCell(
          Cell(
            coordinate: CellCoordinate(r + 1, 1),
            rawInput: (data[r][1] as double).toString(),
            computedValue: NumberCellValue(data[r][1] as double),
          ),
        );
        sheet.setCell(
          Cell(
            coordinate: CellCoordinate(r + 1, 2),
            rawInput: (data[r][2] as double).toString(),
            computedValue: NumberCellValue(data[r][2] as double),
          ),
        );
      }
    });

    test('ChartType enum supports new types and converts string properly', () {
      expect(ChartType.area.displayName, equals('Area'));
      expect(ChartType.doughnut.displayName, equals('Doughnut'));
      expect(ChartType.scatter.displayName, equals('Scatter'));
      expect(ChartType.combo.displayName, equals('Combo'));

      expect(ChartType.fromString('area'), equals(ChartType.area));
      expect(ChartType.fromString('doughnut'), equals(ChartType.doughnut));
      expect(ChartType.fromString('scatter'), equals(ChartType.scatter));
      expect(ChartType.fromString('combo'), equals(ChartType.combo));
    });

    test('ChartDataExtractor extracts data for Area and Combo charts', () {
      final range = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(3, 2),
      );

      final areaData = ChartDataExtractor.extract(
        sheet,
        range,
        type: ChartType.area,
      );
      expect(areaData.isValid, isTrue);
      expect(areaData.series.length, equals(2));
      expect(areaData.categories, equals(['Jan', 'Feb', 'Mar']));

      final comboData = ChartDataExtractor.extract(
        sheet,
        range,
        type: ChartType.combo,
      );
      expect(comboData.isValid, isTrue);
      expect(comboData.series.length, equals(2));
    });

    test('ChartDataExtractor enforces single-series constraint for Doughnut charts', () {
      final rangeMulti = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(3, 2),
      );
      final doughnutMulti = ChartDataExtractor.extract(
        sheet,
        rangeMulti,
        type: ChartType.doughnut,
      );
      expect(doughnutMulti.isValid, isFalse);
      expect(
        doughnutMulti.validationError,
        contains('Doughnut charts only support a single numerical series'),
      );

      final rangeSingle = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(3, 1),
      );
      final doughnutSingle = ChartDataExtractor.extract(
        sheet,
        rangeSingle,
        type: ChartType.doughnut,
      );
      expect(doughnutSingle.isValid, isTrue);
      expect(doughnutSingle.series.length, equals(1));
    });

    test('SheetChart model serializes and deserializes new types', () {
      final chart = SheetChart(
        id: 'c_area',
        type: ChartType.area,
        sourceRange: CellRange(
          const CellCoordinate(0, 0),
          const CellCoordinate(3, 2),
        ),
        title: 'Area Test',
      );

      final json = chart.toJson();
      expect(json['type'], equals('area'));

      final deserialized = SheetChart.fromJson(json);
      expect(deserialized.type, equals(ChartType.area));
      expect(deserialized.title, equals('Area Test'));
    });
  });
}
