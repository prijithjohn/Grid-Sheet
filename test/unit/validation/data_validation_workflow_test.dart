import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/core/commands/validation_commands.dart';
import 'package:grid_sheet/data/serialization/workbook_serializer.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('Feature 8 — Data Validation Unit & Workflow Tests', () {
    late WorkbookState state;

    setUp(() {
      state = WorkbookState();
    });

    test('List validation allows allowed options and rejects disallowed in strict mode', () {
      final range = CellRange(
        const CellCoordinate(1, 1),
        const CellCoordinate(5, 1),
      );
      final rule = DataValidationRule(
        range: range,
        type: DataValidationType.list,
        value1: 'Apple, Banana, Orange',
        errorStyle: DataValidationErrorStyle.stop,
      );
      state.setValidationRule(rule);

      final coord = const CellCoordinate(1, 1);

      // Valid option
      final ok = state.editCellAt(coord, 'Banana');
      expect(ok, isTrue);
      expect(state.activeWorksheet.getCell(coord)?.rawInput, 'Banana');
      expect(state.lastValidationError, isNull);

      // Invalid option
      final bad = state.editCellAt(coord, 'Pineapple');
      expect(bad, isFalse);
      expect(
        state.activeWorksheet.getCell(coord)?.rawInput,
        'Banana',
      ); // preserved!
      expect(state.lastValidationError, contains('not in the allowed list'));
    });

    test(
      'Whole number validation evaluates comparison operators correctly',
      () {
        final range = CellRange(
          const CellCoordinate(2, 2),
          const CellCoordinate(2, 2),
        );

        // Rule: whole number between 10 and 50
        final rule = DataValidationRule(
          range: range,
          type: DataValidationType.wholeNumber,
          operator: DataValidationOperator.between,
          value1: '10',
          value2: '50',
        );
        state.setValidationRule(rule);
        final coord = const CellCoordinate(2, 2);

        // Within range
        expect(state.editCellAt(coord, '25'), isTrue);
        expect(state.activeWorksheet.getCell(coord)?.rawInput, '25');

        // Below range
        expect(state.editCellAt(coord, '5'), isFalse);
        expect(state.lastValidationError, contains('between 10 and 50'));

        // Above range
        expect(state.editCellAt(coord, '100'), isFalse);

        // Non-integer
        expect(state.editCellAt(coord, '25.5'), isFalse);
        expect(state.lastValidationError, contains('must be an integer'));
      },
    );

    test('Decimal validation allows decimals and validates operators', () {
      final range = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(0, 0),
      );
      final rule = DataValidationRule(
        range: range,
        type: DataValidationType.decimal,
        operator: DataValidationOperator.greaterThan,
        value1: '3.14',
      );
      state.setValidationRule(rule);
      final coord = const CellCoordinate(0, 0);

      expect(state.editCellAt(coord, '4.5'), isTrue);
      expect(state.editCellAt(coord, '2.0'), isFalse);
      expect(state.lastValidationError, contains('greater than 3.14'));
    });

    test('Text length validation enforces string length limits', () {
      final range = CellRange(
        const CellCoordinate(3, 3),
        const CellCoordinate(3, 3),
      );
      final rule = DataValidationRule(
        range: range,
        type: DataValidationType.textLength,
        operator: DataValidationOperator.lessOrEqual,
        value1: '5',
      );
      state.setValidationRule(rule);
      final coord = const CellCoordinate(3, 3);

      expect(state.editCellAt(coord, 'Hello'), isTrue); // length 5
      expect(state.editCellAt(coord, 'Too long string'), isFalse); // length 15
    });

    test('Date validation verifies valid dates and date comparisons', () {
      final range = CellRange(
        const CellCoordinate(4, 4),
        const CellCoordinate(4, 4),
      );
      final rule = DataValidationRule(
        range: range,
        type: DataValidationType.date,
        operator: DataValidationOperator.greaterOrEqual,
        value1: '2025-01-01',
      );
      state.setValidationRule(rule);
      final coord = const CellCoordinate(4, 4);

      // Valid date after threshold
      expect(state.editCellAt(coord, '2025-06-15'), isTrue);

      // Valid date before threshold
      expect(state.editCellAt(coord, '2024-12-31'), isFalse);

      // Malformed date
      expect(state.editCellAt(coord, 'not-a-date'), isFalse);
      expect(state.lastValidationError, contains('valid date format'));
    });

    test('Warning style allows invalid entry while alerting', () {
      final range = CellRange(
        const CellCoordinate(1, 1),
        const CellCoordinate(1, 1),
      );
      final rule = DataValidationRule(
        range: range,
        type: DataValidationType.wholeNumber,
        operator: DataValidationOperator.greaterThan,
        value1: '100',
        errorStyle: DataValidationErrorStyle.warning,
      );
      state.setValidationRule(rule);
      final coord = const CellCoordinate(1, 1);

      // Value <= 100 with warning style should commit with warning message
      final ok = state.editCellAt(coord, '50');
      expect(ok, isTrue);
      expect(state.activeWorksheet.getCell(coord)?.rawInput, '50');
      expect(state.lastValidationError, isNotNull);
    });

    test('Undo and redo for Data Validation rules', () {
      final range = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(1, 1),
      );
      final rule1 = DataValidationRule(
        range: range,
        type: DataValidationType.list,
        value1: 'Yes, No',
      );

      // 1. Add rule
      state.executeCommand(
        SetDataValidationCommand(
          worksheet: state.activeWorksheet,
          newRule: rule1,
        ),
      );
      expect(
        state.getValidationRuleForCell(const CellCoordinate(0, 0)),
        isNotNull,
      );

      // 2. Undo -> rule should be gone
      state.undo();
      expect(
        state.getValidationRuleForCell(const CellCoordinate(0, 0)),
        isNull,
      );

      // 3. Redo -> rule restored
      state.redo();
      expect(
        state.getValidationRuleForCell(const CellCoordinate(0, 0)),
        isNotNull,
      );
      expect(
        state.getValidationRuleForCell(const CellCoordinate(0, 0))?.listItems,
        ['Yes', 'No'],
      );
    });

    test('Serialization and backward compatibility in .gsheet format', () {
      final range = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(2, 2),
      );
      final rule = DataValidationRule(
        range: range,
        type: DataValidationType.wholeNumber,
        operator: DataValidationOperator.between,
        value1: '1',
        value2: '100',
        errorMessage: 'Custom error message',
      );
      state.setValidationRule(rule);

      const serializer = WorkbookSerializer();
      final jsonStr = serializer.encode(state.workbook);
      expect(jsonStr.contains('validationRules'), isTrue);
      expect(jsonStr.contains('Custom error message'), isTrue);

      // Deserialization restores rule
      final restored = serializer.decode(jsonStr);
      final restoredSheet = restored.sheets.first;
      expect(restoredSheet.validationRules.length, 1);
      final restoredRule = restoredSheet.getValidationRuleForCell(
        const CellCoordinate(1, 1),
      );
      expect(restoredRule, isNotNull);
      expect(restoredRule!.type, DataValidationType.wholeNumber);
      expect(restoredRule.value1, '1');
      expect(restoredRule.value2, '100');

      // Backward compatibility: file without validationRules loads cleanly
      final map = jsonDecode(jsonStr) as Map<String, dynamic>;
      final wb = map['workbook'] as Map<String, dynamic>;
      final sheets = (wb['sheets'] as List).map((s) {
        final sm = Map<String, dynamic>.from(s as Map);
        sm.remove('validationRules');
        return sm;
      }).toList();
      wb['sheets'] = sheets;

      final backwardRestored = serializer.decode(jsonEncode(map));
      expect(backwardRestored.sheets.first.validationRules, isEmpty);
    });
  });
}
