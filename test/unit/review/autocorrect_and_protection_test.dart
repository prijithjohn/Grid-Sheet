import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/review/services/autocorrect_service.dart';

void main() {
  group('AutoCorrectService', () {
    late AutoCorrectService service;

    setUp(() {
      service = AutoCorrectService();
    });

    test('replaces standard symbols', () {
      expect(service.apply('(c)'), '©');
      expect(service.apply('(r)'), '®');
      expect(service.apply('(tm)'), '™');
      expect(service.apply('+-'), '±');
      expect(service.apply('!='), '≠');
      expect(service.apply('<='), '≤');
      expect(service.apply('>='), '≥');
      expect(service.apply('-->'), '→');
      expect(service.apply('<--'), '←');
    });

    test('replaces common typos in sentence', () {
      expect(service.apply('teh'), 'the');
      expect(
        service.apply('teh quick fox adn the dog'),
        'the quick fox and the dog',
      );
    });

    test('does not modify formula inputs', () {
      expect(service.apply('=SUM(A1:A5)'), '=SUM(A1:A5)');
      expect(service.apply('==teh'), '==teh');
    });

    test('supports adding and deleting custom replacement rules', () {
      service.addRule('dept', 'Department');
      expect(service.apply('Finance dept'), 'Finance Department');

      service.removeRule('dept');
      expect(service.apply('Finance dept'), 'Finance dept');
    });

    test('respects isEnabled flag', () {
      service.isEnabled = false;
      expect(service.apply('(c)'), '(c)');
      expect(service.apply('teh'), 'teh');

      service.isEnabled = true;
      expect(service.apply('(c)'), '©');
    });
  });

  group('WorkbookState Protection Enforcement', () {
    late WorkbookState state;

    setUp(() {
      state = WorkbookState();
    });

    test('worksheet protection blocks editing locked cells and sets protectionAlert', () {
      state.protectSheet(password: 'pass123');
      expect(state.isCurrentSheetProtected, isTrue);

      // Editing locked cell should fail
      state.selectCell(const CellCoordinate(0, 0));
      state.startEditing();
      expect(state.isEditing, isFalse);
      expect(state.protectionAlert, contains('protected'));

      state.clearProtectionAlert();
      expect(state.protectionAlert, isNull);

      final canEdit = state.editCellAt(const CellCoordinate(0, 0), 'New Value');
      expect(canEdit, isFalse);
      expect(state.protectionAlert, contains('protected'));
    });

    test('unlocked cell can be edited even when worksheet is protected', () {
      state.selectCell(const CellCoordinate(1, 1));
      state.applyStyleToSelection((s) => s.copyWith(isLocked: false));

      state.protectSheet(password: 'pass123');

      final canEdit = state.editCellAt(
        const CellCoordinate(1, 1),
        'Allowed Value',
      );
      expect(canEdit, isTrue);
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(1, 1))
            ?.value
            .displayString,
        'Allowed Value',
      );
    });

    test('worksheet protection blocks clearSelection on locked cells', () {
      state.editCellAt(const CellCoordinate(0, 0), 'Protected Value');
      state.protectSheet(password: 'pass123');

      state.clearSelection();
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(0, 0))
            ?.value
            .displayString,
        'Protected Value',
      );
      expect(state.protectionAlert, contains('protected'));
    });

    test('unprotecting worksheet restores full editing capability', () {
      state.protectSheet(password: 'pass123');
      state.selectCell(const CellCoordinate(0, 0));
      state.startEditing();
      expect(state.isEditing, isFalse);

      state.unprotectSheet(password: 'pass123');
      expect(state.isCurrentSheetProtected, isFalse);

      expect(
        state.editCellAt(const CellCoordinate(0, 0), 'Edited Now'),
        isTrue,
      );
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(0, 0))
            ?.value
            .displayString,
        'Edited Now',
      );
    });

    test('workbook protection blocks sheet structure modifications and sets protectionAlert', () {
      state.protectWorkbook(password: 'pass123');
      expect(state.isWorkbookProtected, isTrue);

      final initialSheetName = state.sheets[0].name;

      state.addWorksheet(name: 'Unauthorized Sheet');
      expect(state.protectionAlert, contains('protected'));
      expect(state.sheets.length, 1);

      state.clearProtectionAlert();
      state.renameWorksheet(0, 'Unauthorized Name');
      expect(state.protectionAlert, contains('protected'));
      expect(state.sheets[0].name, initialSheetName);

      state.clearProtectionAlert();
      state.removeWorksheetAt(0);
      expect(state.protectionAlert, contains('protected'));
      expect(state.sheets.length, 1);

      // Unprotect workbook
      state.unprotectWorkbook(password: 'pass123');
      expect(state.isWorkbookProtected, isFalse);

      // Now adding sheet works
      state.addWorksheet(name: 'Sheet2');
      expect(state.sheets.length, 2);
    });

    test('autocorrect is applied during cell edit', () {
      state.editCellAt(const CellCoordinate(0, 0), 'teh result (c)');
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(0, 0))
            ?.value
            .displayString,
        'the result ©',
      );
    });
  });
}
