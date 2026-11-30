import '../cell/cell_range.dart';

/// The area of a pivot table where a field is placed.
enum PivotFieldArea {
  row('Rows'),
  column('Columns'),
  value('Values'),
  filter('Filters');

  final String displayName;
  const PivotFieldArea(this.displayName);
}

/// The aggregation function applied to value fields in a pivot table.
enum PivotAggregation {
  sum('Sum'),
  count('Count'),
  average('Average'),
  min('Min'),
  max('Max'),
  product('Product');

  final String displayName;
  const PivotAggregation(this.displayName);
}

/// A field within a pivot table configuration.
class PivotField {
  PivotField({
    required this.name,
    required this.sourceColIndex,
    this.area = PivotFieldArea.row,
    this.aggregation = PivotAggregation.sum,
  });

  final String name;
  final int sourceColIndex;
  PivotFieldArea area;
  PivotAggregation aggregation;

  PivotField copyWith({
    String? name,
    int? sourceColIndex,
    PivotFieldArea? area,
    PivotAggregation? aggregation,
  }) {
    return PivotField(
      name: name ?? this.name,
      sourceColIndex: sourceColIndex ?? this.sourceColIndex,
      area: area ?? this.area,
      aggregation: aggregation ?? this.aggregation,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'sourceColIndex': sourceColIndex,
    'area': area.name,
    'aggregation': aggregation.name,
  };

  factory PivotField.fromJson(Map<String, dynamic> json) => PivotField(
    name: json['name'] as String,
    sourceColIndex: json['sourceColIndex'] as int,
    area: PivotFieldArea.values.firstWhere(
      (a) => a.name == json['area'],
      orElse: () => PivotFieldArea.row,
    ),
    aggregation: PivotAggregation.values.firstWhere(
      (a) => a.name == json['aggregation'],
      orElse: () => PivotAggregation.sum,
    ),
  );
}

/// Complete configuration and definition of a pivot table.
class PivotTableDefinition {
  PivotTableDefinition({
    required this.id,
    required this.name,
    required this.sourceSheetId,
    required this.sourceRange,
    required this.fields,
    this.filters = const {},
    this.targetSheetId,
    this.startRow = 0,
    this.startCol = 0,
  });

  final String id;
  final String name;
  final String sourceSheetId;
  final CellRange sourceRange;
  final List<PivotField> fields;
  final Map<String, Set<String>> filters;
  final String? targetSheetId;
  final int startRow;
  final int startCol;

  List<PivotField> get rowFields =>
      fields.where((f) => f.area == PivotFieldArea.row).toList();
  List<PivotField> get colFields =>
      fields.where((f) => f.area == PivotFieldArea.column).toList();
  List<PivotField> get valueFields =>
      fields.where((f) => f.area == PivotFieldArea.value).toList();
  List<PivotField> get filterFields =>
      fields.where((f) => f.area == PivotFieldArea.filter).toList();

  PivotTableDefinition copyWith({
    String? id,
    String? name,
    String? sourceSheetId,
    CellRange? sourceRange,
    List<PivotField>? fields,
    Map<String, Set<String>>? filters,
    String? targetSheetId,
    int? startRow,
    int? startCol,
  }) {
    return PivotTableDefinition(
      id: id ?? this.id,
      name: name ?? this.name,
      sourceSheetId: sourceSheetId ?? this.sourceSheetId,
      sourceRange: sourceRange ?? this.sourceRange,
      fields: fields ?? this.fields.map((f) => f.copyWith()).toList(),
      filters: filters ?? Map.from(this.filters),
      targetSheetId: targetSheetId ?? this.targetSheetId,
      startRow: startRow ?? this.startRow,
      startCol: startCol ?? this.startCol,
    );
  }
}

/// Computed multi-dimensional pivot table aggregation result.
class PivotTableResult {
  const PivotTableResult({
    required this.definition,
    required this.headers,
    required this.rows,
    required this.rowKeys,
    required this.colKeys,
    required this.matrix,
    required this.rowTotals,
    required this.colTotals,
    required this.grandTotal,
    required this.rowCount,
    required this.colCount,
  });

  final PivotTableDefinition definition;
  final List<String> headers;
  final List<List<dynamic>> rows;
  final List<String> rowKeys;
  final List<String> colKeys;
  final Map<String, Map<String, double>> matrix;
  final Map<String, double> rowTotals;
  final Map<String, double> colTotals;
  final double grandTotal;
  final int rowCount;
  final int colCount;
}
