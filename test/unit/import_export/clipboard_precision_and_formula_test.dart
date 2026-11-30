import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/data/import_export/clipboard_manager.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  String? clipboardStore;

  setUp(() {
    clipboardStore = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (
          MethodCall methodCall,
        ) async {
          if (methodCall.method == 'Clipboard.setData') {
            clipboardStore = methodCall.arguments['text'] as String?;
            return null;
          } else if (methodCall.method == 'Clipboard.getData') {
            return <String, dynamic>{'text': clipboardStore};
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  group('Clipboard precision & formula corruption tests', () {
    test('Preserves formula containing commas like =IFERROR(1/0,0) without splitting', () async {
      final state = WorkbookState();
      final sheet = state.activeWorksheet;
      final mgr = const ClipboardManager();

      // Enter formula in A1
      sheet.setCell(
        Cell.fromInput(const CellCoordinate(0, 0), '=IFERROR(1/0,0)'),
      );
      state.formulaEngine.recalculateAll(sheet);

      expect(
        sheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        '=IFERROR(1/0,0)',
      );
      expect(sheet.getCell(const CellCoordinate(0, 0))?.formattedText, '0');

      // Select A1 and copy
      state.selectCell(const CellCoordinate(0, 0));
      await mgr.copySelection(state);

      // Paste at B1
      state.selectCell(const CellCoordinate(0, 1));
      await mgr.pasteAtCursor(state);

      // B1 should have the formula, NOT be split into B1 and C1!
      final cellB1 = sheet.getCell(const CellCoordinate(0, 1));
      expect(cellB1, isNotNull);
      expect(cellB1!.isFormula, isTrue);
      expect(cellB1.rawInput, '=IFERROR(1/0,0)');
      expect(cellB1.formattedText, '0');

      // C1 must NOT have any remnant of split formula like "0)"
      final cellC1 = sheet.getCell(const CellCoordinate(0, 2));
      expect(cellC1, isNull);
    });

    test(
      'Preserves decimal precision and number format on copy and paste (8.00)',
      () async {
        final state = WorkbookState();
        final sheet = state.activeWorksheet;
        final mgr = const ClipboardManager();

        // Enter 8.00 with 2 decimal places in A1
        final style = CellStyle.defaultStyle.copyWith(
          numberFormat: const CellNumberFormat(
            type: NumberFormatType.number,
            decimalPlaces: 2,
          ),
        );
        sheet.setCell(
          Cell.fromInput(const CellCoordinate(0, 0), '8.00', style: style),
        );

        expect(
          sheet.getCell(const CellCoordinate(0, 0))?.formattedText,
          '8.00',
        );

        // Copy A1
        state.selectCell(const CellCoordinate(0, 0));
        await mgr.copySelection(state);

        // Paste at A2
        state.selectCell(const CellCoordinate(1, 0));
        await mgr.pasteAtCursor(state);

        final cellA2 = sheet.getCell(const CellCoordinate(1, 0));
        expect(cellA2, isNotNull);
        expect(cellA2!.style.numberFormat.decimalPlaces, 2);
        expect(cellA2.formattedText, '8.00');
      },
    );

    test('Undo reverses clipboard paste cleanly', () async {
      final state = WorkbookState();
      final sheet = state.activeWorksheet;
      final mgr = const ClipboardManager();

      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), '=SUM(10,20)'));
      state.formulaEngine.recalculateAll(sheet);

      state.selectCell(const CellCoordinate(0, 0));
      await mgr.copySelection(state);

      state.selectCell(const CellCoordinate(1, 0));
      await mgr.pasteAtCursor(state);

      expect(sheet.getCell(const CellCoordinate(1, 0))?.formattedText, '30');

      state.undo();
      expect(sheet.getCell(const CellCoordinate(1, 0)), isNull);

      state.redo();
      expect(sheet.getCell(const CellCoordinate(1, 0))?.formattedText, '30');
    });
  });
}
