import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/domain/history/workbook_snapshot.dart';
import 'package:grid_sheet/features/history/services/version_history_service.dart';

void main() {
  group('Feature 13: Version History & Auto-Recovery Unit Tests', () {
    late Workbook workbook;
    late Worksheet sheet;

    setUp(() {
      sheet = Worksheet(id: 's1', name: 'Sheet1');
      workbook = Workbook(
        id: 'wb1',
        title: 'Budget.xlsx',
        initialSheets: [sheet],
      );

      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(0, 0),
          rawInput: 'Sales',
          computedValue: TextCellValue('Sales'),
        ),
      );
      sheet.setCell(
        const Cell(
          coordinate: CellCoordinate(0, 1),
          rawInput: '1000',
          computedValue: NumberCellValue(1000),
        ),
      );
    });

    test(
      'WorkbookSnapshot captures and deep-clones workbook state independently',
      () {
        final snap = WorkbookSnapshot.fromWorkbook(
          workbook,
          label: 'Initial Checkpoint',
        );

        expect(snap.sheetCount, equals(1));
        expect(snap.cellCount, equals(2));
        expect(snap.label, equals('Initial Checkpoint'));
        expect(snap.isAutoSnapshot, isFalse);

        // Mutate original workbook
        sheet.setCell(
          const Cell(
            coordinate: CellCoordinate(0, 1),
            rawInput: '9999',
            computedValue: NumberCellValue(9999),
          ),
        );

        // Restored workbook from snapshot should retain original value (1000)
        final restored = snap.createRestoredWorkbook();
        final cell = restored.activeSheet.getCell(const CellCoordinate(0, 1));
        expect(cell?.rawInput, equals('1000'));
      },
    );

    test(
      'computeDiff correctly identifies added, modified, and removed cells',
      () {
        final snap = WorkbookSnapshot.fromWorkbook(workbook, label: 'Base');

        // 1. Modify existing cell
        sheet.setCell(
          const Cell(
            coordinate: CellCoordinate(0, 1),
            rawInput: '2500',
            computedValue: NumberCellValue(2500),
          ),
        );

        // 2. Add new cell
        sheet.setCell(
          const Cell(
            coordinate: CellCoordinate(1, 0),
            rawInput: 'Costs',
            computedValue: TextCellValue('Costs'),
          ),
        );

        final diff = snap.computeDiff(workbook);
        expect(diff.currentCells, equals(3));
        expect(diff.snapshotCells, equals(2));
        expect(diff.modifiedCells, equals(1));
        expect(diff.addedCells, equals(1));
        expect(diff.removedCells, equals(0));
        expect(diff.hasChanges, isTrue);
        expect(diff.summary, contains('+1 new'));
        expect(diff.summary, contains('1 edited'));
      },
    );

    test('VersionHistoryService manages ring buffer and capacity', () {
      final service = VersionHistoryService(maxSnapshots: 3);

      service.captureSnapshot(workbook, label: 'V1', isAutoSnapshot: false);
      service.captureSnapshot(workbook, label: 'V2', isAutoSnapshot: true);
      service.captureSnapshot(workbook, label: 'V3', isAutoSnapshot: true);

      expect(service.snapshotCount, equals(3));
      expect(service.snapshots.first.label, equals('V3'));

      // Adding 4th should evict oldest auto snapshot (V2)
      service.captureSnapshot(workbook, label: 'V4', isAutoSnapshot: false);
      expect(service.snapshotCount, equals(3));
      expect(
        service.snapshots.map((s) => s.label).toList(),
        containsAll(['V4', 'V3', 'V1']),
      );

      // Deleting a snapshot
      final v1 = service.snapshots.firstWhere((s) => s.label == 'V1');
      final deleted = service.deleteSnapshot(v1.id);
      expect(deleted, isTrue);
      expect(service.snapshotCount, equals(2));

      // Clear all
      service.clearHistory();
      expect(service.snapshotCount, equals(0));
    });

    test('restoreSnapshot returns a fresh working workbook', () {
      final service = VersionHistoryService();
      final snap = service.captureSnapshot(workbook, label: 'V1');

      final restored = service.restoreSnapshot(snap.id);
      expect(restored, isNotNull);
      expect(restored!.sheets.length, equals(1));
      expect(
        restored.activeSheet.getCell(const CellCoordinate(0, 0))?.rawInput,
        equals('Sales'),
      );
    });
  });
}
