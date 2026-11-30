import 'dart:ui' show Color;

import '../cell/cell_coordinate.dart';
import '../cell/cell_range.dart';

/// Represents a colored visual highlight for a cell or range referenced inside an active formula.
class FormulaReferenceHighlight {
  final CellRange range;
  final Color color;
  final int colorIndex;

  const FormulaReferenceHighlight({
    required this.range,
    required this.color,
    required this.colorIndex,
  });

  /// A1-notation representation of this reference.
  String get text => range.a1;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FormulaReferenceHighlight &&
          runtimeType == other.runtimeType &&
          range == other.range &&
          color == other.color &&
          colorIndex == other.colorIndex;

  @override
  int get hashCode => Object.hash(range, color, colorIndex);

  @override
  String toString() =>
      'FormulaReferenceHighlight(${range.a1}, color: $color, index: $colorIndex)';
}

/// Utility for extracting formula cell and range references and assigning them distinct Excel highlight colors.
class FormulaReferenceExtractor {
  /// Authentic Microsoft Excel reference highlight color palette.
  static const List<Color> palette = [
    Color(0xFF2F5597), // 1. Excel Blue
    Color(0xFFC00000), // 2. Excel Red
    Color(0xFF7030A0), // 3. Excel Purple
    Color(0xFF385723), // 4. Excel Dark Green
    Color(0xFFED7D31), // 5. Excel Orange
    Color(0xFF00B0F0), // 6. Excel Cyan
    Color(0xFFD63384), // 7. Excel Magenta
    Color(0xFFB9770E), // 8. Excel Gold
  ];

  static const List<Color> referenceColors = palette;

  static final RegExp _refPattern = RegExp(
    r'(?:\$?([A-Za-z]{1,3})\$?([1-9]\d{0,6}))(?:\s*:\s*\$?([A-Za-z]{1,3})\$?([1-9]\d{0,6}))?',
  );

  /// Extracts all valid cell coordinates and ranges referenced within [formula].
  static List<FormulaReferenceHighlight> extract(String formula) {
    if (!formula.startsWith('=')) return const [];
    final text = formula.substring(1);
    if (text.isEmpty) return const [];

    final highlights = <FormulaReferenceHighlight>[];
    final seenRanges = <String>{};
    int colorIdx = 0;

    for (final match in _refPattern.allMatches(text)) {
      final start = match.start;
      final end = match.end;

      // If preceded by alphanumeric or underscore, it's part of an identifier
      if (start > 0) {
        final prev = text.codeUnitAt(start - 1);
        if (_isAlphaNumericOrUnderscore(prev)) continue;
      }

      // If followed immediately by '(', it's a function call, not a cell reference
      if (end < text.length) {
        final next = text.codeUnitAt(end);
        if (next == 0x28 /* '(' */ ) continue;
        if (_isAlphaNumericOrUnderscore(next)) continue;
      }

      final col1 = match.group(1);
      final row1 = match.group(2);
      final col2 = match.group(3);
      final row2 = match.group(4);

      if (col1 == null || row1 == null) continue;

      try {
        final startCoord = CellCoordinate.fromA1('$col1$row1');
        final endCoord = (col2 != null && row2 != null)
            ? CellCoordinate.fromA1('$col2$row2')
            : startCoord;

        final range = CellRange(startCoord, endCoord);
        final key = range.a1;
        if (seenRanges.contains(key)) continue;
        seenRanges.add(key);

        highlights.add(
          FormulaReferenceHighlight(
            range: range,
            color: palette[colorIdx % palette.length],
            colorIndex: colorIdx,
          ),
        );
        colorIdx++;
      } catch (_) {
        // Skip invalid coordinate bounds (e.g. column > XFD or row > 1048576)
      }
    }

    return highlights;
  }

  static bool _isAlphaNumericOrUnderscore(int codeUnit) {
    return (codeUnit >= 0x30 && codeUnit <= 0x39) || // 0-9
        (codeUnit >= 0x41 && codeUnit <= 0x5A) || // A-Z
        (codeUnit >= 0x61 && codeUnit <= 0x7A) || // a-z
        codeUnit == 0x5F; // _
  }
}
