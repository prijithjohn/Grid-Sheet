import 'dart:math' as math;

/// Represents a single collapsible outline group for rows or columns.
class OutlineGroup {
  OutlineGroup({
    required this.start,
    required this.end,
    this.level = 1,
    this.isCollapsed = false,
  }) : assert(start <= end),
       assert(level >= 1 && level <= 8);

  final int start;
  final int end;
  int level;
  bool isCollapsed;

  int get length => end - start + 1;
  bool contains(int index) => index >= start && index <= end;

  OutlineGroup copyWith({int? start, int? end, int? level, bool? isCollapsed}) {
    return OutlineGroup(
      start: start ?? this.start,
      end: end ?? this.end,
      level: level ?? this.level,
      isCollapsed: isCollapsed ?? this.isCollapsed,
    );
  }

  Map<String, dynamic> toJson() => {
    'start': start,
    'end': end,
    'level': level,
    'isCollapsed': isCollapsed,
  };

  factory OutlineGroup.fromJson(Map<String, dynamic> json) => OutlineGroup(
    start: json['start'] as int,
    end: json['end'] as int,
    level: json['level'] as int? ?? 1,
    isCollapsed: json['isCollapsed'] as bool? ?? false,
  );
}

/// Hierarchical row and column outline state for a worksheet (levels 1 through 8).
class WorksheetOutline {
  WorksheetOutline({
    List<OutlineGroup>? rowGroups,
    List<OutlineGroup>? colGroups,
  }) : rowGroups = rowGroups ?? [],
       colGroups = colGroups ?? [];

  final List<OutlineGroup> rowGroups;
  final List<OutlineGroup> colGroups;

  bool get hasHiddenRows => rowGroups.any((g) => g.isCollapsed);
  bool get hasHiddenCols => colGroups.any((g) => g.isCollapsed);

  int getMaxRowLevel() {
    if (rowGroups.isEmpty) return 0;
    return rowGroups.map((g) => g.level).reduce(math.max);
  }

  int getMaxColLevel() {
    if (colGroups.isEmpty) return 0;
    return colGroups.map((g) => g.level).reduce(math.max);
  }

  bool isRowHidden(int row) {
    for (final group in rowGroups) {
      if (group.isCollapsed && group.contains(row)) {
        return true;
      }
    }
    return false;
  }

  bool isColHidden(int col) {
    for (final group in colGroups) {
      if (group.isCollapsed && group.contains(col)) {
        return true;
      }
    }
    return false;
  }

  void groupRows(int start, int end) {
    _addGroup(rowGroups, start, end);
  }

  void ungroupRows(int start, int end) {
    _removeGroup(rowGroups, start, end);
  }

  void groupCols(int start, int end) {
    _addGroup(colGroups, start, end);
  }

  void ungroupCols(int start, int end) {
    _removeGroup(colGroups, start, end);
  }

  void toggleRowGroup(int index) {
    if (index >= 0 && index < rowGroups.length) {
      rowGroups[index].isCollapsed = !rowGroups[index].isCollapsed;
    }
  }

  void toggleColGroup(int index) {
    if (index >= 0 && index < colGroups.length) {
      colGroups[index].isCollapsed = !colGroups[index].isCollapsed;
    }
  }

  void collapseToRowLevel(int targetLevel) {
    for (final g in rowGroups) {
      g.isCollapsed = g.level >= targetLevel;
    }
  }

  void collapseToColLevel(int targetLevel) {
    for (final g in colGroups) {
      g.isCollapsed = g.level >= targetLevel;
    }
  }

  void clear() {
    rowGroups.clear();
    colGroups.clear();
  }

  void _addGroup(List<OutlineGroup> list, int start, int end) {
    final s = math.min(start, end);
    final e = math.max(start, end);

    var level = 1;
    for (final existing in list) {
      if (existing.contains(s) && existing.contains(e)) {
        level = math.max(level, existing.level + 1);
      }
    }
    if (level > 8) level = 8;

    list.add(OutlineGroup(start: s, end: e, level: level));
  }

  void _removeGroup(List<OutlineGroup> list, int start, int end) {
    final s = math.min(start, end);
    final e = math.max(start, end);

    // Remove the highest-level group matching this range first
    var highestIdx = -1;
    var highestLevel = -1;
    for (var i = 0; i < list.length; i++) {
      final g = list[i];
      if (g.start == s && g.end == e && g.level > highestLevel) {
        highestLevel = g.level;
        highestIdx = i;
      }
    }

    if (highestIdx >= 0) {
      list.removeAt(highestIdx);
    }
  }
}
