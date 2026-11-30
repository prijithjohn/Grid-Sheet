import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('Feature 07: Flash Fill / Pattern Recognition Tests', () {
    const engine = FlashFillEngine();
    late Workbook workbook;
    late Worksheet sheet;

    setUp(() {
      workbook = Workbook(id: 'wb1', title: 'Flash Fill Test');
      sheet = workbook.sheets[0];
    });

    test('Splits first name from full name by space delimiter', () {
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'John Smith'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'Jane Doe'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(2, 0), 'Bob Johnson'));

      // User provides example in target column 1 (B1)
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'John'));

      final result = engine.fill(worksheet: sheet, targetCol: 1);

      expect(result.success, isTrue);
      expect(result.generatedValues[const CellCoordinate(1, 1)], 'Jane');
      expect(result.generatedValues[const CellCoordinate(2, 1)], 'Bob');
    });

    test('Splits last name from full name (last token)', () {
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'John Smith'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'Jane Doe'));
      sheet.setCell(
        Cell.fromInput(const CellCoordinate(2, 0), 'Bob Vance Johnson'),
      );

      // User provides example in target column 1
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'Smith'));

      final result = engine.fill(worksheet: sheet, targetCol: 1);

      expect(result.success, isTrue);
      expect(result.generatedValues[const CellCoordinate(1, 1)], 'Doe');
      expect(result.generatedValues[const CellCoordinate(2, 1)], 'Johnson');
    });

    test('Extracts username before @ from email addresses', () {
      sheet.setCell(
        Cell.fromInput(const CellCoordinate(0, 0), 'john.doe@company.org'),
      );
      sheet.setCell(
        Cell.fromInput(const CellCoordinate(1, 0), 'alice.w@global.com'),
      );
      sheet.setCell(
        Cell.fromInput(const CellCoordinate(2, 0), 'mark_99@apex.net'),
      );

      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'john.doe'));

      final result = engine.fill(worksheet: sheet, targetCol: 1);

      expect(result.success, isTrue);
      expect(result.generatedValues[const CellCoordinate(1, 1)], 'alice.w');
      expect(result.generatedValues[const CellCoordinate(2, 1)], 'mark_99');
    });

    test('Extracts domain from email addresses', () {
      sheet.setCell(
        Cell.fromInput(const CellCoordinate(0, 0), 'john.doe@company.org'),
      );
      sheet.setCell(
        Cell.fromInput(const CellCoordinate(1, 0), 'alice.w@global.com'),
      );

      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'company.org'));

      final result = engine.fill(worksheet: sheet, targetCol: 1);

      expect(result.success, isTrue);
      expect(result.generatedValues[const CellCoordinate(1, 1)], 'global.com');
    });

    test('Combines multiple columns using template "{1}, {0}"', () {
      // Col 0: First Name, Col 1: Last Name, Col 2: Target
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'John'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'Smith'));

      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'Jane'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 1), 'Doe'));

      // User example in Col 2
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 2), 'Smith, John'));

      final result = engine.fill(worksheet: sheet, targetCol: 2);

      expect(result.success, isTrue);
      expect(result.generatedValues[const CellCoordinate(1, 2)], 'Doe, Jane');
    });

    test(
      'Formats 10-digit numbers into standard phone mask "(###) ###-####"',
      () {
        sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), '1234567890'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), '9876543210'));

        sheet.setCell(
          Cell.fromInput(const CellCoordinate(0, 1), '(123) 456-7890'),
        );

        final result = engine.fill(worksheet: sheet, targetCol: 1);

        expect(result.success, isTrue);
        expect(
          result.generatedValues[const CellCoordinate(1, 1)],
          '(987) 654-3210',
        );
      },
    );

    test('Transforms casing to uppercase', () {
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'apple'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'banana'));

      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'APPLE'));

      final result = engine.fill(worksheet: sheet, targetCol: 1);

      expect(result.success, isTrue);
      expect(result.generatedValues[const CellCoordinate(1, 1)], 'BANANA');
    });

    test('WorkbookState.flashFill applies command and allows undo', () {
      final state = WorkbookState(initialWorkbook: workbook);
      final s = state.activeWorksheet;

      s.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'First Last'));
      s.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'David Miller'));
      s.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'First'));

      // Select target column 1
      state.selectCell(const CellCoordinate(1, 1));

      final success = state.flashFill();
      expect(success, isTrue);
      expect(s.getCell(const CellCoordinate(1, 1))?.rawInput, 'David');

      // Undo reverts flash fill
      state.undo();
      expect(s.getCell(const CellCoordinate(1, 1))?.rawInput, isNull);
    });
  });
}
