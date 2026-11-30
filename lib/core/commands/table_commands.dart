import '../../domain/domain.dart';
import 'command.dart';

/// Reversible command that creates a structured [SheetTable] on a worksheet,
/// applying header and alternating stripe styles, configuring filtering,
/// and ensuring no existing cell data is lost or overwritten.
class CreateTableCommand extends Command {
  CreateTableCommand({
    required this.worksheet,
    required this.range,
    this.name,
    this.hasHeaders = true,
    this.headerFillColor = 0xFF2B579A,
    this.headerTextColor = 0xFFFFFFFF,
    this.alternateRowFillColor = 0xFFF2F5F9,
    this.borderColor = 0xFFD9D9D9,
  });

  final Worksheet worksheet;
  final CellRange range;
  final String? name;
  final bool hasHeaders;
  final int headerFillColor;
  final int headerTextColor;
  final int alternateRowFillColor;
  final int borderColor;

  SheetTable? _createdTable;
  final Map<CellCoordinate, Cell?> _previousCells = {};
  final Set<CellCoordinate> _affectedCoordinates = {};
  dynamic _previousFilter;
  final Set<int> _previousHiddenRows = {};
  bool _snapshotCaptured = false;

  SheetTable? get createdTable => _createdTable;

  @override
  String get description => 'Create Table ${_createdTable?.name ?? name ?? ""}';

  @override
  void execute() {
    // 1. Check for overlapping tables
    if (worksheet.hasTableOverlap(range)) {
      throw StateError(
        'Cannot create table: range ${range.a1} overlaps with an existing table.',
      );
    }

    final effectiveColCount = range.colCount;
    final int effectiveTopRow = range.topRow;
    final int effectiveBottomRow = hasHeaders
        ? range.bottomRow
        : range.bottomRow + 1;
    final effectiveRange = CellRange.fromBounds(
      topRow: effectiveTopRow,
      bottomRow: effectiveBottomRow,
      leftCol: range.leftCol,
      rightCol: range.rightCol,
    );

    // Capture snapshot for undo before mutating anything
    if (!_snapshotCaptured) {
      _previousFilter = worksheet.filter;
      _previousHiddenRows.addAll(worksheet.hiddenRows);

      for (var r = effectiveTopRow; r <= effectiveBottomRow; r++) {
        for (var c = range.leftCol; c <= range.rightCol; c++) {
          final coord = CellCoordinate(r, c);
          _previousCells[coord] = worksheet.getCell(coord);
          _affectedCoordinates.add(coord);
        }
      }
      _snapshotCaptured = true;
    }

    final List<String> columnNames;

    if (hasHeaders) {
      // Extract existing top row as headers
      final rawHeaders = <String?>[];
      for (var c = range.leftCol; c <= range.rightCol; c++) {
        final cell = worksheet.getCell(CellCoordinate(range.topRow, c));
        rawHeaders.add(cell?.formattedText);
      }
      columnNames = SheetTable.sanitizeHeaders(rawHeaders, effectiveColCount);

      // Write sanitized headers back so empty/duplicate headers are valid
      for (var i = 0; i < effectiveColCount; i++) {
        final col = range.leftCol + i;
        final coord = CellCoordinate(range.topRow, col);
        final oldCell = worksheet.getCell(coord);
        final headerText = columnNames[i];
        final newCell = (oldCell != null)
            ? oldCell.copyWith(
                rawInput: headerText,
                style: _buildHeaderStyle(oldCell.style),
              )
            : Cell.fromInput(
                coord,
                headerText,
                style: _buildHeaderStyle(CellStyle.defaultStyle),
              );
        worksheet.setCell(newCell);
      }
    } else {
      // Has no headers: shift existing cells down by 1 row so NO data is overwritten
      columnNames = SheetTable.sanitizeHeaders([], effectiveColCount);

      // Shift cells from bottom to top to avoid overwriting within the column
      for (var r = range.bottomRow; r >= range.topRow; r--) {
        for (var c = range.leftCol; c <= range.rightCol; c++) {
          final sourceCoord = CellCoordinate(r, c);
          final targetCoord = CellCoordinate(r + 1, c);
          final cell = worksheet.getCell(sourceCoord);
          if (cell != null) {
            worksheet.setCell(cell.copyWith(coordinate: targetCoord));
          } else {
            worksheet.removeCell(targetCoord);
          }
        }
      }

      // Write generated column headers into topRow
      for (var i = 0; i < effectiveColCount; i++) {
        final col = range.leftCol + i;
        final coord = CellCoordinate(range.topRow, col);
        final headerText = columnNames[i];
        final newCell = Cell.fromInput(
          coord,
          headerText,
          style: _buildHeaderStyle(CellStyle.defaultStyle),
        );
        worksheet.setCell(newCell);
      }
    }

    // Format data rows with alternating stripes & borders
    final dataStart = effectiveTopRow + 1;
    for (var r = dataStart; r <= effectiveBottomRow; r++) {
      final isEvenRow = ((r - dataStart) % 2) == 1; // alternating stripe
      final stripeColor = isEvenRow ? alternateRowFillColor : null;

      for (var c = range.leftCol; c <= range.rightCol; c++) {
        final coord = CellCoordinate(r, c);
        final cell = worksheet.getCellOrEmpty(coord);
        final styledCell = cell.copyWith(
          style: _buildDataStyle(
            cell.style,
            fillColor: stripeColor,
            isBottomRow: r == effectiveBottomRow,
            isLeftCol: c == range.leftCol,
            isRightCol: c == range.rightCol,
          ),
        );
        worksheet.setCell(styledCell);
      }
    }

    // Generate table name
    final tableName = name ?? _generateNextTableName(worksheet);

    final table = SheetTable(
      id: 'table_${DateTime.now().microsecondsSinceEpoch}',
      name: tableName,
      range: effectiveRange,
      hasHeaders: true, // After generation, the table always has a header row
      columnNames: columnNames,
      headerFillColor: headerFillColor,
      headerTextColor: headerTextColor,
      alternateRowFillColor: alternateRowFillColor,
      borderColor: borderColor,
    );

    worksheet.addTable(table);
    _createdTable = table;

    // Automatically configure tabular filter on the table's range
    final filter = WorksheetFilter(range: effectiveRange);
    worksheet.filter = filter;
  }

