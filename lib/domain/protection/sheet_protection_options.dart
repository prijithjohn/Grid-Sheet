/// Fine-grained permission options for worksheet protection matching Microsoft Excel.
class SheetProtectionOptions {
  final bool selectLockedCells;
  final bool selectUnlockedCells;
  final bool formatCells;
  final bool formatColumns;
  final bool formatRows;
  final bool insertColumns;
  final bool insertRows;
  final bool deleteColumns;
  final bool deleteRows;
  final bool sort;
  final bool useAutoFilter;

  const SheetProtectionOptions({
    this.selectLockedCells = true,
    this.selectUnlockedCells = true,
    this.formatCells = false,
    this.formatColumns = false,
    this.formatRows = false,
    this.insertColumns = false,
    this.insertRows = false,
    this.deleteColumns = false,
    this.deleteRows = false,
    this.sort = false,
    this.useAutoFilter = false,
  });

  SheetProtectionOptions copyWith({
    bool? selectLockedCells,
    bool? selectUnlockedCells,
    bool? formatCells,
    bool? formatColumns,
    bool? formatRows,
    bool? insertColumns,
    bool? insertRows,
    bool? deleteColumns,
    bool? deleteRows,
    bool? sort,
    bool? useAutoFilter,
  }) {
    return SheetProtectionOptions(
      selectLockedCells: selectLockedCells ?? this.selectLockedCells,
      selectUnlockedCells: selectUnlockedCells ?? this.selectUnlockedCells,
      formatCells: formatCells ?? this.formatCells,
      formatColumns: formatColumns ?? this.formatColumns,
      formatRows: formatRows ?? this.formatRows,
      insertColumns: insertColumns ?? this.insertColumns,
      insertRows: insertRows ?? this.insertRows,
      deleteColumns: deleteColumns ?? this.deleteColumns,
      deleteRows: deleteRows ?? this.deleteRows,
      sort: sort ?? this.sort,
      useAutoFilter: useAutoFilter ?? this.useAutoFilter,
    );
  }
}
