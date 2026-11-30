import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('Feature 10: Data Profiler & Statistics Tests', () {
    late Worksheet sheet;

    setUp(() {
      sheet = Worksheet(id: 's1', name: 'ProfileTest');

      // Column 0: Numeric data (Header: Score)
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(0, 0),
          rawInput: 'Score',
          computedValue: TextCellValue('Score'),
        ),
      );
      final scores = [
        10.0,
        20.0,
        20.0,
        30.0,
        40.0,
        50.0,
        1000.0,
      ]; // 1000 is an outlier
      for (var r = 0; r < scores.length; r++) {
        sheet.setCell(
          Cell(
            coordinate: CellCoordinate(r + 1, 0),
            rawInput: scores[r].toString(),
            computedValue: NumberCellValue(scores[r]),
          ),
        );
      }

      // Column 1: Categorical text data (Header: Department)
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(0, 1),
          rawInput: 'Department',
          computedValue: TextCellValue('Department'),
        ),
      );
      final depts = ['IT', 'HR', 'IT', 'Sales', 'IT', 'Sales'];
      for (var r = 0; r < depts.length; r++) {
        sheet.setCell(
          Cell(
            coordinate: CellCoordinate(r + 1, 1),
            rawInput: depts[r],
            computedValue: TextCellValue(depts[r]),
          ),
        );
      }
    });

    test('profileColumn calculates comprehensive numeric statistics and detects outliers', () {
      final profile = DataProfiler.profileColumn(
        sheet,
        0,
        startRow: 0,
        endRow: 7,
        hasHeader: true,
      );

      expect(profile.columnName, equals('Score'));
      expect(profile.inferredType, equals(ColumnDataType.numeric));
      expect(profile.totalRows, equals(7));
      expect(profile.filledCount, equals(7));
      expect(profile.emptyCount, equals(0));
      expect(profile.emptyPercentage, equals(0.0));

      // Sum: 10 + 20 + 20 + 30 + 40 + 50 + 1000 = 1170
      expect(profile.sum, equals(1170.0));
      expect(profile.average, closeTo(1170.0 / 7, 0.01));
      expect(profile.min, equals(10.0));
      expect(profile.max, equals(1000.0));
      expect(profile.median, equals(30.0));
      expect(profile.stdDev, isNotNull);
      expect(profile.stdDev!, greaterThan(0.0));

      // Outlier detection: 1000 is an outlier
      expect(profile.outliers, contains(1000.0));

      // Histogram bins
      expect(profile.histogramBins.length, equals(5));
      expect(profile.histogramBins.reduce((a, b) => a + b), equals(7));
    });

    test(
      'profileColumn calculates text statistics and frequency distribution',
      () {
        final profile = DataProfiler.profileColumn(
          sheet,
          1,
          startRow: 0,
          endRow: 6,
          hasHeader: true,
        );

        expect(profile.columnName, equals('Department'));
        expect(profile.inferredType, equals(ColumnDataType.text));
        expect(profile.totalRows, equals(6));
        expect(profile.filledCount, equals(6));
        expect(profile.distinctCount, equals(3)); // IT, HR, Sales

        // Frequencies: IT appears 3 times, Sales appears 2 times, HR appears 1 time
        expect(profile.topFrequencies['IT'], equals(3));
        expect(profile.topFrequencies['Sales'], equals(2));
        expect(profile.topFrequencies['HR'], equals(1));

        // Length metrics
        expect(profile.minLength, equals(2)); // 'IT', 'HR'
        expect(profile.maxLength, equals(5)); // 'Sales'
        expect(profile.averageLength, isNotNull);
      },
    );

    test('profileColumn detects empty and partially populated columns', () {
      final emptyProfile = DataProfiler.profileColumn(
        sheet,
        5,
        startRow: 0,
        endRow: 5,
        hasHeader: false,
      );

      expect(emptyProfile.inferredType, equals(ColumnDataType.empty));
      expect(emptyProfile.filledCount, equals(0));
      expect(emptyProfile.emptyCount, equals(6));
      expect(emptyProfile.emptyPercentage, equals(100.0));
    });

    test('profileRange profiles multiple columns simultaneously', () {
      final range = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(7, 1),
      );
      final profiles = DataProfiler.profileRange(sheet, range, hasHeader: true);

      expect(profiles.length, equals(2));
      expect(profiles[0].columnName, equals('Score'));
      expect(profiles[0].inferredType, equals(ColumnDataType.numeric));
      expect(profiles[1].columnName, equals('Department'));
      expect(profiles[1].inferredType, equals(ColumnDataType.text));
    });
  });
}
