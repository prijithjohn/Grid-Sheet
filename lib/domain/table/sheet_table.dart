import '../cell/cell_coordinate.dart';
import '../cell/cell_range.dart';

/// Represents a structured table on a worksheet with headers, styles, and filter integration.
class SheetTable {
  SheetTable({
    required this.id,
    required this.name,
    required this.range,
    this.hasHeaders = true,
    List<String>? columnNames,
    this.headerFillColor = 0xFF2B579A, // Excel Classic Navy
    this.headerTextColor = 0xFFFFFFFF,
    this.alternateRowFillColor = 0xFFF2F5F9,
    this.borderColor = 0xFFD9D9D9,
  }) : columnNames = List.unmodifiable(
         columnNames ?? _generateDefaultColumns(range.colCount),
       );

  final String id;
  final String name;
  final CellRange range;
  final bool hasHeaders;
  final List<String> columnNames;
  final int headerFillColor;
  final int headerTextColor;
  final int alternateRowFillColor;
  final int borderColor;

  /// Header row index (0-indexed).
  int get headerRow => range.topRow;

  /// First data row index.
  int get dataStartRow => hasHeaders ? range.topRow + 1 : range.topRow;

  /// Last data row index.
  int get dataEndRow => range.bottomRow;

  /// Range covering data rows only (excluding header).
  CellRange get dataRange => CellRange.fromBounds(
    topRow: dataStartRow,
    bottomRow: dataEndRow,
    leftCol: range.leftCol,
    rightCol: range.rightCol,
  );

  /// Checks if this table overlaps with another [CellRange].
  bool overlaps(CellRange other) => range.intersects(other);

  /// Checks if [coord] is within this table's boundaries.
  bool containsCell(CellCoordinate coord) => range.contains(coord);

  /// Generates default column names like "Column1", "Column2", etc.
  static List<String> _generateDefaultColumns(int count) {
    return List.generate(count, (index) => 'Column${index + 1}');
  }

  /// Sanitizes raw header names by trimming, replacing blanks with "ColumnN",
  /// and disambiguating duplicate names (e.g. ["Sales", "Sales"] -> ["Sales", "Sales2"]).
  static List<String> sanitizeHeaders(List<String?> rawHeaders, int colCount) {
    final result = <String>[];
    final seen = <String, int>{};

    for (var i = 0; i < colCount; i++) {
      var name = (i < rawHeaders.length ? rawHeaders[i]?.trim() : null) ?? '';
      if (name.isEmpty) {
        name = 'Column${i + 1}';
      }

      final lower = name.toLowerCase();
      if (seen.containsKey(lower)) {
        var count = seen[lower]! + 1;
        seen[lower] = count;
        var uniqueName = '$name$count';
        while (seen.containsKey(uniqueName.toLowerCase())) {
          count++;
          uniqueName = '$name$count';
        }
        seen[uniqueName.toLowerCase()] = 1;
        result.add(uniqueName);
      } else {
        seen[lower] = 1;
        result.add(name);
      }
    }

    return result;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'hasHeaders': hasHeaders,
      'topRow': range.topRow,
      'bottomRow': range.bottomRow,
      'leftCol': range.leftCol,
      'rightCol': range.rightCol,
      'columnNames': columnNames,
      'headerFillColor': headerFillColor,
      'headerTextColor': headerTextColor,
      'alternateRowFillColor': alternateRowFillColor,
      'borderColor': borderColor,
    };
  }

  factory SheetTable.fromJson(Map<String, dynamic> json) {
    final top = (json['topRow'] as num).toInt();
    final bot = (json['bottomRow'] as num).toInt();
    final left = (json['leftCol'] as num).toInt();
    final right = (json['rightCol'] as num).toInt();

    final colsRaw = json['columnNames'];
    final columns = colsRaw is List
        ? colsRaw.map((e) => e.toString()).toList()
        : null;

    return SheetTable(
      id:
          json['id'] as String? ??
          'table_${DateTime.now().millisecondsSinceEpoch}',
      name: json['name'] as String? ?? 'Table1',
      hasHeaders: json['hasHeaders'] as bool? ?? true,
      range: CellRange.fromBounds(
        topRow: top,
        bottomRow: bot,
        leftCol: left,
        rightCol: right,
      ),
      columnNames: columns,
      headerFillColor: (json['headerFillColor'] as num?)?.toInt() ?? 0xFF2B579A,
      headerTextColor: (json['headerTextColor'] as num?)?.toInt() ?? 0xFFFFFFFF,
      alternateRowFillColor:
          (json['alternateRowFillColor'] as num?)?.toInt() ?? 0xFFF2F5F9,
      borderColor: (json['borderColor'] as num?)?.toInt() ?? 0xFFD9D9D9,
    );
  }
}
