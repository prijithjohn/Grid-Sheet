import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/core/commands/note_commands.dart';
import 'package:grid_sheet/data/serialization/workbook_serializer.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('Feature 7 — Cell Note Unit & Workflow Tests', () {
    late WorkbookState state;

    setUp(() {
      state = WorkbookState();
    });

    test('Create, retrieve, edit, and delete a cell note', () {
      final coord = const CellCoordinate(2, 3);

      expect(state.getNote(coord), isNull);

      // Create
      state.setNote(
        coordinate: coord,
        text: 'Initial review note',
        author: 'Alice',
      );
      final note1 = state.getNote(coord);
      expect(note1, isNotNull);
      expect(note1!.text, 'Initial review note');
      expect(note1.author, 'Alice');
      expect(note1.coordinate, coord);

      // Edit
      state.setNote(coordinate: coord, text: 'Updated note content');
      final note2 = state.getNote(coord);
      expect(note2, isNotNull);
      expect(note2!.text, 'Updated note content');

      // Delete
      state.removeNote(coord);
      expect(state.getNote(coord), isNull);
    });

    test('Undo and Redo restores note state accurately', () {
      final coord = const CellCoordinate(4, 1);

      // 1. Add note
      state.executeCommand(
        SetCellNoteCommand(
          worksheet: state.activeWorksheet,
          coordinate: coord,
          oldNote: null,
          newNote: CellNote(coordinate: coord, text: 'Note version 1'),
        ),
      );
      expect(state.getNote(coord)?.text, 'Note version 1');

      // 2. Edit note
      final currentNote = state.getNote(coord);
      state.executeCommand(
        SetCellNoteCommand(
          worksheet: state.activeWorksheet,
          coordinate: coord,
          oldNote: currentNote,
          newNote: CellNote(coordinate: coord, text: 'Note version 2'),
        ),
      );
      expect(state.getNote(coord)?.text, 'Note version 2');

      // 3. Undo edit -> should be version 1
      state.undo();
      expect(state.getNote(coord)?.text, 'Note version 1');

      // 4. Undo add -> should be null
      state.undo();
      expect(state.getNote(coord), isNull);

      // 5. Redo add -> should be version 1
      state.redo();
      expect(state.getNote(coord)?.text, 'Note version 1');

      // 6. Redo edit -> should be version 2
      state.redo();
      expect(state.getNote(coord)?.text, 'Note version 2');
    });

    test('Preserves cell value, formula, and formatting when note is added/removed', () {
      final coord = const CellCoordinate(1, 1);
      final cell = Cell(
        coordinate: coord,
        rawInput: '=A1*2',
        computedValue: const NumberCellValue(42),
        style: const CellStyle(isBold: true),
      );
      state.activeWorksheet.setCell(cell);

      // Add note
      state.setNote(coordinate: coord, text: 'Check this formula');
      final cellAfterNote = state.activeWorksheet.getCell(coord);
      expect(cellAfterNote?.value.displayString, '42');
      expect(cellAfterNote?.rawInput, '=A1*2');
      expect(cellAfterNote?.style.isBold, isTrue);

      // Remove note
      state.removeNote(coord);
      final cellAfterRemove = state.activeWorksheet.getCell(coord);
      expect(cellAfterRemove?.value.displayString, '42');
      expect(cellAfterRemove?.rawInput, '=A1*2');
      expect(cellAfterRemove?.style.isBold, isTrue);
    });

    test('Clearing cell or clearing range removes note without orphaning', () {
      final coord1 = const CellCoordinate(5, 2);
      final coord2 = const CellCoordinate(5, 3);
      state.setNote(coordinate: coord1, text: 'Note on B6');
      state.setNote(coordinate: coord2, text: 'Note on C6');

      expect(state.getNote(coord1), isNotNull);
      expect(state.getNote(coord2), isNotNull);

      // Clear range B6:C6
      state.activeWorksheet.clearRange(CellRange(coord1, coord2));
      expect(state.getNote(coord1), isNull);
      expect(state.getNote(coord2), isNull);
    });

    test('Serialization and backward compatibility in .gsheet format', () {
      final coord = const CellCoordinate(0, 0);
      state.setNote(
        coordinate: coord,
        text: 'Persistent Note',
        author: 'QA Tester',
      );

      const serializer = WorkbookSerializer();
      final encoded = serializer.encode(state.workbook);
      expect(encoded.contains('Persistent Note'), isTrue);

      // Deserialize
      final restored = serializer.decode(encoded);
      final restoredSheet = restored.sheets.first;
      final restoredNote = restoredSheet.getNote(coord);

      expect(restoredNote, isNotNull);
      expect(restoredNote!.text, 'Persistent Note');
      expect(restoredNote.author, 'QA Tester');

      // Backward compatibility: deserialize JSON without 'notes' field
      final decodedMap = jsonDecode(encoded) as Map<String, dynamic>;
      final wbMap = decodedMap['workbook'] as Map<String, dynamic>;
      final sheets = (wbMap['sheets'] as List).map((s) {
        final sheetMap = Map<String, dynamic>.from(s as Map);
        sheetMap.remove('notes');
        return sheetMap;
      }).toList();
      wbMap['sheets'] = sheets;

      final backwardRestored = serializer.decode(jsonEncode(decodedMap));
      expect(backwardRestored.sheets.first.notes, isEmpty);
    });
  });
}
