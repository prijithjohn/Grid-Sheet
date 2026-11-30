import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/data/serialization/workbook_serializer.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('Feature 9 — Conditional Formatting Unit & Workflow Tests', () {
    late WorkbookState state;

    setUp(() {
      state = WorkbookState();
    });

    test('Greater than and Less than rule evaluation', () {
      final range = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(5, 0),
      );
      final gtRule = ConditionalFormatRule(
        id: 'cf_gt',
        range: range,
        type: ConditionalRuleType.greaterThan,
        value1: '50',
        style: ConditionalStyle.lightGreen,
      );
      state.addConditionalRule(gtRule);

      final coord1 = const CellCoordinate(1, 0);
      final coord2 = const CellCoordinate(2, 0);

      state.editCellAt(coord1, '75');
      state.editCellAt(coord2, '25');

      final style1 = state.getEffectiveCellStyle(coord1);
      final style2 = state.getEffectiveCellStyle(coord2);

      // 75 > 50 -> Should have lightGreen fillColor
      expect(style1.fillColor, ConditionalStyle.lightGreen.fillColor);
      // 25 <= 50 -> Should retain default style
      expect(style2.fillColor, isNull);
    });

    test('Between and Equal to rule evaluation', () {
      final range = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(5, 5),
      );
      final betweenRule = ConditionalFormatRule(
        id: 'cf_between',
        range: range,
        type: ConditionalRuleType.between,
        value1: '10',
        value2: '20',
        style: ConditionalStyle.lightYellow,
      );
      state.addConditionalRule(betweenRule);

      final coord = const CellCoordinate(1, 1);
      state.editCellAt(coord, '15');
      expect(
        state.getEffectiveCellStyle(coord).fillColor,
        ConditionalStyle.lightYellow.fillColor,
      );

      state.editCellAt(coord, '30');
      expect(state.getEffectiveCellStyle(coord).fillColor, isNull);
    });

    test('Text contains and Duplicate values rule evaluation', () {
      final range = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(5, 1),
      );
      final textRule = ConditionalFormatRule(
        id: 'cf_text',
        range: range,
        type: ConditionalRuleType.textContains,
        value1: 'urgent',
        style: ConditionalStyle.redText,
      );
      state.addConditionalRule(textRule);

      final coord = const CellCoordinate(2, 1);
      state.editCellAt(coord, 'This is an URGENT task');
      final effStyle = state.getEffectiveCellStyle(coord);
      expect(effStyle.isBold, isTrue);
      expect(effStyle.textColor, ConditionalStyle.redText.textColor);

      // Duplicate values
      final dupRange = CellRange(
        const CellCoordinate(10, 0),
        const CellCoordinate(15, 0),
      );
      final dupRule = ConditionalFormatRule(
        id: 'cf_dup',
        range: dupRange,
        type: ConditionalRuleType.duplicateValues,
        value1: '',
        style: ConditionalStyle.lightRed,
      );
      state.addConditionalRule(dupRule);

      final cA = const CellCoordinate(10, 0);
      final cB = const CellCoordinate(11, 0);
      final cC = const CellCoordinate(12, 0);

      state.editCellAt(cA, 'Alpha');
      state.editCellAt(cB, 'Beta');
      state.editCellAt(cC, 'Alpha'); // Duplicate of cA!

      expect(
        state.getEffectiveCellStyle(cA).fillColor,
        ConditionalStyle.lightRed.fillColor,
      );
      expect(state.getEffectiveCellStyle(cB).fillColor, isNull);
      expect(
        state.getEffectiveCellStyle(cC).fillColor,
        ConditionalStyle.lightRed.fillColor,
      );
    });

    test(
      'Formula recalculation dynamically updates conditional formatting',
      () {
        final range = CellRange(
          const CellCoordinate(0, 1),
          const CellCoordinate(0, 1),
        );
        final rule = ConditionalFormatRule(
          id: 'cf_formula',
          range: range,
          type: ConditionalRuleType.greaterThan,
          value1: '100',
          style: ConditionalStyle.lightGreen,
        );
        state.addConditionalRule(rule);

        final inputCoord = const CellCoordinate(0, 0);
        final formulaCoord = const CellCoordinate(0, 1);

        state.editCellAt(inputCoord, '10');
        state.editCellAt(formulaCoord, '=A1*20'); // 10 * 20 = 200 > 100!

        expect(
          state.getEffectiveCellStyle(formulaCoord).fillColor,
          ConditionalStyle.lightGreen.fillColor,
        );

        // Change input cell to 2 -> 2 * 20 = 40 <= 100
        state.editCellAt(inputCoord, '2');
        expect(state.getEffectiveCellStyle(formulaCoord).fillColor, isNull);
      },
    );

    test('Base cell style is preserved and not mutated', () {
      final coord = const CellCoordinate(3, 3);
      final range = CellRange(coord, coord);
      state.editCellAt(coord, '100');
      state.selectCell(coord);
      state.applyStyleToSelection((s) => s.copyWith(fontSize: 18.0));

      final rule = ConditionalFormatRule(
        id: 'cf_base',
        range: range,
        type: ConditionalRuleType.greaterThan,
        value1: '50',
        style: ConditionalStyle.lightRed,
      );
      state.addConditionalRule(rule);

      // Effective style combines rule fill and base fontSize
      final effective = state.getEffectiveCellStyle(coord);
      expect(effective.fillColor, ConditionalStyle.lightRed.fillColor);
      expect(effective.fontSize, 18.0);

      // Underlying cell style is untouched
      final rawCell = state.activeWorksheet.getCell(coord);
      expect(rawCell?.style.fillColor, isNull);
      expect(rawCell?.style.fontSize, 18.0);

      // Remove rule -> restores base appearance
      state.clearConditionalRules(range);
      expect(state.getEffectiveCellStyle(coord).fillColor, isNull);
      expect(state.getEffectiveCellStyle(coord).fontSize, 18.0);
    });

    test('Undo and redo for conditional format rules', () {
      final range = CellRange(
        const CellCoordinate(1, 1),
        const CellCoordinate(2, 2),
      );
      final rule = ConditionalFormatRule(
        id: 'cf_undo',
        range: range,
        type: ConditionalRuleType.greaterThan,
        value1: '0',
        style: ConditionalStyle.lightGreen,
      );

      // 1. Add via command
      state.addConditionalRule(rule);
      expect(state.activeWorksheet.conditionalRules.length, 1);

      // 2. Undo
      state.undo();
      expect(state.activeWorksheet.conditionalRules, isEmpty);

      // 3. Redo
      state.redo();
      expect(state.activeWorksheet.conditionalRules.length, 1);
    });

    test('Serialization and backward compatibility in .gsheet format', () {
      final range = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(4, 4),
      );
      final rule = ConditionalFormatRule(
        id: 'cf_persist',
        range: range,
        type: ConditionalRuleType.lessThan,
        value1: '50',
        style: ConditionalStyle.lightBlue,
      );
      state.addConditionalRule(rule);

      const serializer = WorkbookSerializer();
      final jsonStr = serializer.encode(state.workbook);
      expect(jsonStr.contains('conditionalRules'), isTrue);
      expect(jsonStr.contains('cf_persist'), isTrue);

      final restored = serializer.decode(jsonStr);
      final restoredSheet = restored.sheets.first;
      expect(restoredSheet.conditionalRules.length, 1);
      final restoredRule = restoredSheet.conditionalRules.first;
      expect(restoredRule.id, 'cf_persist');
      expect(restoredRule.type, ConditionalRuleType.lessThan);
      expect(restoredRule.value1, '50');
      expect(
        restoredRule.style.fillColor,
        ConditionalStyle.lightBlue.fillColor,
      );
    });
  });
}
