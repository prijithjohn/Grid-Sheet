import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/core/commands/paste_special_command.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('PasteSpecialCommand Unit Tests', () {
    late Worksheet worksheet;
    late FormulaEngine engine;
    late Workbook workbook;

    setUp(() {
      worksheet = Worksheet(id: 'sheet1', name: 'Sheet1');
      workbook = Workbook(id: 'wb1', initialSheets: [worksheet]);
      engine = FormulaEngine();
    });

    test('Paste Values Only removes formulas and preserves target styles', () {
      // Setup source: cell A1 with formula '=B1*2' where B1=50
      engine.setCellInput(worksheet, const CellCoordinate(0, 1), '50');
      engine.setCellInput(worksheet, const CellCoordinate(0, 0), '=B1*2');
      engine.recalculateAll(worksheet);

      expect(
        worksheet.getCell(const CellCoordinate(0, 0))?.computedValue,
        equals(const NumberCellValue(100)),
      );

      // Target D1 has specific style: isBold = true
      final customStyle = CellStyle.defaultStyle.copyWith(isBold: true);
      worksheet.setCell(
        Cell.fromInput(
          const CellCoordinate(0, 3),
          'original',
          style: customStyle,
        ),
      );

      // Paste Values to D1
      final sourceCell = worksheet.getCell(const CellCoordinate(0, 0))!;
      final cmd = PasteSpecialCommand(
        worksheet: worksheet,
        origin: const CellCoordinate(0, 3),
        engine: engine,
        workbook: workbook,
        richCells: [
          [sourceCell],
        ],
        options: const PasteSpecialOptions(type: PasteSpecialType.valuesOnly),
      );

      cmd.execute();

      final target = worksheet.getCell(const CellCoordinate(0, 3))!;
      expect(target.isFormula, isFalse);
      expect(target.rawInput, equals('100'));
      expect(target.style.isBold, isTrue); // Preserves target style

      // Undo
      cmd.undo();
      final reverted = worksheet.getCell(const CellCoordinate(0, 3))!;
      expect(reverted.rawInput, equals('original'));
    });

    test(
      'Paste Formulas Only adjusts relative references and keeps target style',
      () {
        // Source A1: '=B1+10'
        engine.setCellInput(worksheet, const CellCoordinate(0, 0), '=B1+10');
        final sourceCell = worksheet.getCell(const CellCoordinate(0, 0))!;

        // Target style
        final customStyle = CellStyle.defaultStyle.copyWith(isItalic: true);
        worksheet.setCell(
          Cell.empty(const CellCoordinate(2, 2), style: customStyle),
        );

        // Paste Formulas from A1 to C3 (row delta = 2, col delta = 2)
        final cmd = PasteSpecialCommand(
          worksheet: worksheet,
          origin: const CellCoordinate(2, 2),
          engine: engine,
          workbook: workbook,
          richCells: [
            [sourceCell],
          ],
          sourceOrigin: const CellCoordinate(0, 0),
          options: const PasteSpecialOptions(type: PasteSpecialType.formulas),
        );

        cmd.execute();

        final target = worksheet.getCell(const CellCoordinate(2, 2))!;
        expect(target.isFormula, isTrue);
        expect(target.rawInput, equals('=D3+10'));
        expect(target.style.isItalic, isTrue);
      },
    );

    test(
      'Paste Formats Only copies style without changing target value/formula',
      () {
        // Source A1 with isBold & fontSize 16
        final srcStyle = CellStyle.defaultStyle.copyWith(
          isBold: true,
          fontSize: 16,
        );
        worksheet.setCell(
          Cell.fromInput(
            const CellCoordinate(0, 0),
            'SourceVal',
            style: srcStyle,
          ),
        );
        final sourceCell = worksheet.getCell(const CellCoordinate(0, 0))!;

        // Target B2 with existing value '=5*5'
        engine.setCellInput(worksheet, const CellCoordinate(1, 1), '=5*5');
        engine.recalculateAll(worksheet);

        final cmd = PasteSpecialCommand(
          worksheet: worksheet,
          origin: const CellCoordinate(1, 1),
          engine: engine,
          workbook: workbook,
          richCells: [
            [sourceCell],
          ],
          options: const PasteSpecialOptions(type: PasteSpecialType.formats),
        );

        cmd.execute();

        final target = worksheet.getCell(const CellCoordinate(1, 1))!;
        expect(target.rawInput, equals('=5*5')); // Content preserved
        expect(target.style.isBold, isTrue); // Style copied
        expect(target.style.fontSize, equals(16));
      },
    );

    test('Paste Column Widths updates target column dimensions', () {
      worksheet.setColumnWidth(5, 80);
      worksheet.setColumnWidth(6, 80);

      final cmd = PasteSpecialCommand(
        worksheet: worksheet,
        origin: const CellCoordinate(0, 5),
        engine: engine,
        workbook: workbook,
        sourceColumnWidths: [150.0, 220.0],
        options: const PasteSpecialOptions(type: PasteSpecialType.columnWidths),
      );

      cmd.execute();
      expect(worksheet.getColumnWidth(5), equals(150.0));
      expect(worksheet.getColumnWidth(6), equals(220.0));

      cmd.undo();
      expect(worksheet.getColumnWidth(5), equals(80.0));
      expect(worksheet.getColumnWidth(6), equals(80.0));
    });

    test('Transpose swaps rows and columns', () {
      // Source is a 2 rows x 3 columns block:
      // Row 0: 1, 2, 3
      // Row 1: 4, 5, 6
      final richCells = [
        [
          Cell.fromInput(const CellCoordinate(0, 0), '1'),
          Cell.fromInput(const CellCoordinate(0, 1), '2'),
          Cell.fromInput(const CellCoordinate(0, 2), '3'),
        ],
        [
          Cell.fromInput(const CellCoordinate(1, 0), '4'),
          Cell.fromInput(const CellCoordinate(1, 1), '5'),
          Cell.fromInput(const CellCoordinate(1, 2), '6'),
        ],
      ];

      // Paste Transpose at D1 (row 0, col 3) -> should become 3 rows x 2 cols
      final cmd = PasteSpecialCommand(
        worksheet: worksheet,
        origin: const CellCoordinate(0, 3),
        engine: engine,
        workbook: workbook,
        richCells: richCells,
        options: const PasteSpecialOptions(transpose: true),
      );

      cmd.execute();

      // Row 0: D1=1, E1=4
      expect(
        worksheet.getCell(const CellCoordinate(0, 3))?.rawInput,
        equals('1'),
      );
      expect(
        worksheet.getCell(const CellCoordinate(0, 4))?.rawInput,
        equals('4'),
      );
      // Row 1: D2=2, E2=5
      expect(
        worksheet.getCell(const CellCoordinate(1, 3))?.rawInput,
        equals('2'),
      );
      expect(
        worksheet.getCell(const CellCoordinate(1, 4))?.rawInput,
        equals('5'),
      );
      // Row 2: D3=3, E3=6
      expect(
        worksheet.getCell(const CellCoordinate(2, 3))?.rawInput,
        equals('3'),
      );
      expect(
        worksheet.getCell(const CellCoordinate(2, 4))?.rawInput,
        equals('6'),
      );

      cmd.undo();
      expect(worksheet.getCell(const CellCoordinate(0, 3)), isNull);
    });

    test('Skip Blanks does not overwrite existing target cells', () {
      worksheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Target1'));
      worksheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'Target2'));

      final richCells = [
        [Cell.fromInput(const CellCoordinate(0, 0), 'NewVal')],
        [Cell.empty(const CellCoordinate(1, 0))], // blank source
      ];

      final cmd = PasteSpecialCommand(
        worksheet: worksheet,
        origin: const CellCoordinate(0, 0),
        engine: engine,
        workbook: workbook,
        richCells: richCells,
        options: const PasteSpecialOptions(skipBlanks: true),
      );

      cmd.execute();
      expect(
        worksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        equals('NewVal'),
      );
      expect(
        worksheet.getCell(const CellCoordinate(1, 0))?.rawInput,
        equals('Target2'),
      ); // preserved
    });

    test('Mathematical Operations: Add, Subtract, Multiply, Divide', () {
      // Target cell has 100
      worksheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), '100'));

      // 1. Add 25 -> 125
      var cmd = PasteSpecialCommand(
        worksheet: worksheet,
        origin: const CellCoordinate(0, 0),
        engine: engine,
        workbook: workbook,
        richCells: [
          [Cell.fromInput(const CellCoordinate(0, 0), '25')],
        ],
        options: const PasteSpecialOptions(operation: PasteOperation.add),
      );
      cmd.execute();
      expect(
        worksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        equals('125'),
      );

      // 2. Multiply by 2 -> 250
      cmd = PasteSpecialCommand(
        worksheet: worksheet,
        origin: const CellCoordinate(0, 0),
        engine: engine,
        workbook: workbook,
        richCells: [
          [Cell.fromInput(const CellCoordinate(0, 0), '2')],
        ],
        options: const PasteSpecialOptions(operation: PasteOperation.multiply),
      );
      cmd.execute();
      expect(
        worksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        equals('250'),
      );

      // 3. Subtract 50 -> 200
      cmd = PasteSpecialCommand(
        worksheet: worksheet,
        origin: const CellCoordinate(0, 0),
        engine: engine,
        workbook: workbook,
        richCells: [
          [Cell.fromInput(const CellCoordinate(0, 0), '50')],
        ],
        options: const PasteSpecialOptions(operation: PasteOperation.subtract),
      );
      cmd.execute();
      expect(
        worksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        equals('200'),
      );

      // 4. Divide by 4 -> 50
      cmd = PasteSpecialCommand(
        worksheet: worksheet,
        origin: const CellCoordinate(0, 0),
        engine: engine,
        workbook: workbook,
        richCells: [
          [Cell.fromInput(const CellCoordinate(0, 0), '4')],
        ],
        options: const PasteSpecialOptions(operation: PasteOperation.divide),
      );
      cmd.execute();
      expect(
        worksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        equals('50'),
      );

      // 5. Divide by 0 -> #DIV/0!
      cmd = PasteSpecialCommand(
        worksheet: worksheet,
        origin: const CellCoordinate(0, 0),
        engine: engine,
        workbook: workbook,
        richCells: [
          [Cell.fromInput(const CellCoordinate(0, 0), '0')],
        ],
        options: const PasteSpecialOptions(operation: PasteOperation.divide),
      );
      cmd.execute();
      expect(
        worksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        equals('#DIV/0!'),
      );
    });
  });
}
