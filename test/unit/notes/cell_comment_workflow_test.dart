import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/features/data_tools/commands/set_cell_inputs_command.dart';
import 'package:grid_sheet/data/serialization/workbook_serializer.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/sorting/sorting.dart';

void main() {
  group('Cell comments', () {
    late WorkbookState state;

    setUp(() {
      state = WorkbookState();
    });

    test('create, edit, delete, undo, and redo use the command stack', () {
      const coordinate = CellCoordinate(2, 3);

      state.setComment(coordinate: coordinate, text: 'First comment');
      final created = state.getComment(coordinate)!;
      expect(created.text, 'First comment');
      expect(created.author, 'Local user');
      expect(created.sheetId, state.activeWorksheet.id);

      state.setComment(coordinate: coordinate, text: 'Edited comment');
      expect(state.getComment(coordinate)?.text, 'Edited comment');
      state.undo();
      expect(state.getComment(coordinate)?.text, 'First comment');
      state.redo();
      expect(state.getComment(coordinate)?.text, 'Edited comment');

      state.removeComment(coordinate);
      expect(state.getComment(coordinate), isNull);
      state.undo();
      expect(state.getComment(coordinate)?.text, 'Edited comment');
      state.redo();
      expect(state.getComment(coordinate), isNull);
    });

    test('comments and notes coexist and visibility is independent', () {
      const coordinate = CellCoordinate(0, 0);
      state.setNote(coordinate: coordinate, text: 'A separate note');
      state.setComment(coordinate: coordinate, text: 'A separate comment');

      expect(state.getNote(coordinate)?.text, 'A separate note');
      expect(state.getComment(coordinate)?.text, 'A separate comment');
      expect(
        state.isCommentVisible(state.activeWorksheet.id, coordinate),
        isTrue,
      );
      state.toggleCommentVisibility(state.activeWorksheet.id, coordinate);
      expect(
        state.isCommentVisible(state.activeWorksheet.id, coordinate),
        isFalse,
      );
      expect(state.isNoteVisible(state.activeWorksheet.id, coordinate), isTrue);
    });

    test(
      'navigation visits comments across sheets in sheet and cell order',
      () {
        final otherSheet = state.workbook.createSheet(name: 'Other');
        state.setComment(
          coordinate: const CellCoordinate(0, 0),
          text: 'First sheet',
        );
        state.setActiveSheetIndex(1);
        state.setComment(
          coordinate: const CellCoordinate(3, 2),
          text: 'Second sheet',
        );

        expect(state.navigateComment(next: true), isTrue);
        expect(state.activeWorksheet.id, state.workbook.sheets.first.id);
        expect(state.selection.primaryCell, const CellCoordinate(0, 0));
        expect(state.navigateComment(next: true), isTrue);
        expect(state.activeWorksheet, same(otherSheet));
        expect(state.selection.primaryCell, const CellCoordinate(3, 2));
        expect(state.navigateComment(next: true), isTrue);
        expect(state.activeWorksheet.id, state.workbook.sheets.first.id);
      },
    );

    test('row and column edits keep or remove comment references and undo', () {
      const rowCoordinate = CellCoordinate(2, 1);
      state.setNote(coordinate: rowCoordinate, text: 'Row note');
      state.setComment(coordinate: rowCoordinate, text: 'Row comment');
      state.selectCell(const CellCoordinate(1, 0));
      state.insertRowAtActive();
      expect(
        state.activeWorksheet.getComment(const CellCoordinate(3, 1))?.text,
        'Row comment',
      );
      expect(
        state.activeWorksheet.getNote(const CellCoordinate(3, 1))?.text,
        'Row note',
      );
      state.undo();
      expect(
        state.activeWorksheet.getComment(rowCoordinate)?.text,
        'Row comment',
      );
      expect(state.activeWorksheet.getNote(rowCoordinate)?.text, 'Row note');

      state.selectCell(const CellCoordinate(2, 0));
      state.deleteRowAtActive();
      expect(state.activeWorksheet.comments, isEmpty);
      expect(state.activeWorksheet.notes, isEmpty);
      state.undo();
      expect(
        state.activeWorksheet.getComment(rowCoordinate)?.text,
        'Row comment',
      );
      expect(state.activeWorksheet.getNote(rowCoordinate)?.text, 'Row note');

      state.selectCell(const CellCoordinate(0, 1));
      state.insertColumnAtActive();
      expect(
        state.activeWorksheet.getComment(const CellCoordinate(2, 2))?.text,
        'Row comment',
      );
      expect(
        state.activeWorksheet.getNote(const CellCoordinate(2, 2))?.text,
        'Row note',
      );
      state.undo();
      expect(
        state.activeWorksheet.getComment(rowCoordinate)?.text,
        'Row comment',
      );
      expect(state.activeWorksheet.getNote(rowCoordinate)?.text, 'Row note');
      state.selectCell(const CellCoordinate(0, 1));
      state.deleteColumnAtActive();
      expect(state.activeWorksheet.comments, isEmpty);
      expect(state.activeWorksheet.notes, isEmpty);
      state.undo();
      expect(
        state.activeWorksheet.getComment(rowCoordinate)?.text,
        'Row comment',
      );
      expect(state.activeWorksheet.getNote(rowCoordinate)?.text, 'Row note');
    });

    test(
      'row compaction remaps comments and undo restores their references',
      () {
        const duplicateRow = CellCoordinate(2, 0);
        const retainedRow = CellCoordinate(3, 0);
        state.setComment(coordinate: duplicateRow, text: 'Removed duplicate');
        state.setComment(coordinate: retainedRow, text: 'Retained row');
        final retainedId = state.getComment(retainedRow)!.id;

        state.executeCommand(
          SetCellInputsCommand(
            worksheet: state.activeWorksheet,
            engine: FormulaEngine(),
            workbook: state.workbook,
            inputs: const {},
            sourceStyles: const {},
            description: 'Compact rows',
            metadataRange: CellRange(
              const CellCoordinate(0, 0),
              const CellCoordinate(3, 0),
            ),
            rowMapping: const {0: 0, 1: 1, 2: null, 3: 2},
          ),
        );

        expect(state.activeWorksheet.comments, hasLength(1));
        expect(state.getComment(duplicateRow)?.id, retainedId);
        state.undo();
        expect(state.getComment(duplicateRow)?.text, 'Removed duplicate');
        expect(state.getComment(retainedRow)?.text, 'Retained row');
      },
    );

    test('sorting moves comments and notes with their source rows', () {
      const first = CellCoordinate(0, 0);
      const second = CellCoordinate(1, 0);
      state.activeWorksheet.setCell(Cell.fromInput(first, 'Z'));
      state.activeWorksheet.setCell(Cell.fromInput(second, 'A'));
      state.setNote(coordinate: first, text: 'Z note');
      state.setComment(coordinate: first, text: 'Z comment');
      state.setNote(coordinate: second, text: 'A note');
      state.setComment(coordinate: second, text: 'A comment');

      state.executeCommand(
        SortRangeCommand(
          worksheet: state.activeWorksheet,
          options: SortOptions(range: CellRange(first, second), sortColumn: 0),
          engine: state.formulaEngine,
          workbook: state.workbook,
        ),
      );

      expect(state.activeWorksheet.getNote(first)?.text, 'A note');
      expect(state.activeWorksheet.getComment(first)?.text, 'A comment');
      expect(state.activeWorksheet.getNote(second)?.text, 'Z note');
      expect(state.activeWorksheet.getComment(second)?.text, 'Z comment');
      state.undo();
      expect(state.activeWorksheet.getNote(first)?.text, 'Z note');
      expect(state.activeWorksheet.getComment(first)?.text, 'Z comment');
      expect(state.activeWorksheet.getNote(second)?.text, 'A note');
      expect(state.activeWorksheet.getComment(second)?.text, 'A comment');
    });

    test(
      'comments persist in .gsheet and older workbooks load without them',
      () {
        const coordinate = CellCoordinate(1, 2);
        state.setComment(coordinate: coordinate, text: 'Persistent review');
        final original = state.getComment(coordinate)!;

        const serializer = WorkbookSerializer();
        final encoded = serializer.encode(state.workbook);
        final restored = serializer.decode(encoded);
        final comment = restored.activeSheet.getComment(coordinate)!;
        expect(comment.id, original.id);
        expect(comment.sheetId, restored.activeSheet.id);
        expect(comment.text, 'Persistent review');
        expect(comment.createdAt, original.createdAt);
        expect(comment.updatedAt, original.updatedAt);

        final decoded = jsonDecode(encoded) as Map<String, dynamic>;
        final workbookJson = decoded['workbook'] as Map<String, dynamic>;
        final sheets = (workbookJson['sheets'] as List).map((value) {
          final sheetJson = Map<String, dynamic>.from(value as Map);
          sheetJson.remove('comments');
          return sheetJson;
        }).toList();
        workbookJson['sheets'] = sheets;
        expect(
          serializer.decode(jsonEncode(decoded)).activeSheet.comments,
          isEmpty,
        );
      },
    );
  });
}
