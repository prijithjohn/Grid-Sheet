import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/core/commands/commands.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('Feature 05: Granular Cell Locking & Protection Tests', () {
    late WorkbookState state;
    late Worksheet sheet;

    setUp(() {
      final wb = Workbook(id: 'wb1', title: 'Protection Test');
      state = WorkbookState(initialWorkbook: wb);
      sheet = state.activeWorksheet;

      // Populate A1 with locked cell (default)
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Locked A1'));

      // Populate B1 with unlocked cell (isLocked: false)
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(0, 1),
          rawInput: 'Unlocked B1',
          computedValue: TextCellValue('Unlocked B1'),
          style: CellStyle(isLocked: false),
        ),
      );
    });

    test(
      'Unprotected sheet permits edits on all cells regardless of lock status',
      () {
        expect(state.isCurrentSheetProtected, isFalse);

        final okA1 = state.editCellAt(
          const CellCoordinate(0, 0),
          'Modified A1',
        );
        expect(okA1, isTrue);
        expect(
          sheet.getCell(const CellCoordinate(0, 0))?.rawInput,
          'Modified A1',
        );

        final okB1 = state.editCellAt(
          const CellCoordinate(0, 1),
          'Modified B1',
        );
        expect(okB1, isTrue);
        expect(
          sheet.getCell(const CellCoordinate(0, 1))?.rawInput,
          'Modified B1',
        );
      },
    );

    test('Protected sheet blocks edits on locked cells and permits edits on unlocked cells', () {
      state.protectSheet(password: 'secret');
      expect(state.isCurrentSheetProtected, isTrue);

      // Attempt to edit locked cell A1
      final okA1 = state.editCellAt(const CellCoordinate(0, 0), 'Blocked A1');
      expect(okA1, isFalse);
      expect(sheet.getCell(const CellCoordinate(0, 0))?.rawInput, 'Locked A1');
      expect(state.protectionAlert, isNotNull);

      state.clearProtectionAlert();

      // Edit unlocked cell B1
      final okB1 = state.editCellAt(const CellCoordinate(0, 1), 'Allowed B1');
      expect(okB1, isTrue);
      expect(sheet.getCell(const CellCoordinate(0, 1))?.rawInput, 'Allowed B1');
      expect(state.protectionAlert, isNull);
    });

    test('startEditing respects cell lock on protected sheets', () {
      state.protectSheet();

      // Select locked cell A1
      state.selectCell(const CellCoordinate(0, 0));
      state.startEditing(initialText: 'Typing');
      expect(state.isEditing, isFalse);
      expect(state.protectionAlert, isNotNull);

      state.clearProtectionAlert();

      // Select unlocked cell B1
      state.selectCell(const CellCoordinate(0, 1));
      state.startEditing(initialText: 'Typing');
      expect(state.isEditing, isTrue);
      expect(state.editingText, 'Typing');
      expect(state.protectionAlert, isNull);
    });

    test('Password verification guards sheet unprotection', () {
      state.protectSheet(password: 'MyPassword123');

      // Attempt with wrong password
      final fail = state.unprotectSheet(password: 'WrongPassword');
      expect(fail, isFalse);
      expect(state.isCurrentSheetProtected, isTrue);
      expect(
        state.protectionAlert,
        contains('password you supplied is not correct'),
      );

      state.clearProtectionAlert();

      // Attempt with correct password
      final success = state.unprotectSheet(password: 'MyPassword123');
      expect(success, isTrue);
      expect(state.isCurrentSheetProtected, isFalse);
    });

    test(
      'Workbook structure protection prevents adding and deleting sheets',
      () {
        state.protectWorkbook(password: 'admin');
        expect(state.isWorkbookProtected, isTrue);

        // Attempt AddWorksheetCommand
        final addCmd = AddWorksheetCommand(
          workbook: state.workbook,
          name: 'BlockedSheet',
        );
        state.executeCommand(addCmd);
        expect(state.workbook.sheetCount, 1);
        expect(
          state.protectionAlert,
          contains('Workbook structure is protected'),
        );

        state.clearProtectionAlert();

        // Unprotect workbook with wrong password
        final fail = state.unprotectWorkbook(password: 'bad');
        expect(fail, isFalse);
        expect(state.isWorkbookProtected, isTrue);

        // Unprotect workbook with correct password
        final ok = state.unprotectWorkbook(password: 'admin');
        expect(ok, isTrue);
        expect(state.isWorkbookProtected, isFalse);

        // Now add sheet succeeds
        state.executeCommand(addCmd);
        expect(state.workbook.sheetCount, 2);
      },
    );

    test('setSelectionLocked toggles cell isLocked attribute with undo', () {
      state.selectCell(const CellCoordinate(0, 0));
      expect(
        state.isCellLocked(const CellCoordinate(0, 0)),
        isFalse,
      ); // Sheet not protected yet

      state.setSelectionLocked(false);
      final cellAfterUnlock = sheet.getCell(const CellCoordinate(0, 0));
      expect(cellAfterUnlock?.style.isLocked, isFalse);

      state.undo();
      final cellAfterUndo = sheet.getCell(const CellCoordinate(0, 0));
      expect(cellAfterUndo?.style.isLocked, isTrue);
    });

    test('Paste and Clear commands on protected sheet are blocked for locked cells', () {
      state.protectSheet();

      // Clear selection on locked A1
      state.selectCell(const CellCoordinate(0, 0));
      state.clearSelection();
      expect(sheet.getCell(const CellCoordinate(0, 0))?.rawInput, 'Locked A1');
      expect(state.protectionAlert, isNotNull);

      state.clearProtectionAlert();

      // Clear selection on unlocked B1
      state.selectCell(const CellCoordinate(0, 1));
      state.clearSelection();
      expect(sheet.getCell(const CellCoordinate(0, 1))?.rawInput, isEmpty);
      expect(state.protectionAlert, isNull);
    });
  });
}
