import '../../../domain/domain.dart';
import '../models/find_replace_options.dart';

/// Pure algorithmic engine for finding and calculating replacements in a workbook.
class FindReplaceEngine {
  const FindReplaceEngine();

  /// Converts wildcard or regex pattern into a RegExp, or returns null if invalid.
  static RegExp? buildPattern(FindReplaceOptions options) {
    final query = options.query;
    if (query.isEmpty) return null;

    if (options.useRegex) {
      try {
        final pat = options.matchEntireCell ? '^($query)\$' : query;
        return RegExp(pat, caseSensitive: options.matchCase);
      } catch (_) {
        return null;
      }
    }

    if (options.useWildcards) {
      try {
        final buffer = StringBuffer();
        if (options.matchEntireCell) buffer.write('^');

        int i = 0;
        while (i < query.length) {
          final ch = query[i];
          if (ch == '~' && i + 1 < query.length) {
            final next = query[i + 1];
            if (next == '*' || next == '?' || next == '~') {
              buffer.write(RegExp.escape(next));
              i += 2;
              continue;
            }
          }
          if (ch == '*') {
            buffer.write('.*');
          } else if (ch == '?') {
            buffer.write('.');
          } else {
            buffer.write(RegExp.escape(ch));
          }
          i++;
        }

        if (options.matchEntireCell) buffer.write('\$');
        return RegExp(buffer.toString(), caseSensitive: options.matchCase);
      } catch (_) {
        return null;
      }
    }

    return null;
  }

  /// Scans populated cells according to [options] and returns all matching cell occurrences
  /// in natural reading order (row ascending, column ascending).
  List<FindReplaceMatch> findAll({
    required Workbook workbook,
    required int activeSheetIndex,
    required FindReplaceOptions options,
  }) {
    final query = options.query;
    if (query.isEmpty) return const [];

    final matches = <FindReplaceMatch>[];
    final sheetIndices = <int>[];

    if (options.searchWorkbook) {
      for (int i = 0; i < workbook.sheetCount; i++) {
        sheetIndices.add(i);
      }
    } else {
      if (activeSheetIndex >= 0 && activeSheetIndex < workbook.sheetCount) {
        sheetIndices.add(activeSheetIndex);
      }
    }

    final isPatternSearch = options.useRegex || options.useWildcards;
    final regExp = isPatternSearch ? buildPattern(options) : null;
    if (isPatternSearch && regExp == null) {
      // Invalid pattern / regex - return empty matches safely without error
      return const [];
    }

    final queryLower = options.matchCase ? query : query.toLowerCase();

    for (final sheetIdx in sheetIndices) {
      final sheet = workbook.sheets[sheetIdx];

      // Sort populated cells into standard reading order
      final cells = sheet.populatedCells.toList()
        ..sort((a, b) {
          final rowCmp = a.coordinate.row.compareTo(b.coordinate.row);
          if (rowCmp != 0) return rowCmp;
          return a.coordinate.col.compareTo(b.coordinate.col);
        });

      for (final cell in cells) {
        final isFormula = cell.isFormula;
        final targetText = options.searchFormulas
            ? cell.rawInput
            : cell.displayValue;

        if (targetText.isEmpty) continue;

        bool isMatch = false;
        if (regExp != null) {
          isMatch = regExp.hasMatch(targetText);
        } else {
          final compText = options.matchCase
              ? targetText
              : targetText.toLowerCase();

          if (options.matchEntireCell) {
            isMatch = compText == queryLower;
          } else {
            isMatch = compText.contains(queryLower);
          }
        }

        if (isMatch) {
          matches.add(
            FindReplaceMatch(
              worksheetIndex: sheetIdx,
              worksheetName: sheet.name,
              coordinate: cell.coordinate,
              matchedText: targetText,
              isFormula: isFormula,
            ),
          );
        }
      }
    }

    return matches;
  }

  /// Calculates the new cell text when replacing [query] with [replacement]
  /// in [targetText], respecting [options].
  static String computeReplacement(
    String targetText,
    FindReplaceOptions options,
  ) {
    if (options.matchEntireCell) {
      return options.replacement;
    }

    if (options.useRegex || options.useWildcards) {
      final regExp = buildPattern(options);
      if (regExp != null) {
        return targetText.replaceAll(regExp, options.replacement);
      }
      return targetText;
    }

    if (options.matchCase) {
      return targetText.replaceAll(options.query, options.replacement);
    } else {
      // Case-insensitive substring replacement preserving rest of text
      final pattern = RegExp(
        RegExp.escape(options.query),
        caseSensitive: false,
      );
      return targetText.replaceAll(pattern, options.replacement);
    }
  }
}
