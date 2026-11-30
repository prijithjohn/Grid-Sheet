import '../cell/cell_coordinate.dart';
import '../cell/cell_model.dart';
import '../workbook/workbook_model.dart';
import '../worksheet/worksheet_model.dart';

/// Summary of differences between two workbook states.
class VersionDiffSummary {
  const VersionDiffSummary({
    required this.currentCells,
    required this.snapshotCells,
    required this.addedCells,
    required this.modifiedCells,
    required this.removedCells,
    required this.sheetDifference,
  });

  final int currentCells;
  final int snapshotCells;
  final int addedCells;
  final int modifiedCells;
  final int removedCells;
  final int sheetDifference;

  bool get hasChanges =>
      addedCells > 0 ||
      modifiedCells > 0 ||
      removedCells > 0 ||
      sheetDifference != 0;

  String get summary {
    if (!hasChanges) {
      return 'Identical to current workbook';
    }
    final parts = <String>[];
    if (addedCells > 0) parts.add('+$addedCells new');
    if (modifiedCells > 0) parts.add('$modifiedCells edited');
    if (removedCells > 0) parts.add('-$removedCells removed');
    if (sheetDifference != 0) {
      parts.add('${sheetDifference > 0 ? "+" : ""}$sheetDifference sheets');
    }
    return parts.join(', ');
  }
}

/// An immutable point-in-time snapshot of a [Workbook] for rollback and auto-recovery.
class WorkbookSnapshot {
  WorkbookSnapshot({
    required this.id,
    required this.timestamp,
    required this.label,
    required this.isAutoSnapshot,
    required this.sheetCount,
    required this.cellCount,
    required this.byteSize,
    required Workbook sourceWorkbook,
  }) : _storedWorkbook = _deepCloneWorkbook(sourceWorkbook);

  final String id;
  final DateTime timestamp;
  final String label;
  final bool isAutoSnapshot;
  final int sheetCount;
  final int cellCount;
  final int byteSize;

  /// Private master clone preserved inside the snapshot.
  final Workbook _storedWorkbook;

  /// Produces a fresh deep clone of the workbook ready for [WorkbookState.loadWorkbook].
  Workbook createRestoredWorkbook() {
    return _deepCloneWorkbook(_storedWorkbook);
  }

  /// Creates a [WorkbookSnapshot] by inspecting and deep-cloning [workbook].
  factory WorkbookSnapshot.fromWorkbook(
    Workbook workbook, {
    String? label,
    bool isAutoSnapshot = false,
  }) {
    final now = DateTime.now();
    var cells = 0;
    var rawChars = 0;

    for (final sheet in workbook.sheets) {
      cells += sheet.populatedCellCount;
      for (final cell in sheet.populatedCells) {
        rawChars +=
            cell.rawInput.length + 16; // approximate per-cell memory overhead
      }
    }

    final formattedDate =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
    final resolvedLabel = label?.trim().isNotEmpty == true
        ? label!.trim()
        : (isAutoSnapshot
              ? 'Auto-Recovery ($formattedDate)'
              : 'Manual Snapshot ($formattedDate)');

    return WorkbookSnapshot(
      id: 'snap_${now.microsecondsSinceEpoch}',
      timestamp: now,
      label: resolvedLabel,
      isAutoSnapshot: isAutoSnapshot,
      sheetCount: workbook.sheetCount,
      cellCount: cells,
      byteSize: rawChars + (workbook.sheetCount * 128),
      sourceWorkbook: workbook,
    );
  }

  /// Deep clones a [Workbook] ensuring independent copies of all sheets, cells, styles, and ranges.
  static Workbook _deepCloneWorkbook(Workbook src) {
    final clonedSheets = <Worksheet>[];

    for (final sheet in src.sheets) {
      final clonedSheet = Worksheet(id: sheet.id, name: sheet.name);

      // Clone cells
      for (final cell in sheet.populatedCells) {
        clonedSheet.setCell(
          Cell(
            coordinate: cell.coordinate,
            rawInput: cell.rawInput,
            computedValue: cell.computedValue,
            style: cell.style,
          ),
        );
      }

      // Clone merged ranges
      for (final range in sheet.mergedRanges) {
        clonedSheet.addMergedRange(range);
      }

      // Clone custom dimensions
      for (final col in sheet.customColumnWidths.entries) {
        clonedSheet.setColumnWidth(col.key, col.value);
      }
      for (final row in sheet.customRowHeights.entries) {
        clonedSheet.setRowHeight(row.key, row.value);
      }

      clonedSheets.add(clonedSheet);
    }

    final clonedWorkbook = Workbook(
      id: src.id,
      title: src.title,
      calculationMode: src.calculationMode,
      initialSheets: clonedSheets,
    );

    if (src.activeSheetIndex < clonedWorkbook.sheetCount) {
      clonedWorkbook.activeSheetIndex = src.activeSheetIndex;
    }

    for (final def in src.definedNames) {
      clonedWorkbook.setDefinedName(def);
    }

    return clonedWorkbook;
  }

  /// Calculates diff summary between an active [current] workbook and this snapshot.
  VersionDiffSummary computeDiff(Workbook current) {
    var added = 0;
    var modified = 0;
    var removed = 0;
    var currentCells = 0;

    for (final currSheet in current.sheets) {
      currentCells += currSheet.populatedCellCount;
      final snapSheet = _storedWorkbook.sheets
          .where((s) => s.name.toLowerCase() == currSheet.name.toLowerCase())
          .firstOrNull;

      if (snapSheet == null) {
        // All cells in this sheet are newly added compared to snapshot
        added += currSheet.populatedCellCount;
        continue;
      }

      final visited = <CellCoordinate>{};

      for (final cell in currSheet.populatedCells) {
        visited.add(cell.coordinate);
        final oldCell = snapSheet.getCell(cell.coordinate);
        if (oldCell == null) {
          added++;
        } else if (oldCell.rawInput != cell.rawInput) {
          modified++;
        }
      }

      for (final oldCell in snapSheet.populatedCells) {
        if (!visited.contains(oldCell.coordinate)) {
          removed++;
        }
      }
    }

    // Check sheets that existed in snapshot but were deleted in current
    for (final snapSheet in _storedWorkbook.sheets) {
      final exists = current.sheets.any(
        (s) => s.name.toLowerCase() == snapSheet.name.toLowerCase(),
      );
      if (!exists) {
        removed += snapSheet.populatedCellCount;
      }
    }

    return VersionDiffSummary(
      currentCells: currentCells,
      snapshotCells: cellCount,
      addedCells: added,
      modifiedCells: modified,
      removedCells: removed,
      sheetDifference: current.sheetCount - sheetCount,
    );
  }
}
