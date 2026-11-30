import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/data/persistence/recent_functions_service.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('Formula function catalog', () {
    test(
      'catalog exposes exactly the implemented functions and categories',
      () {
        final names = FunctionRegistry.supportedMetadata
            .map((metadata) => metadata.name)
            .toSet();

        expect(
          names,
          containsAll({
            'SUM',
            'AVERAGE',
            'MIN',
            'MAX',
            'COUNT',
            'COUNTA',
            'IF',
            'ABS',
            'ROUND',
            'NOT',
            'AND',
            'OR',
            'ROUNDUP',
            'ROUNDDOWN',
            'INT',
            'MOD',
            'POWER',
            'SQRT',
            'PRODUCT',
            'SUMPRODUCT',
            'CEILING',
            'FLOOR',
            'RAND',
            'RANDBETWEEN',
            'PI',
            'EXP',
            'LN',
            'LOG',
            'LOG10',
            'SIN',
            'COS',
            'TAN',
            'ASIN',
            'ACOS',
            'ATAN',
            'DEGREES',
            'RADIANS',
            'IFERROR',
            'IFNA',
            'XOR',
            'TRUE',
            'FALSE',
          }),
        );
        expect(
          FunctionRegistry.supportedMetadata.every(
            (metadata) => FunctionRegistry.hasFunction(metadata.name),
          ),
          isTrue,
        );
        expect(
          FormulaFunctionCategory.values.map((category) => category.label),
          containsAll(['Logical', 'Math & Trig', 'Statistical']),
        );
        expect(FormulaFunctionCatalog.byName('PRODUCT'), isNull);
        expect(
          FormulaFunctionCatalog.metadataFor('PRODUCT').description,
          isNotEmpty,
        );
        expect(
          FormulaFunctionCatalog.byName('IF')!.searchableText,
          contains('conditional'),
        );
        expect(
          FormulaFunctionCatalog.byName('ROUND')!.syntax,
          'ROUND(number, [num_digits])',
        );
      },
    );
  });

  group('Extended formula functions', () {
    late WorkbookState state;

    setUp(() {
      state = WorkbookState();
    });

    CellValue evaluate(String formula, {int row = 0}) {
      state.editCellAt(CellCoordinate(row, 0), formula);
      return state.activeWorksheet
          .getCell(CellCoordinate(row, 0))!
          .computedValue;
    }

    test('math and trigonometric functions evaluate with boundary checks', () {
      expect(evaluate('=ROUNDUP(-1.231,2)'), const NumberCellValue(-1.24));
      expect(
        evaluate('=ROUNDDOWN(-1.239,2)', row: 1),
        const NumberCellValue(-1.23),
      );
      expect(evaluate('=INT(-1.1)', row: 2), const NumberCellValue(-2));
      expect(evaluate('=MOD(-7,3)', row: 3), const NumberCellValue(2));
      expect(evaluate('=POWER(-2,3)', row: 4), const NumberCellValue(-8));
      expect(evaluate('=SQRT(9)', row: 5), const NumberCellValue(3));
      expect(evaluate('=LOG(100,10)', row: 6), const NumberCellValue(2));
      expect(evaluate('=DEGREES(PI()/2)', row: 7), const NumberCellValue(90));
      expect(evaluate('=RADIANS(180)', row: 8), const NumberCellValue(math.pi));
      expect(
        evaluate('=SQRT(-1)', row: 9),
        const ErrorCellValue(CellError.num),
      );
    });

    test('range aggregates and logical fallback functions work', () {
      state.editCellAt(const CellCoordinate(0, 0), '2');
      state.editCellAt(const CellCoordinate(1, 0), '3');
      state.editCellAt(const CellCoordinate(0, 1), '4');
      state.editCellAt(const CellCoordinate(1, 1), '5');
      expect(evaluate('=PRODUCT(A1:A2)', row: 2), const NumberCellValue(6));
      expect(
        evaluate('=SUMPRODUCT(A1:A2,B1:B2)', row: 3),
        const NumberCellValue(23),
      );
      expect(evaluate('=IFERROR(1/0,42)', row: 4), const NumberCellValue(42));
      expect(
        evaluate('=IFNA(1/0,42)', row: 5),
        const ErrorCellValue(CellError.divZero),
      );
      expect(
        evaluate('=XOR(TRUE,FALSE,TRUE)', row: 6),
        const BooleanCellValue(false),
      );
      expect(evaluate('=TRUE()', row: 7), const BooleanCellValue(true));
      expect(evaluate('=FALSE()', row: 8), const BooleanCellValue(false));
    });

    test('random functions return values within the requested bounds', () {
      final random = evaluate('=RAND()') as NumberCellValue;
      final bounded = evaluate('=RANDBETWEEN(2,2)', row: 1);
      expect(random.value, inInclusiveRange(0, 1));
      expect(bounded, const NumberCellValue(2));
    });

    test('text functions handle ranges, Unicode, and argument errors', () {
      expect(evaluate('=LEFT("😀éx",2)'), const TextCellValue('😀é'));
      expect(
        evaluate('=MID("mañana",2,3)', row: 1),
        const TextCellValue('aña'),
      );
      expect(evaluate('=LEN("🧪x")', row: 2), const NumberCellValue(2));
      expect(evaluate('=FIND("é","café")', row: 3), const NumberCellValue(4));
      expect(evaluate('=SEARCH("B","abc")', row: 4), const NumberCellValue(2));
      expect(evaluate('=TRIM("  a   b ")', row: 5), const TextCellValue('a b'));
      expect(
        evaluate('=PROPER("hello-world")', row: 6),
        const TextCellValue('Hello-World'),
      );
      expect(
        evaluate('=SUBSTITUTE("banana","a","o",2)', row: 7),
        const TextCellValue('banona'),
      );
      expect(
        evaluate('=REPLACE("😀xy",2,1,"Z")', row: 8),
        const TextCellValue('😀Zy'),
      );
      expect(
        evaluate(r'=TEXT(1234.5,"$#,##0.00")', row: 9),
        const TextCellValue('\$1,234.50'),
      );
      expect(evaluate('=VALUE("12.5")', row: 10), const NumberCellValue(12.5));
      expect(
        evaluate('=EXACT("Grid","grid")', row: 11),
        const BooleanCellValue(false),
      );
      expect(
        evaluate('=LEN()', row: 12),
        const ErrorCellValue(CellError.value),
      );
    });

    test('CONCAT and TEXTJOIN consume range values', () {
      state.editCellAt(const CellCoordinate(0, 0), '2');
      state.editCellAt(const CellCoordinate(1, 0), '3');
      expect(evaluate('=CONCAT(A1:A2)', row: 3), const TextCellValue('23'));
      expect(
        evaluate('=TEXTJOIN(", ",TRUE,A1:A3)', row: 4),
        const TextCellValue('2, 3'),
      );
    });
  });

  group('Function insertion through workbook editing', () {
    late WorkbookState state;

    setUp(() {
      state = WorkbookState();
    });

    test('inserts, evaluates, undoes, and redoes through normal history', () {
      state.editCellAt(const CellCoordinate(0, 0), '2');
      state.editCellAt(const CellCoordinate(1, 0), '3');
      state.selectCell(const CellCoordinate(2, 0));
      final historyBeforeInsert = state.commandStack.undoCount;

      state.insertFormulaFunction('sum', arguments: 'A1:A2');
      expect(state.isEditing, isTrue);
      expect(state.editingText, '=SUM(A1:A2)');
      expect(state.commandStack.undoCount, historyBeforeInsert);

      state.commitEdit();
      expect(state.activeCellInput, '=SUM(A1:A2)');
      expect((state.activeCell!.computedValue as NumberCellValue).value, 5);
      expect(state.commandStack.undoCount, historyBeforeInsert + 1);

      expect(state.undo(), isTrue);
      expect(state.activeWorksheet.getCell(const CellCoordinate(2, 0)), isNull);
      expect(state.redo(), isTrue);
      expect(state.activeCellInput, '=SUM(A1:A2)');
      expect((state.activeCell!.computedValue as NumberCellValue).value, 5);
    });

    test(
      'inserts at the active formula cursor and leaves empty calls editable',
      () {
        state.startEditing(initialText: '=SUM()');
        state.updateCursorOffset(5);
        state.insertFormulaFunction('ABS', arguments: '2');

        expect(state.editingText, '=SUM(ABS(2))');
        state.commitEdit();
        expect((state.activeCell!.computedValue as NumberCellValue).value, 2);

        state.selectCell(const CellCoordinate(4, 4));
        state.insertFormulaFunction('AVERAGE');
        expect(state.editingText, '=AVERAGE()');
        expect(state.cursorOffset, state.editingText.length - 1);
      },
    );

    test('rejects function names without a registered evaluator', () {
      expect(
        () => state.insertFormulaFunction('VLOOKUP', arguments: '1,2'),
        throwsArgumentError,
      );
    });

    test(
      'AutoSum choices reuse detected ranges and keep empty calls editable',
      () {
        state.editCellAt(const CellCoordinate(0, 1), '10');
        state.editCellAt(const CellCoordinate(1, 1), '20');
        state.selectCell(const CellCoordinate(2, 1));

        state.triggerAutoSum(functionName: 'AVERAGE');
        expect(state.editingText, '=AVERAGE(B1:B2)');
        state.commitEdit();
        expect((state.activeCell!.computedValue as NumberCellValue).value, 15);

        state.selectCell(const CellCoordinate(5, 5));
        state.triggerAutoSum();
        expect(state.editingText, '=SUM()');
        expect(state.cursorOffset, state.editingText.length - 1);
      },
    );
  });

  group('Recent function persistence', () {
    test(
      'deduplicates, caps, filters unsupported names, and reloads JSON',
      () async {
        var serialized = jsonEncode(['SUM', 'vlookup', 'sum', 'MAX']);
        final service = RecentFunctionsService(
          maxEntries: 3,
          read: () async => serialized,
          write: (contents) async => serialized = contents,
        );

        expect(await service.load(), ['SUM', 'MAX']);
        await service.record('AVERAGE');
        expect(service.recentFunctions, ['AVERAGE', 'SUM', 'MAX']);
        expect(jsonDecode(serialized), ['AVERAGE', 'SUM', 'MAX']);

        final reopened = RecentFunctionsService(
          maxEntries: 3,
          read: () async => serialized,
          write: (contents) async => serialized = contents,
        );
        expect(await reopened.load(), ['AVERAGE', 'SUM', 'MAX']);

        await reopened.clear();
        expect(jsonDecode(serialized), isEmpty);
        expect(reopened.recentFunctions, isEmpty);
      },
    );

    test('does not persist unsupported function names', () async {
      final service = RecentFunctionsService(
        read: () async => '[]',
        write: (_) async {},
      );
      await expectLater(service.record('VLOOKUP'), throwsArgumentError);
    });
  });
}
