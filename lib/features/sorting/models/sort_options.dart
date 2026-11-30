import '../../../domain/domain.dart';

/// One key in a multi-level sort.
class SortLevel {
  const SortLevel({required this.column, this.ascending = true});

  final int column;
  final bool ascending;
}

/// Configuration options for a range sort operation.
class SortOptions {
  const SortOptions({
    required this.range,
    required this.sortColumn,
    this.ascending = true,
    this.hasHeader = false,
    this.additionalLevels = const [],
  }) : assert(sortColumn >= 0);

  /// The rectangular boundary to sort.
  final CellRange range;

  /// 0-indexed column integer by which to sort rows.
  final int sortColumn;

  /// Whether to sort in ascending (A-Z, 0-9) order vs descending.
  final bool ascending;

  /// If `true`, the first row (`range.topRow`) is treated as a header and excluded from sorting.
  final bool hasHeader;

  /// Tie-breaker keys applied in order after [sortColumn].
  final List<SortLevel> additionalLevels;

  List<SortLevel> get levels => [
    SortLevel(column: sortColumn, ascending: ascending),
    ...additionalLevels,
  ];

  SortOptions copyWith({
    CellRange? range,
    int? sortColumn,
    bool? ascending,
    bool? hasHeader,
    List<SortLevel>? additionalLevels,
  }) {
    return SortOptions(
      range: range ?? this.range,
      sortColumn: sortColumn ?? this.sortColumn,
      ascending: ascending ?? this.ascending,
      hasHeader: hasHeader ?? this.hasHeader,
      additionalLevels: additionalLevels ?? this.additionalLevels,
    );
  }
}
