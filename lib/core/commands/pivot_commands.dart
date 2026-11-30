import '../../domain/domain.dart';
import 'command.dart';

/// Reversible command that generates and inserts a Pivot Table (and optional Pivot Chart).
class CreatePivotTableCommand extends Command {
  CreatePivotTableCommand({
    required this.workbook,
    required this.sourceSheet,
    required this.definition,
    this.createNewSheet = true,
    this.includeChart = false,
    this.chartType = ChartType.column,
    this.targetSheetIndex,
  });

  final Workbook workbook;
  final Worksheet sourceSheet;
  final PivotTableDefinition definition;
  final bool createNewSheet;
  final bool includeChart;
  final ChartType chartType;
  final int? targetSheetIndex;

  Worksheet? _targetSheet;
  bool _createdTargetSheet = false;
  int _targetIndex = -1;
  final Map<CellCoordinate, Cell?> _previousCells = {};
  SheetChart? _createdChart;

  @override
  String get description => 'Create Pivot Table "${definition.name}"';

  @override
  void execute() {
    // 1. Resolve Target Sheet
    if (createNewSheet) {
      if (_targetSheet == null) {
        final baseName = 'Pivot_${sourceSheet.name}';
        var sheetName = baseName;
        var counter = 1;
        while (workbook.sheets.any(
          (s) => s.name.toLowerCase() == sheetName.toLowerCase(),
        )) {
          sheetName = '${baseName}_$counter';
          counter++;
        }

        final newSheet = Worksheet(
          id: '${workbook.id}_pivot_${DateTime.now().microsecondsSinceEpoch}',
          name: sheetName,
        );
        workbook.addSheet(newSheet);
        _targetSheet = newSheet;
        _createdTargetSheet = true;
        _targetIndex = workbook.sheetCount - 1;
      } else {
        if (!workbook.sheets.contains(_targetSheet)) {
          workbook.insertSheet(
            _targetIndex >= 0 ? _targetIndex : workbook.sheetCount,
            _targetSheet!,
          );
        }
      }
    } else {
      _targetSheet =
          targetSheetIndex != null && targetSheetIndex! < workbook.sheetCount
          ? workbook.sheets[targetSheetIndex!]
          : workbook.activeSheet;
      _createdTargetSheet = false;
    }

    final target = _targetSheet!;

    // 2. Compute Pivot Table
    final result = PivotEngine.compute(sourceSheet, definition);

    // 3. Backup previous cells if placing on existing sheet
    if (!_createdTargetSheet) {
      for (var r = 0; r < result.rowCount; r++) {
        for (var c = 0; c < result.colCount; c++) {
          final coord = CellCoordinate(
            definition.startRow + 1 + r,
            definition.startCol + 1 + c,
          );
          _previousCells[coord] = target.getCell(coord);
        }
      }
    }

    // 4. Write Pivot Table into Target Sheet
    PivotEngine.writeToSheet(
      target,
      result,
      startRow: definition.startRow + 1,
      startCol: definition.startCol + 1,
    );

    // 5. Create linked Pivot Chart if requested
    if (includeChart) {
      if (_createdChart == null) {
        final startR = definition.startRow + 1;
        final startC = definition.startCol + 1;
        // The data range to chart: from headers to bottom data row (exclude Grand Total if desired, or include)
        final chartDataRows = result.rows.length > 1
            ? result.rows.length - 1
            : result.rows.length;
        final chartRange = CellRange(
          CellCoordinate(startR, startC),
          CellCoordinate(startR + chartDataRows, startC + result.colCount - 1),
        );

        final chart = SheetChart(
          id: 'pivot_chart_${DateTime.now().microsecondsSinceEpoch}',
          type: chartType,
          sourceRange: chartRange,
          title: 'PivotChart: ${definition.name}',
          hasSeriesHeaders: true,
          hasCategoryLabels: true,
          showLegend: true,
          left: (result.colCount + 3) * 75.0,
          top: 30.0,
          width: 480.0,
          height: 300.0,
        );
        _createdChart = chart;
        target.addChart(chart);
      } else {
        target.addChart(_createdChart!);
      }
    }

    // Switch active sheet to target
    final idx = workbook.sheets.indexOf(target);
    if (idx >= 0) {
      workbook.activeSheetIndex = idx;
    }
  }

  @override
  void undo() {
    if (_targetSheet == null) return;

    if (_createdTargetSheet) {
      workbook.removeSheet(_targetSheet!);
    } else {
      // Restore overwritten cells
      for (final entry in _previousCells.entries) {
        if (entry.value != null) {
          _targetSheet!.setCell(entry.value!);
        } else {
          _targetSheet!.removeCell(entry.key);
        }
      }
      if (_createdChart != null) {
        _targetSheet!.removeChart(_createdChart!.id);
      }
    }
  }
}
