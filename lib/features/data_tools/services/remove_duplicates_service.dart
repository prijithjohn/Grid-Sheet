import '../../../domain/domain.dart';

class RemoveDuplicatesResult {
  const RemoveDuplicatesResult({
    required this.uniqueRows,
    required this.duplicateCount,
  });

  final List<int> uniqueRows;
  final int duplicateCount;
}

class RemoveDuplicatesService {
  const RemoveDuplicatesService();

  RemoveDuplicatesResult analyze({
    required Worksheet worksheet,
    required CellRange range,
    required Set<int> keyColumns,
    required bool hasHeader,
  }) {
    if (keyColumns.isEmpty ||
        keyColumns.any(
          (column) => column < range.leftCol || column > range.rightCol,
        )) {
      throw ArgumentError.value(keyColumns, 'keyColumns');
    }

    final uniqueRows = <int>[];
    final seen = <String>{};
    var duplicates = 0;
    final firstDataRow = hasHeader ? range.topRow + 1 : range.topRow;
    if (hasHeader) uniqueRows.add(range.topRow);

    for (var row = firstDataRow; row <= range.bottomRow; row++) {
      final values = [
        for (final column in keyColumns.toList()..sort())
          worksheet.getCell(CellCoordinate(row, column)),
      ];
      final isBlankKey = values.every((cell) => cell == null || cell.isEmpty);
      if (isBlankKey) {
        uniqueRows.add(row);
        continue;
      }

      final key = values.map(_keyFor).join('\u001f');
      if (seen.add(key)) {
        uniqueRows.add(row);
      } else {
        duplicates++;
      }
    }
    return RemoveDuplicatesResult(
      uniqueRows: List.unmodifiable(uniqueRows),
      duplicateCount: duplicates,
    );
  }

  String _keyFor(Cell? cell) {
    if (cell == null || cell.isEmpty) return 'blank:';
    final value = cell.computedValue;
    if (value is NumberCellValue) return 'number:${value.value}';
    if (value is BooleanCellValue) return 'boolean:${value.value}';
    if (value is DateTimeCellValue) {
      return 'date:${value.dateTime.toIso8601String()}';
    }
    return 'text:${cell.displayValue.toLowerCase()}';
  }
}
