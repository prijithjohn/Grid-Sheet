import '../cell/cell_range.dart';

enum DefinedNameScope { workbook, worksheet }

class DefinedName {
  const DefinedName({
    required this.name,
    required this.range,
    this.scopeSheetId,
    this.targetSheetId,
    this.description = '',
  });

  final String name;
  final CellRange range;
  final String? scopeSheetId;
  final String? targetSheetId;
  final String description;

  DefinedNameScope get scope => scopeSheetId == null
      ? DefinedNameScope.workbook
      : DefinedNameScope.worksheet;

  String toDisplayReference(String targetSheetName) =>
      "'${targetSheetName.replaceAll("'", "''")}'!${range.a1}";

  Map<String, Object?> toJson() => {
    'name': name,
    'range': range.a1,
    if (scopeSheetId != null) 'scopeSheetId': scopeSheetId,
    if (targetSheetId != null) 'targetSheetId': targetSheetId,
    if (description.isNotEmpty) 'description': description,
  };

  factory DefinedName.fromJson(Map<String, dynamic> json) {
    final name = json['name'];
    final rangeText = json['range'];
    if (name is! String || rangeText is! String) {
      throw const FormatException('Defined name is missing name or range.');
    }
    return DefinedName(
      name: name,
      range: CellRange.fromA1(rangeText),
      scopeSheetId: json['scopeSheetId'] as String?,
      targetSheetId: json['targetSheetId'] as String?,
      description: json['description'] as String? ?? '',
    );
  }
}
