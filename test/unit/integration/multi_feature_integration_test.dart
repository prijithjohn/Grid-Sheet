import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/core/commands/note_commands.dart';
import 'package:grid_sheet/data/import_export/clipboard_manager.dart';
import 'package:grid_sheet/data/persistence/file_persistence_service.dart';
import 'package:grid_sheet/data/serialization/workbook_serializer.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:path/path.dart' as p;

void main() {
  group('Multi-Feature Integration Tests', () {
    late WorkbookState state;

    setUp(() {
      state = WorkbookState();
    });

    test('Notes + Clear Selection + Undo/Redo integration', () {
      final coord = const CellCoordinate(2, 3);
      final note = CellNote(
        coordinate: coord,
        author: 'Integration Tester',
        text: 'Important note on cell C4',
      );

      // 1. Set cell note
      state.executeCommand(
        SetCellNoteCommand(
          worksheet: state.activeWorksheet,
          coordinate: coord,
          newNote: note,
          oldNote: null,
        ),
      );
      expect(state.getNote(coord)?.text, equals('Important note on cell C4'));

      // 2. Clear range containing the note
      state.activeWorksheet.clearRange(
        CellRange(const CellCoordinate(1, 1), const CellCoordinate(4, 4)),
      );
      expect(state.getNote(coord), isNull);

      // 3. Command undo/redo for note
      state.undo();
      expect(
        state.getNote(coord),
        isNull,
      ); // Since command stack was at note creation
      state.redo();
      expect(state.getNote(coord)?.text, equals('Important note on cell C4'));
    });

    test('Data Validation + Cell Edit pipeline integration', () {
      final range = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(5, 0),
      );
      final rule = DataValidationRule(
        range: range,
        type: DataValidationType.wholeNumber,
        operator: DataValidationOperator.between,
        value1: '10',
        value2: '100',
        errorTitle: 'Invalid Range',
        errorMessage: 'Number must be between 10 and 100',
        errorStyle: DataValidationErrorStyle.stop,
      );

      // 1. Apply validation rule
      state.setValidationRule(rule);
      expect(
        state.activeWorksheet.getValidationRuleForCell(
          const CellCoordinate(2, 0),
        ),
        equals(rule),
      );

      // 2. Attempt editing cell with invalid input (strict stop)
      final ok1 = state.editCellAt(const CellCoordinate(2, 0), '5');
      expect(ok1, isFalse);
      expect(state.lastValidationError, isNotNull);

      // 3. Edit cell with valid input
      final ok2 = state.editCellAt(const CellCoordinate(2, 0), '50');
      expect(ok2, isTrue);
      expect(state.lastValidationError, isNull);
      expect(
        state.activeWorksheet.getCell(const CellCoordinate(2, 0))?.rawInput,
        equals('50'),
      );
    });

    test('Data Validation + List Dropdown integration', () {
      final range = CellRange(
        const CellCoordinate(0, 1),
        const CellCoordinate(10, 1),
      );
      final rule = DataValidationRule(
        range: range,
        type: DataValidationType.list,
        value1: 'Alpha, Beta, Gamma',
        errorStyle: DataValidationErrorStyle.stop,
      );

      state.setValidationRule(rule);
      expect(rule.listItems, equals(['Alpha', 'Beta', 'Gamma']));

      // Valid option
      final ok1 = state.editCellAt(const CellCoordinate(1, 1), 'Beta');
      expect(ok1, isTrue);
      expect(
        state.activeWorksheet.getCell(const CellCoordinate(1, 1))?.rawInput,
        equals('Beta'),
      );

      // Invalid option
      final ok2 = state.editCellAt(const CellCoordinate(1, 1), 'Delta');
      expect(ok2, isFalse);
      expect(state.lastValidationError, contains('not in the allowed list'));
    });

    test('Conditional Formatting + Dynamic Value Changes', () {
      final coord = const CellCoordinate(0, 0);

      // Add conditional format: cell > 50 gets light green background
      final rule = ConditionalFormatRule(
        id: 'rule_1',
        type: ConditionalRuleType.greaterThan,
        value1: '50',
        range: CellRange(coord, coord),
        style: ConditionalStyle.lightGreen,
      );
      state.addConditionalRule(rule);

      // 1. Initial value 20 -> does not trigger rule
      state.editCellAt(coord, '20');
      final style1 = state.getEffectiveCellStyle(coord);
      expect(style1.fillColor, isNull);

      // 2. Updated value 80 -> triggers rule
      state.editCellAt(coord, '80');
      final style2 = state.getEffectiveCellStyle(coord);
      expect(style2.fillColor, equals(ConditionalStyle.lightGreen.fillColor));
    });

    test('Tables + Charts update from shared data and persist together', () {
      state.editCellAt(const CellCoordinate(0, 0), 'Product');
      state.editCellAt(const CellCoordinate(0, 1), 'Sales');
      state.editCellAt(const CellCoordinate(1, 0), 'Apples');
      state.editCellAt(const CellCoordinate(1, 1), '10');
      state.editCellAt(const CellCoordinate(2, 0), 'Pears');
      state.editCellAt(const CellCoordinate(2, 1), '5');

      final range = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(2, 1),
      );
      final table = state.createTable(range: range, name: 'SalesTable')!;
      final chart = SheetChart(
        id: 'sales_chart',
        type: ChartType.column,
        sourceRange: table.range,
        title: 'Sales by product',
      );
      state.insertChart(chart);

      ChartData chartData() =>
          ChartDataExtractor.extract(state.activeWorksheet, chart.sourceRange);

      expect(chartData().series.single.values, [10, 5]);
      state.editCellAt(const CellCoordinate(1, 1), '12');
      expect(chartData().series.single.values, [12, 5]);

      const serializer = WorkbookSerializer();
      final restored = serializer.decode(serializer.encode(state.workbook));
      final restoredSheet = restored.sheets.single;
      expect(restoredSheet.getTableByName('SalesTable'), isNotNull);
      expect(restoredSheet.getChart('sales_chart'), isNotNull);
      expect(
        ChartDataExtractor.extract(
          restoredSheet,
          restoredSheet.getChart('sales_chart')!.sourceRange,
        ).series.single.values,
        [12, 5],
      );
    });

    test('Formula recalculation refreshes conditional formatting', () {
      const source = CellCoordinate(0, 0);
      const formulaCell = CellCoordinate(0, 1);
      state.editCellAt(source, '2');
      state.editCellAt(formulaCell, '=A1*3');
      state.addConditionalRule(
        ConditionalFormatRule(
          id: 'formula_threshold',
          type: ConditionalRuleType.greaterThan,
          value1: '5',
          range: CellRange(formulaCell, formulaCell),
          style: ConditionalStyle.lightGreen,
        ),
      );

      expect(
        (state.activeWorksheet.getCell(formulaCell)!.computedValue
                as NumberCellValue)
            .value,
        6,
      );
      expect(
        state.getEffectiveCellStyle(formulaCell).fillColor,
        ConditionalStyle.lightGreen.fillColor,
      );

      state.editCellAt(source, '1');
      expect(
        (state.activeWorksheet.getCell(formulaCell)!.computedValue
                as NumberCellValue)
            .value,
        3,
      );
      expect(state.getEffectiveCellStyle(formulaCell).fillColor, isNull);

      state.editCellAt(source, '4');
      expect(
        (state.activeWorksheet.getCell(formulaCell)!.computedValue
                as NumberCellValue)
            .value,
        12,
      );
      expect(
        state.getEffectiveCellStyle(formulaCell).fillColor,
        ConditionalStyle.lightGreen.fillColor,
      );
    });

    testWidgets('List validation is enforced for edits and clipboard paste', (
      tester,
    ) async {
      const first = CellCoordinate(0, 0);
      const second = CellCoordinate(0, 1);
      state.setValidationRule(
        DataValidationRule(
          range: CellRange(first, second),
          type: DataValidationType.list,
          value1: 'Alpha, Beta',
          errorStyle: DataValidationErrorStyle.stop,
        ),
      );

      expect(state.editCellAt(first, 'Beta'), isTrue);
      expect(state.editCellAt(first, 'Gamma'), isFalse);
      expect(state.activeWorksheet.getCell(first)?.rawInput, 'Beta');

      var clipboardText = 'Alpha\tGamma';
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.getData') {
          return {'text': clipboardText};
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );

      state.selectCell(first);
      final clipboard = const ClipboardManager();
      expect(await clipboard.pasteAtCursor(state), 0);
      expect(state.activeWorksheet.getCell(first)?.rawInput, 'Beta');
      expect(state.activeWorksheet.getCell(second), isNull);
      expect(state.lastValidationError, contains('not in the allowed list'));

      clipboardText = 'Alpha\tBeta';
      expect(await clipboard.pasteAtCursor(state), 2);
      expect(state.activeWorksheet.getCell(first)?.rawInput, 'Alpha');
      expect(state.activeWorksheet.getCell(second)?.rawInput, 'Beta');
    });

    test('Mixed command history undoes and redoes in reverse order', () {
      const valueCell = CellCoordinate(0, 0);
      const noteCell = CellCoordinate(0, 1);
      const linkCell = CellCoordinate(0, 2);
      state.editCellAt(valueCell, '42');

      final validation = DataValidationRule(
        range: CellRange(
          const CellCoordinate(1, 0),
          const CellCoordinate(1, 0),
        ),
        type: DataValidationType.list,
        value1: 'Yes, No',
      );
      state.setValidationRule(validation);
      state.setNote(coordinate: noteCell, text: 'Review this row');
      state.setHyperlink(
        coordinate: linkCell,
        url: 'https://example.com',
        displayText: 'Reference',
      );
      state.insertShape(
        const SheetShape(
          id: 'undo_shape',
          type: ShapeType.rectangle,
          left: 20,
          top: 20,
          width: 100,
          height: 60,
        ),
      );
      state.insertChart(
        SheetChart(
          id: 'undo_chart',
          type: ChartType.line,
          sourceRange: CellRange(valueCell, valueCell),
          title: 'Undo test',
        ),
      );

      for (var i = 0; i < 6; i++) {
        expect(state.undo(), isTrue);
      }
      expect(state.activeWorksheet.getChart('undo_chart'), isNull);
      expect(state.activeWorksheet.getShape('undo_shape'), isNull);
      expect(state.getHyperlink(linkCell), isNull);
      expect(state.getNote(noteCell), isNull);
      expect(
        state.getValidationRuleForCell(const CellCoordinate(1, 0)),
        isNull,
      );
      expect(state.activeWorksheet.getCell(valueCell)?.rawInput, isNull);

      for (var i = 0; i < 6; i++) {
        expect(state.redo(), isTrue);
      }
      expect(state.activeWorksheet.getCell(valueCell)?.rawInput, '42');
      expect(
        state.getValidationRuleForCell(const CellCoordinate(1, 0)),
        isNotNull,
      );
      expect(state.getNote(noteCell)?.text, 'Review this row');
      expect(state.getHyperlink(linkCell)?.url, 'https://example.com');
      expect(state.activeWorksheet.getShape('undo_shape'), isNotNull);
      expect(state.activeWorksheet.getChart('undo_chart'), isNotNull);
    });

    test(
      'Complete supported feature set survives .gsheet file round-trip',
      () async {
        state.editCellAt(const CellCoordinate(0, 0), 'Item');
        state.editCellAt(const CellCoordinate(0, 1), 'Amount');
        state.editCellAt(const CellCoordinate(1, 0), 'Books');
        state.editCellAt(const CellCoordinate(1, 1), '20');
        state.editCellAt(const CellCoordinate(2, 0), 'Total');
        state.editCellAt(const CellCoordinate(2, 1), '=B2*2');

        final table = state.createTable(
          range: CellRange(
            const CellCoordinate(0, 0),
            const CellCoordinate(2, 1),
          ),
          name: 'PersistenceTable',
        )!;
        state.insertChart(
          SheetChart(
            id: 'persistence_chart',
            type: ChartType.bar,
            sourceRange: table.range,
            title: 'Persisted amounts',
          ),
        );
        state.insertPicture(
          SheetPicture(
            id: 'persistence_picture',
            bytes: Uint8List.fromList(const [1, 2, 3]),
            name: 'sample.png',
            left: 40,
            top: 50,
            width: 80,
            height: 60,
            originalWidth: 80,
            originalHeight: 60,
          ),
        );
        state.insertShape(
          const SheetShape(
            id: 'persistence_shape',
            type: ShapeType.ellipse,
            left: 140,
            top: 50,
            width: 70,
            height: 60,
          ),
        );
        state.setHyperlink(
          coordinate: const CellCoordinate(0, 3),
          url: 'https://example.com/books',
          displayText: 'Book details',
        );
        state.setNote(
          coordinate: const CellCoordinate(1, 3),
          text: 'Verified entry',
          author: 'Integration test',
        );
        state.setValidationRule(
          DataValidationRule(
            range: CellRange(
              const CellCoordinate(0, 4),
              const CellCoordinate(1, 4),
            ),
            type: DataValidationType.list,
            value1: 'Yes, No',
          ),
        );
        state.addConditionalRule(
          ConditionalFormatRule(
            id: 'persistence_conditional',
            type: ConditionalRuleType.greaterThan,
            value1: '10',
            range: CellRange(
              const CellCoordinate(1, 1),
              const CellCoordinate(2, 1),
            ),
            style: ConditionalStyle.lightGreen,
          ),
        );

        final tempDir = await Directory.systemTemp.createTemp(
          'gsheet_phase6b_integration_',
        );
        addTearDown(() async {
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        });
        final path = p.join(tempDir.path, 'complete_workbook.gsheet');
        final persistence = FilePersistenceService();
        await persistence.saveWorkbook(state.workbook, path);
        final reopened = await persistence.loadWorkbook(path);
        final reopenedSheet = reopened.sheets.single;

        expect(reopenedSheet.getTableByName('PersistenceTable'), isNotNull);
        expect(reopenedSheet.getChart('persistence_chart'), isNotNull);
        expect(reopenedSheet.getPicture('persistence_picture')?.bytes, [
          1,
          2,
          3,
        ]);
        expect(
          reopenedSheet.getShape('persistence_shape')?.type,
          ShapeType.ellipse,
        );
        expect(
          reopenedSheet.getHyperlink(const CellCoordinate(0, 3))?.url,
          'https://example.com/books',
        );
        expect(
          reopenedSheet.getNote(const CellCoordinate(1, 3))?.text,
          'Verified entry',
        );
        expect(
          reopenedSheet.getValidationRuleForCell(const CellCoordinate(0, 4)),
          isNotNull,
        );
        expect(
          reopenedSheet.conditionalRules.single.id,
          'persistence_conditional',
        );
        expect(
          reopenedSheet.getCell(const CellCoordinate(2, 1))?.rawInput,
          '=B2*2',
        );
        expect(
          reopenedSheet.getCell(const CellCoordinate(0, 0))?.style.fillColor,
          table.headerFillColor,
        );
        expect(
          reopenedSheet.getEffectiveStyle(const CellCoordinate(1, 1)).fillColor,
          ConditionalStyle.lightGreen.fillColor,
        );
      },
    );

    test('Full Workbook Serialization round-trip with Notes, Validation, and Formulas', () {
      final sheet = state.activeWorksheet;

      // Add cell values
      state.editCellAt(const CellCoordinate(0, 0), '100');
      state.editCellAt(const CellCoordinate(0, 1), '=A1*2');

      // Add note
      final note = const CellNote(
        coordinate: CellCoordinate(0, 1),
        author: 'Reviewer',
        text: 'Checked and approved formula',
      );
      sheet.setNote(note);

      // Add validation
      final rule = DataValidationRule(
        range: CellRange(
          const CellCoordinate(0, 0),
          const CellCoordinate(0, 0),
        ),
        type: DataValidationType.wholeNumber,
        operator: DataValidationOperator.greaterThan,
        value1: '0',
      );
      sheet.addValidationRule(rule);

      // Serialize
      const serializer = WorkbookSerializer();
      final json = serializer.encode(state.workbook);

      // Deserialize
      final restored = serializer.decode(json);
      final restoredSheet = restored.sheets[0];

      // Verify cells and formulas
      expect(
        restoredSheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        equals('100'),
      );
      expect(
        restoredSheet.getCell(const CellCoordinate(0, 1))?.rawInput,
        equals('=A1*2'),
      );

      // Verify notes
      final restoredNote = restoredSheet.getNote(const CellCoordinate(0, 1));
      expect(restoredNote, isNotNull);
      expect(restoredNote?.author, equals('Reviewer'));
      expect(restoredNote?.text, equals('Checked and approved formula'));

      // Verify validation rules
      final restoredRule = restoredSheet.getValidationRuleForCell(
        const CellCoordinate(0, 0),
      );
      expect(restoredRule, isNotNull);
      expect(restoredRule?.type, equals(DataValidationType.wholeNumber));
      expect(restoredRule?.value1, equals('0'));
    });
  });
}