  @override
  void undo() {
    if (_createdTable != null) {
      worksheet.removeTable(_createdTable!.id);
      _createdTable = null;
    }

    // Restore previous cells
    for (final coord in _affectedCoordinates) {
      final prev = _previousCells[coord];
      if (prev != null) {
        worksheet.setCell(prev);
      } else {
        worksheet.removeCell(coord);
      }
    }

    // Restore filter and hidden rows
    worksheet.filter = _previousFilter;
    worksheet.clearHiddenRows();
    for (final r in _previousHiddenRows) {
      worksheet.setRowHidden(r, true);
    }
  }

  CellStyle _buildHeaderStyle(CellStyle base) {
    const thin = CellBorderSide(style: CellBorderStyle.thin, color: 0xFF1F4E79);
    const bottomMedium = CellBorderSide(
      style: CellBorderStyle.medium,
      color: 0xFF1F4E79,
    );

    return base.copyWith(
      isBold: true,
      textColor: headerTextColor,
      fillColor: headerFillColor,
      horizontalAlignment: CellHorizontalAlignment.center,
      borders: const CellBorders(
        top: thin,
        bottom: bottomMedium,
        left: thin,
        right: thin,
      ),
    );
  }

  CellStyle _buildDataStyle(
    CellStyle base, {
    int? fillColor,
    required bool isBottomRow,
    required bool isLeftCol,
    required bool isRightCol,
  }) {
    final thinBorder = CellBorderSide(
      style: CellBorderStyle.thin,
      color: borderColor,
    );

    final bottomBorder = isBottomRow
        ? CellBorderSide(style: CellBorderStyle.medium, color: headerFillColor)
        : thinBorder;

    return base.copyWith(
      fillColor: fillColor ?? base.fillColor,
      borders: CellBorders(
        top: thinBorder,
        bottom: bottomBorder,
        left: isLeftCol ? thinBorder : thinBorder,
        right: isRightCol ? thinBorder : thinBorder,
      ),
    );
  }

  static String _generateNextTableName(Worksheet worksheet) {
    var count = worksheet.tables.length + 1;
    var name = 'Table$count';
    while (worksheet.getTableByName(name) != null) {
      count++;
      name = 'Table$count';
    }
    return name;
  }
}
