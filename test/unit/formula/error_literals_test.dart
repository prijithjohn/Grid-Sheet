import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/core/commands/range_commands.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('Formula Error Literals & #REF! Integrity', () {
    test('FormulaLexer tokenizes standard spreadsheet error literals', () {
      final lexer = FormulaLexer(
        '=#REF! + #N/A + #DIV/0! + #VALUE! + #NAME? + #NUM! + #NULL! + #CIRCULAR!',
      );
      final tokens = lexer.tokenize();
      final errorTokens = tokens
          .where((t) => t.type == TokenType.errorLiteral)
          .toList();

      expect(errorTokens.length, 8);
      expect(errorTokens[0].literalValue, CellError.ref);
      expect(errorTokens[1].literalValue, CellError.na);
      expect(errorTokens[2].literalValue, CellError.divZero);
      expect(errorTokens[3].literalValue, CellError.value);
      expect(errorTokens[4].literalValue, CellError.name);
      expect(errorTokens[5].literalValue, CellError.num);
      expect(errorTokens[6].literalValue, CellError.nullError);
      expect(errorTokens[7].literalValue, CellError.circular);
    });

    test('FormulaEngine evaluates error literals and propagates errors', () {
      final engine = FormulaEngine();
      final wb = Workbook.createDefault();
      final sheet = wb.activeSheet;

      CellValue eval(String formula) {
        const coord = CellCoordinate(0, 0);
        sheet.setCell(Cell.fromInput(coord, formula));
        engine.recalculateWorkbook(wb);
        return sheet.getCell(coord)?.computedValue ?? const EmptyCellValue();
      }

      expect(eval('=#REF!'), const ErrorCellValue(CellError.ref));
      expect(eval('=#REF! + 10'), const ErrorCellValue(CellError.ref));
      expect(eval('=SUM(#REF!)'), const ErrorCellValue(CellError.ref));
      expect(eval('=SUM(#REF!:#REF!)'), const ErrorCellValue(CellError.ref));
      expect(
        eval('=IF(1>0, #N/A, #VALUE!)'),
        const ErrorCellValue(CellError.na),
      );
      expect(
        eval('=IF(1<0, #N/A, #VALUE!)'),
        const ErrorCellValue(CellError.value),
      );
    });

    test(
      'Deleting a row referenced by a formula results in #REF! evaluation',
      () {
        final engine = FormulaEngine();
        final wb = Workbook.createDefault();
        final sheet = wb.activeSheet;

        // A1 = 10, A2 = 20, A3 = =A1+A2
        sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), '10'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), '20'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(2, 0), '=A1+A2'));
        engine.recalculateWorkbook(wb);

        expect(
          sheet.getCell(const CellCoordinate(2, 0))?.computedValue,
          const NumberCellValue(30),
        );

        // Delete row 2 (row index 1, A2)
        final cmd = DeleteRowsCommand(
          worksheet: sheet,
          startRow: 1,
          count: 1,
          engine: engine,
          workbook: wb,
        );
        cmd.execute();

        // Formula shifted from A3 to A2, raw input is =A1+#REF!
        final resultCell = sheet.getCell(const CellCoordinate(1, 0));
        expect(resultCell?.rawInput, '=A1+#REF!');
        expect(resultCell?.computedValue, const ErrorCellValue(CellError.ref));

        // Undo restores original calculation
        cmd.undo();
        final restoredCell = sheet.getCell(const CellCoordinate(2, 0));
        expect(restoredCell?.rawInput, '=A1+A2');
        expect(restoredCell?.computedValue, const NumberCellValue(30));
      },
    );

    test('Deleting entire range referenced by SUM collapses to #REF!', () {
      final engine = FormulaEngine();
      final wb = Workbook.createDefault();
      final sheet = wb.activeSheet;

      // Rows 0..4 contain values, row 5 has =SUM(A1:A5)
      for (int i = 0; i < 5; i++) {
        sheet.setCell(Cell.fromInput(CellCoordinate(i, 0), '${(i + 1) * 10}'));
      }
      sheet.setCell(Cell.fromInput(const CellCoordinate(5, 0), '=SUM(A1:A5)'));
      engine.recalculateWorkbook(wb);

      expect(
        sheet.getCell(const CellCoordinate(5, 0))?.computedValue,
        const NumberCellValue(150),
      );

      // Delete rows 0..4
      final cmd = DeleteRowsCommand(
        worksheet: sheet,
        startRow: 0,
        count: 5,
        engine: engine,
        workbook: wb,
      );
      cmd.execute();

      final formulaCell = sheet.getCell(const CellCoordinate(0, 0));
      expect(formulaCell?.rawInput, '=SUM(#REF!)');
      expect(formulaCell?.computedValue, const ErrorCellValue(CellError.ref));
    });
  });
}
