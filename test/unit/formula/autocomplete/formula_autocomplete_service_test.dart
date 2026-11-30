import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/features/formula/autocomplete/formula_autocomplete_service.dart';

void main() {
  late FormulaAutocompleteService service;

  setUp(() {
    service = FormulaAutocompleteService();
  });

  group('FormulaAutocompleteService - getActivePrefix', () {
    test('returns empty when formula is empty or does not start with =', () {
      expect(service.getActivePrefix('', 0), '');
      expect(service.getActivePrefix('SUM', 3), '');
      expect(service.getActivePrefix('123', 3), '');
    });

    test('extracts single prefix after =', () {
      expect(service.getActivePrefix('=S', 2), 'S');
      expect(service.getActivePrefix('=su', 3), 'su');
      expect(service.getActivePrefix('=SUM', 4), 'SUM');
    });

    test('extracts prefix after operator or paren', () {
      expect(service.getActivePrefix('=1+SU', 5), 'SU');
      expect(service.getActivePrefix('=IF(A1>0, SU', 12), 'SU');
      expect(service.getActivePrefix('=(SU', 4), 'SU');
    });

    test('returns empty when cursor is inside quotes', () {
      expect(service.getActivePrefix('="SUM', 5), '');
      expect(service.getActivePrefix('="Hello" + SU', 13), 'SU');
      expect(service.getActivePrefix('="Hello" + "SU', 14), '');
    });

    test('returns empty when cursor position is at a non-alpha character', () {
      expect(service.getActivePrefix('=', 1), '');
      expect(service.getActivePrefix('=SUM(', 5), '');
      expect(service.getActivePrefix('=SUM(1, ', 8), '');
    });
  });

  group('FormulaAutocompleteService - getSuggestions', () {
    test('returns suggestions matching prefix case-insensitively', () {
      final results = service.getSuggestions('=su', 3);
      expect(results, isNotEmpty);
      expect(results.any((m) => m.name == 'SUM'), isTrue);
      for (final m in results) {
        expect(m.name.toLowerCase().startsWith('su'), isTrue);
      }
    });

    test('sorts exact-match first ignoring case', () {
      final results = service.getSuggestions('=sum', 4);
      expect(results, isNotEmpty);
      expect(results.first.name, 'SUM');
    });

    test('returns at most 10 results', () {
      final results = service.getSuggestions('=a', 2);
      expect(results.length, lessThanOrEqualTo(10));
    });

    test('returns empty list when not a formula or cursor in quotes', () {
      expect(service.getSuggestions('sum', 3), isEmpty);
      expect(service.getSuggestions('="su', 4), isEmpty);
    });

    test('returns empty list when no registered function matches', () {
      expect(service.getSuggestions('=xyz999', 7), isEmpty);
    });

    test('supports single character prefix and handles case-insensitivity', () {
      final sUpper = service.getSuggestions('=S', 2);
      final sLower = service.getSuggestions('=s', 2);
      expect(sUpper.isNotEmpty, isTrue);
      expect(sUpper.map((e) => e.name), equals(sLower.map((e) => e.name)));
    });

    test('suggests functions from all supported categories', () {
      // Math & Trig
      final mathResults = service.getSuggestions('=ro', 3);
      expect(mathResults.any((m) => m.name == 'ROUND'), isTrue);

      // Logical
      final logicalResults = service.getSuggestions('=if', 3);
      expect(logicalResults.any((m) => m.name == 'IF'), isTrue);

      // Text
      final textResults = service.getSuggestions('=co', 3);
      expect(
        textResults.any((m) => m.name == 'CONCAT' || m.name == 'CONCATENATE'),
        isTrue,
      );

      // Statistical
      final statResults = service.getSuggestions('=av', 3);
      expect(statResults.any((m) => m.name == 'AVERAGE'), isTrue);
    });
  });

  group('FormulaAutocompleteService - buildInsertionText', () {
    test(
      'replaces prefix with functionName() and positions cursor inside parens',
      () {
        final result = service.buildInsertionText('=SU', 3, 'SUM');
        expect(result.newText, '=SUM()');
        expect(result.newCursorOffset, 5);
      },
    );

    test(
      'replaces prefix in complex formula and preserves text after cursor',
      () {
        final result = service.buildInsertionText('=1+SU+2', 5, 'SUM');
        expect(result.newText, '=1+SUM()+2');
        expect(result.newCursorOffset, 7);
      },
    );

    test('handles insertion with arguments already typed', () {
      final result = service.buildInsertionText(
        '=IF(A1>0, AV, 0)',
        12,
        'AVERAGE',
      );
      expect(result.newText, '=IF(A1>0, AVERAGE(), 0)');
      expect(result.newCursorOffset, 18);
    });

    test('does not duplicate parens if text after cursor begins with (', () {
      final result = service.buildInsertionText('=SU(1, 2)', 3, 'SUM');
      expect(result.newText, '=SUM(1, 2)');
      expect(result.newCursorOffset, 5);
    });
  });

  group('FormulaAutocompleteService - getArgumentContext', () {
    test('returns context for =SUM( at cursor 5', () {
      final context = service.getArgumentContext('=SUM(', 5);
      expect(context, isNotNull);
      expect(context!.functionName, 'SUM');
      expect(context.activeArgumentIndex, 0);
      expect(context.metadata.arguments.first.name, 'number1');
    });

    test('returns context for second argument after comma', () {
      final context = service.getArgumentContext('=SUM(A1, ', 9);
      expect(context, isNotNull);
      expect(context!.functionName, 'SUM');
      expect(context.activeArgumentIndex, 1);
    });

    test('returns context for IF arguments', () {
      final ctx1 = service.getArgumentContext('=IF(', 4);
      expect(ctx1, isNotNull);
      expect(ctx1!.functionName, 'IF');
      expect(ctx1.activeArgumentIndex, 0);
      expect(ctx1.metadata.arguments[0].name, 'logical_test');

      final ctx2 = service.getArgumentContext('=IF(A1>10, ', 11);
      expect(ctx2, isNotNull);
      expect(ctx2!.activeArgumentIndex, 1);
      expect(ctx2.metadata.arguments[1].name, 'value_if_true');

      final ctx3 = service.getArgumentContext('=IF(A1>10, 1, ', 14);
      expect(ctx3, isNotNull);
      expect(ctx3!.activeArgumentIndex, 2);
      expect(ctx3.metadata.arguments[2].name, 'value_if_false');
    });

    test('handles nested functions correctly', () {
      final nested = service.getArgumentContext('=IF(A1>10, SUM(', 15);
      expect(nested, isNotNull);
      expect(nested!.functionName, 'SUM');
      expect(nested.activeArgumentIndex, 0);

      final afterNested = service.getArgumentContext(
        '=IF(A1>10, SUM(1, 2), ',
        22,
      );
      expect(afterNested, isNotNull);
      expect(afterNested!.functionName, 'IF');
      expect(afterNested.activeArgumentIndex, 2);
    });

    test('returns null when cursor inside quotes or outside formula', () {
      expect(service.getArgumentContext('="SUM("', 5), isNull);
      expect(service.getArgumentContext('SUM(', 4), isNull);
      expect(service.getArgumentContext('=', 1), isNull);
    });

    test('SUM argument highlighting: number1 and number2 variadic', () {
      final ctx1 = service.getArgumentContext('=SUM(', 5);
      expect(ctx1, isNotNull);
      expect(ctx1!.functionName, 'SUM');
      expect(ctx1.activeArgumentIndex, 0);
      expect(ctx1.metadata.arguments[0].name, 'number1');

      final ctx2 = service.getArgumentContext('=SUM(D2:D9,', 11);
      expect(ctx2, isNotNull);
      expect(ctx2!.functionName, 'SUM');
      expect(ctx2.activeArgumentIndex, 1);
      expect(ctx2.metadata.arguments[1].name, 'number2');

      final formula3 = '=SUM(D2:D9, 10,';
      final ctx3 = service.getArgumentContext(formula3, formula3.length);
      expect(ctx3, isNotNull);
      expect(ctx3!.functionName, 'SUM');
      expect(ctx3.activeArgumentIndex, 2);
    });

    test(
      'IF argument highlighting: logical_test, value_if_true, value_if_false',
      () {
        final ctx1 = service.getArgumentContext('=IF(', 4);
        expect(ctx1, isNotNull);
        expect(ctx1!.functionName, 'IF');
        expect(ctx1.activeArgumentIndex, 0);
        expect(ctx1.metadata.arguments[0].name, 'logical_test');

        final ctx2 = service.getArgumentContext('=IF(A1>10,', 10);
        expect(ctx2, isNotNull);
        expect(ctx2!.activeArgumentIndex, 1);
        expect(ctx2.metadata.arguments[1].name, 'value_if_true');

        final ctx3 = service.getArgumentContext('=IF(A1>10,"Pass",', 17);
        expect(ctx3, isNotNull);
        expect(ctx3!.activeArgumentIndex, 2);
        expect(ctx3.metadata.arguments[2].name, 'value_if_false');
      },
    );

    test('IFERROR argument highlighting: value, value_if_error', () {
      final ctx1 = service.getArgumentContext('=IFERROR(', 9);
      expect(ctx1, isNotNull);
      expect(ctx1!.functionName, 'IFERROR');
      expect(ctx1.activeArgumentIndex, 0);
      expect(ctx1.metadata.arguments[0].name, 'value');

      final ctx2 = service.getArgumentContext('=IFERROR(A1,', 12);
      expect(ctx2, isNotNull);
      expect(ctx2!.activeArgumentIndex, 1);
      expect(ctx2.metadata.arguments[1].name, 'value_if_error');
    });

    test('ROUND argument highlighting: number, num_digits', () {
      final ctx1 = service.getArgumentContext('=ROUND(', 7);
      expect(ctx1, isNotNull);
      expect(ctx1!.functionName, 'ROUND');
      expect(ctx1.activeArgumentIndex, 0);
      expect(ctx1.metadata.arguments[0].name, 'number');

      final ctx2 = service.getArgumentContext('=ROUND(A1,', 10);
      expect(ctx2, isNotNull);
      expect(ctx2!.activeArgumentIndex, 1);
      expect(ctx2.metadata.arguments[1].name, 'num_digits');
    });

    test('VLOOKUP argument highlighting: lookup_value, table_array, col_index_num, range_lookup', () {
      final ctx1 = service.getArgumentContext('=VLOOKUP(', 9);
      expect(ctx1, isNotNull);
      expect(ctx1!.functionName, 'VLOOKUP');
      expect(ctx1.activeArgumentIndex, 0);
      expect(ctx1.metadata.arguments[0].name, 'lookup_value');

      final ctx2 = service.getArgumentContext('=VLOOKUP(A1,', 12);
      expect(ctx2, isNotNull);
      expect(ctx2!.activeArgumentIndex, 1);
      expect(ctx2.metadata.arguments[1].name, 'table_array');

      final ctx3 = service.getArgumentContext('=VLOOKUP(A1, B1:C10,', 20);
      expect(ctx3, isNotNull);
      expect(ctx3!.activeArgumentIndex, 2);
      expect(ctx3.metadata.arguments[2].name, 'col_index_num');

      final ctx4 = service.getArgumentContext('=VLOOKUP(A1, B1:C10, 2,', 23);
      expect(ctx4, isNotNull);
      expect(ctx4!.activeArgumentIndex, 3);
      expect(ctx4.metadata.arguments[3].name, 'range_lookup');
    });

    test('SUMIF argument highlighting: range, criteria, sum_range', () {
      final ctx1 = service.getArgumentContext('=SUMIF(', 7);
      expect(ctx1, isNotNull);
      expect(ctx1!.functionName, 'SUMIF');
      expect(ctx1.activeArgumentIndex, 0);
      expect(ctx1.metadata.arguments[0].name, 'range');

      final ctx2 = service.getArgumentContext('=SUMIF(A1:A10,', 14);
      expect(ctx2, isNotNull);
      expect(ctx2!.activeArgumentIndex, 1);
      expect(ctx2.metadata.arguments[1].name, 'criteria');

      final ctx3 = service.getArgumentContext('=SUMIF(A1:A10, ">0",', 20);
      expect(ctx3, isNotNull);
      expect(ctx3!.activeArgumentIndex, 2);
      expect(ctx3.metadata.arguments[2].name, 'sum_range');
    });

    test('SUMIFS argument highlighting: sum_range, criteria_range1, criteria1, optional pairs', () {
      final ctx1 = service.getArgumentContext('=SUMIFS(', 8);
      expect(ctx1, isNotNull);
      expect(ctx1!.functionName, 'SUMIFS');
      expect(ctx1.activeArgumentIndex, 0);
      expect(ctx1.metadata.arguments[0].name, 'sum_range');

      final ctx2 = service.getArgumentContext('=SUMIFS(D2:D9,', 14);
      expect(ctx2, isNotNull);
      expect(ctx2!.activeArgumentIndex, 1);
      expect(ctx2.metadata.arguments[1].name, 'criteria_range1');

      final ctx3 = service.getArgumentContext('=SUMIFS(D2:D9, A2:A9,', 21);
      expect(ctx3, isNotNull);
      expect(ctx3!.activeArgumentIndex, 2);
      expect(ctx3.metadata.arguments[2].name, 'criteria1');
    });

    test('grouping parentheses in arithmetic expressions do not confuse argument position', () {
      final formula = '=IF((A1+B1)>10, "Yes", "No")';
      // Cursor inside grouping paren (A1+B1)
      final ctxInsideGroup = service.getArgumentContext(formula, 7);
      expect(ctxInsideGroup, isNotNull);
      expect(ctxInsideGroup!.functionName, 'IF');
      expect(ctxInsideGroup.activeArgumentIndex, 0);

      // Cursor inside "Yes"
      final ctxSecondArg = service.getArgumentContext(formula, 18);
      expect(ctxSecondArg, isNotNull);
      expect(ctxSecondArg!.functionName, 'IF');
      expect(ctxSecondArg.activeArgumentIndex, 1);

      // Grouping without function call returns null
      expect(service.getArgumentContext('=(A1+B1)*2', 5), isNull);
    });

    test('cursor movement in the middle of formulas highlights appropriate argument', () {
      final formula = '=IF(A1>10, "Pass", "Fail")';
      // Cursor in A1
      final ctx1 = service.getArgumentContext(formula, 5);
      expect(ctx1!.activeArgumentIndex, 0);

      // Cursor in "Pass"
      final ctx2 = service.getArgumentContext(formula, 14);
      expect(ctx2!.activeArgumentIndex, 1);

      // Cursor in "Fail"
      final ctx3 = service.getArgumentContext(formula, 22);
      expect(ctx3!.activeArgumentIndex, 2);

      // Cursor after closing paren
      expect(service.getArgumentContext(formula, 27), isNull);
    });

    test('empty arguments update index correctly', () {
      final formula = '=IF(A1>10,,)';
      // Between first and second comma
      final ctx1 = service.getArgumentContext(formula, 10);
      expect(ctx1!.activeArgumentIndex, 1);

      // After second comma
      final ctx2 = service.getArgumentContext(formula, 11);
      expect(ctx2!.activeArgumentIndex, 2);
    });

    test('deeply nested formulas highlight innermost active function', () {
      final formula = '=IF(A1>10, ROUND(SUM(D2:D9), 2), "Fail")';
      // Inside SUM
      final ctxSum = service.getArgumentContext(formula, 23);
      expect(ctxSum!.functionName, 'SUM');
      expect(ctxSum.activeArgumentIndex, 0);

      // Inside ROUND, after SUM()
      final ctxRound = service.getArgumentContext(formula, 30);
      expect(ctxRound!.functionName, 'ROUND');
      expect(ctxRound.activeArgumentIndex, 1);

      // Inside IF, after ROUND(...)
      final ctxIf = service.getArgumentContext(formula, 36);
      expect(ctxIf!.functionName, 'IF');
      expect(ctxIf.activeArgumentIndex, 2);
    });
  });
}
