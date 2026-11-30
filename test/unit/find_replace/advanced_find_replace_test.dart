import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/find_replace/find_replace.dart';

void main() {
  group('Advanced Find and Replace (Regex, Wildcards, Find All)', () {
    const engine = FindReplaceEngine();
    late Workbook workbook;
    late Worksheet sheet;

    setUp(() {
      workbook = Workbook(id: 'wb1', title: 'Advanced Find Test');
      sheet = workbook.sheets[0];

      sheet.setCell(
        Cell.fromInput(const CellCoordinate(0, 0), 'Invoice #1001'),
      );
      sheet.setCell(
        Cell.fromInput(const CellCoordinate(0, 1), 'Invoice #1002'),
      );
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 2), 'Receipt #500'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'John Doe'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 1), 'Jane Doe'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 2), 'Bob Smith'));
      sheet.setCell(
        Cell.fromInput(const CellCoordinate(2, 0), 'contact@acme.org'),
      );
      sheet.setCell(
        Cell.fromInput(const CellCoordinate(2, 1), 'sales@global.com'),
      );
      sheet.setCell(
        Cell.fromInput(const CellCoordinate(2, 2), 'Total: \$150.00'),
      );
    });

    test('Regex search finds matching patterns correctly', () {
      final results = engine.findAll(
        workbook: workbook,
        activeSheetIndex: 0,
        options: const FindReplaceOptions(
          query: r'Invoice #\d{4}',
          useRegex: true,
        ),
      );

      expect(results.length, 2);
      expect(results[0].coordinate, const CellCoordinate(0, 0));
      expect(results[1].coordinate, const CellCoordinate(0, 1));
    });

    test('Regex search handles email domain extraction and replacement', () {
      final results = engine.findAll(
        workbook: workbook,
        activeSheetIndex: 0,
        options: const FindReplaceOptions(
          query: r'[\w\.-]+@[\w\.-]+\.org',
          useRegex: true,
        ),
      );

      expect(results.length, 1);
      expect(results[0].coordinate, const CellCoordinate(2, 0));
      expect(results[0].matchedText, 'contact@acme.org');

      // Test regex replacement
      final replaced = FindReplaceEngine.computeReplacement(
        results[0].matchedText,
        const FindReplaceOptions(
          query: r'\.org$',
          replacement: '.net',
          useRegex: true,
        ),
      );
      expect(replaced, 'contact@acme.net');
    });

    test('Regex search safely catches invalid syntax without throwing', () {
      final results = engine.findAll(
        workbook: workbook,
        activeSheetIndex: 0,
        options: const FindReplaceOptions(
          query: r'[a-z(', // Unclosed bracket & parenthesis
          useRegex: true,
        ),
      );

      expect(results, isEmpty);
    });

    test('Wildcard search matches * (zero or more characters)', () {
      final results = engine.findAll(
        workbook: workbook,
        activeSheetIndex: 0,
        options: const FindReplaceOptions(query: 'J*Doe', useWildcards: true),
      );

      expect(results.length, 2);
      expect(results[0].coordinate, const CellCoordinate(1, 0)); // John Doe
      expect(results[1].coordinate, const CellCoordinate(1, 1)); // Jane Doe
    });

    test('Wildcard search matches ? (single character)', () {
      final results = engine.findAll(
        workbook: workbook,
        activeSheetIndex: 0,
        options: const FindReplaceOptions(
          query: 'B?b Smith',
          useWildcards: true,
        ),
      );

      expect(results.length, 1);
      expect(results[0].coordinate, const CellCoordinate(1, 2)); // Bob Smith
    });

    test('Wildcard search with tilde escapes literal characters', () {
      final results = engine.findAll(
        workbook: workbook,
        activeSheetIndex: 0,
        options: const FindReplaceOptions(
          query: r'Total: ~*150', // Tilde escapes asterisk: looks for literal *
          useWildcards: true,
        ),
      );

      expect(results, isEmpty);
    });

    test('Wildcard replacement replaces pattern matches', () {
      final replaced = FindReplaceEngine.computeReplacement(
        'Invoice #1001',
        const FindReplaceOptions(
          query: 'Invoice #*',
          replacement: 'INV-2026',
          useWildcards: true,
        ),
      );

      expect(replaced, 'INV-2026');
    });
  });
}
