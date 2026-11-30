import '../cell/cell_coordinate.dart';
import '../worksheet/worksheet_model.dart';

/// The inferred transformation rule used by Flash Fill.
sealed class FlashFillRule {
  const FlashFillRule();
  String apply(List<String> sourceValues);
  String get description;
}

/// Extracts a token by delimiter at a specific index, with optional casing.
class TokenDelimiterRule extends FlashFillRule {
  final int sourceColOffset;
  final String delimiter;
  final int tokenIndex; // if negative, from end (e.g. -1 for last)
  final String casing; // 'original', 'upper', 'lower', 'title'

  const TokenDelimiterRule({
    required this.sourceColOffset,
    required this.delimiter,
    required this.tokenIndex,
    this.casing = 'original',
  });

  @override
  String apply(List<String> sourceValues) {
    if (sourceColOffset < 0 || sourceColOffset >= sourceValues.length) {
      return '';
    }
    final source = sourceValues[sourceColOffset];
    final parts = source.split(delimiter);
    if (parts.isEmpty) return '';

    final actualIdx = tokenIndex >= 0 ? tokenIndex : parts.length + tokenIndex;
    if (actualIdx < 0 || actualIdx >= parts.length) return '';

    var token = parts[actualIdx].trim();
    return _applyCasing(token, casing);
  }

  static String _applyCasing(String str, String casing) {
    switch (casing) {
      case 'upper':
        return str.toUpperCase();
      case 'lower':
        return str.toLowerCase();
      case 'title':
        if (str.isEmpty) return str;
        return str[0].toUpperCase() +
            (str.length > 1 ? str.substring(1).toLowerCase() : '');
      default:
        return str;
    }
  }

  @override
  String get description => 'Extract token $tokenIndex by "$delimiter"';
}

/// Combines multiple source columns using a fixed template string (e.g. "{0} {1}" or "{1}, {0}").
class TemplateCombineRule extends FlashFillRule {
  final String template;

  const TemplateCombineRule(this.template);

  @override
  String apply(List<String> sourceValues) {
    var result = template;
    for (int i = 0; i < sourceValues.length; i++) {
      result = result.replaceAll('{$i}', sourceValues[i]);
    }
    return result;
  }

  @override
  String get description => 'Combine using template "$template"';
}

/// Reformats digits into a masked string (e.g. phone numbers "(XXX) XXX-XXXX").
class DigitMaskRule extends FlashFillRule {
  final int sourceColOffset;
  final String mask; // e.g. "(###) ###-####"

  const DigitMaskRule({required this.sourceColOffset, required this.mask});

  @override
  String apply(List<String> sourceValues) {
    if (sourceColOffset < 0 || sourceColOffset >= sourceValues.length) {
      return '';
    }
    final digits = sourceValues[sourceColOffset].replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return '';

    final buffer = StringBuffer();
    int digitIdx = 0;
    for (int i = 0; i < mask.length; i++) {
      if (mask[i] == '#') {
        if (digitIdx < digits.length) {
          buffer.write(digits[digitIdx]);
          digitIdx++;
        } else {
          break;
        }
      } else {
        buffer.write(mask[i]);
      }
    }
    return buffer.toString();
  }

  @override
  String get description => 'Format digits with mask "$mask"';
}

/// Simple whole-value case transformation (uppercase, lowercase, titlecase).
class CaseTransformRule extends FlashFillRule {
  final int sourceColOffset;
  final String casing;

  const CaseTransformRule({
    required this.sourceColOffset,
    required this.casing,
  });

  @override
  String apply(List<String> sourceValues) {
    if (sourceColOffset < 0 || sourceColOffset >= sourceValues.length) {
      return '';
    }
    return TokenDelimiterRule._applyCasing(
      sourceValues[sourceColOffset],
      casing,
    );
  }

  @override
  String get description => 'Transform case ($casing)';
}

/// First letter initial + rest of name / token (e.g. "John Smith" -> "J. Smith").
class InitialAndTokenRule extends FlashFillRule {
  final int sourceColOffset;
  final String delimiter;
  final String separator;

  const InitialAndTokenRule({
    required this.sourceColOffset,
    required this.delimiter,
    required this.separator,
  });

  @override
  String apply(List<String> sourceValues) {
    if (sourceColOffset < 0 || sourceColOffset >= sourceValues.length) {
      return '';
    }
    final parts = sourceValues[sourceColOffset].split(delimiter);
    if (parts.length < 2) return '';
    final initial = parts[0].isNotEmpty ? parts[0][0].toUpperCase() : '';
    final last = parts.last;
    return '$initial$separator$last';
  }

  @override
  String get description => 'Abbreviate initial and combine';
}

/// Result of a Flash Fill pattern inference and generation attempt.
class FlashFillResult {
  final bool success;
  final Map<CellCoordinate, String> generatedValues;
  final FlashFillRule? inferredRule;
  final String message;

  const FlashFillResult({
    required this.success,
    this.generatedValues = const {},
    this.inferredRule,
    required this.message,
  });
}

/// Pure algorithmic heuristic induction engine for Flash Fill.
class FlashFillEngine {
  const FlashFillEngine();

  /// Attempts to infer a pattern from user examples in [targetCol] and fill adjacent target cells.
  FlashFillResult fill({
    required Worksheet worksheet,
    required int targetCol,
    int? startRow,
    int? endRow,
  }) {
    // 1. Identify adjacent source columns in natural left-to-right order
    final candidateSourceCols = <int>[];
    final minCol = (targetCol - 3).clamp(0, targetCol);
    for (int col = minCol; col < targetCol; col++) {
      candidateSourceCols.add(col);
    }
    if (candidateSourceCols.isEmpty && targetCol + 1 < CellCoordinate.maxCols) {
      candidateSourceCols.add(targetCol + 1);
    }

    if (candidateSourceCols.isEmpty) {
      return const FlashFillResult(
        success: false,
        message: 'No adjacent data found to generate Flash Fill pattern.',
      );
    }

    // 2. Discover populated contiguous rows
    int rMin = startRow ?? 0;
    int rMax = endRow ?? worksheet.maxPopulatedRow;

    // Expand search if rows were not provided
    if (startRow == null || endRow == null) {
      for (final sc in candidateSourceCols) {
        final colCells = worksheet.getColumnCells(sc);
        for (final cell in colCells) {
          if (cell.coordinate.row > rMax) rMax = cell.coordinate.row;
        }
      }
    }

    if (rMax < rMin) {
      return const FlashFillResult(
        success: false,
        message: 'No adjacent data found to generate Flash Fill pattern.',
      );
    }

    // 3. Collect examples and target rows
    final exampleInputs = <List<String>>[];
    final exampleOutputs = <String>[];
    final targetRows = <int>[];

    for (int r = rMin; r <= rMax; r++) {
      final targetCell = worksheet.getCell(CellCoordinate(r, targetCol));
      final targetText = targetCell?.displayValue.trim() ?? '';

      final sourceRowValues = candidateSourceCols.map((c) {
        return worksheet.getCell(CellCoordinate(r, c))?.displayValue.trim() ??
            '';
      }).toList();

      final hasAnySource = sourceRowValues.any((s) => s.isNotEmpty);
      if (!hasAnySource) continue;

      if (targetText.isNotEmpty) {
        exampleInputs.add(sourceRowValues);
        exampleOutputs.add(targetText);
      } else {
        targetRows.add(r);
      }
    }

    if (exampleInputs.isEmpty) {
      return const FlashFillResult(
        success: false,
        message: 'We looked at all the data next to your selection and didn\'t see a pattern for filling in values for you.',
      );
    }

    if (targetRows.isEmpty) {
      return const FlashFillResult(
        success: false,
        message: 'No empty cells found in the column to fill.',
      );
    }

    // 4. Infer Rule
    final rule = _inferRule(exampleInputs, exampleOutputs);
    if (rule == null) {
      return const FlashFillResult(
        success: false,
        message: 'We looked at all the data next to your selection and didn\'t see a pattern for filling in values for you.',
      );
    }

    // 5. Generate outputs for target rows
    final generated = <CellCoordinate, String>{};
    for (final r in targetRows) {
      final sourceRowValues = candidateSourceCols.map((c) {
        return worksheet.getCell(CellCoordinate(r, c))?.displayValue.trim() ??
            '';
      }).toList();

      final val = rule.apply(sourceRowValues);
      if (val.isNotEmpty) {
        generated[CellCoordinate(r, targetCol)] = val;
      }
    }

    if (generated.isEmpty) {
      return const FlashFillResult(
        success: false,
        message: 'Could not generate values from the inferred pattern.',
      );
    }

    return FlashFillResult(
      success: true,
      generatedValues: generated,
      inferredRule: rule,
      message: 'Flash Fill applied: ${rule.description}',
    );
  }

  FlashFillRule? _inferRule(List<List<String>> inputs, List<String> outputs) {
    assert(inputs.isNotEmpty && inputs.length == outputs.length);

    // Candidate delimiters to probe
    final delimiters = [' ', ',', '@', '.', '-', '_', '/', ':', '|'];
    final casings = ['original', 'upper', 'lower', 'title'];

    // --- HEURISTIC 1: Delimiter Token Splitting ---
    for (int colOffset = 0; colOffset < inputs[0].length; colOffset++) {
      for (final delim in delimiters) {
        // Try index 0, -1 (last), 1, 2, -2
        for (final idx in [0, -1, 1, 2, -2]) {
          for (final casing in casings) {
            final rule = TokenDelimiterRule(
              sourceColOffset: colOffset,
              delimiter: delim,
              tokenIndex: idx,
              casing: casing,
            );

            bool matchesAll = true;
            for (int i = 0; i < inputs.length; i++) {
              if (rule.apply(inputs[i]) != outputs[i]) {
                matchesAll = false;
                break;
              }
            }

            if (matchesAll) return rule;
          }
        }
      }
    }

    // --- HEURISTIC 2: Case Transformation on full value ---
    for (int colOffset = 0; colOffset < inputs[0].length; colOffset++) {
      for (final casing in ['upper', 'lower', 'title']) {
        final rule = CaseTransformRule(
          sourceColOffset: colOffset,
          casing: casing,
        );
        bool matchesAll = true;
        for (int i = 0; i < inputs.length; i++) {
          if (rule.apply(inputs[i]) != outputs[i]) {
            matchesAll = false;
            break;
          }
        }
        if (matchesAll) return rule;
      }
    }

    // --- HEURISTIC 3: Multi-Column Concatenation / Template Induction ---
    final firstIn = inputs[0];
    final firstOut = outputs[0];

    // Check common concatenations if multiple columns exist
    if (firstIn.length >= 2) {
      final candidateTemplates = <String>[
        '{0} {1}',
        '{1}, {0}',
        '{0}.{1}',
        '{0}_{1}',
        '{0}-{1}',
        '{0}{1}',
        '{1} {0}',
      ];

      // Dynamic template induction from output
      var induced = firstOut;
      for (int i = 0; i < firstIn.length; i++) {
        if (firstIn[i].isNotEmpty && induced.contains(firstIn[i])) {
          induced = induced.replaceAll(firstIn[i], '{$i}');
        }
      }
      if (induced != firstOut && !candidateTemplates.contains(induced)) {
        candidateTemplates.insert(0, induced);
      }

      for (final tpl in candidateTemplates) {
        final rule = TemplateCombineRule(tpl);
        bool matchesAll = true;
        for (int i = 0; i < inputs.length; i++) {
          if (rule.apply(inputs[i]) != outputs[i]) {
            matchesAll = false;
            break;
          }
        }
        if (matchesAll) return rule;
      }
    }

    // --- HEURISTIC 4: Initial + Last Name ---
    for (int colOffset = 0; colOffset < inputs[0].length; colOffset++) {
      for (final sep in ['. ', ' ', '']) {
        final rule = InitialAndTokenRule(
          sourceColOffset: colOffset,
          delimiter: ' ',
          separator: sep,
        );
        bool matchesAll = true;
        for (int i = 0; i < inputs.length; i++) {
          if (rule.apply(inputs[i]) != outputs[i]) {
            matchesAll = false;
            break;
          }
        }
        if (matchesAll) return rule;
      }
    }

    // --- HEURISTIC 5: Phone Number / Digit Masking ---
    for (int colOffset = 0; colOffset < inputs[0].length; colOffset++) {
      final candidateMasks = [
        '(###) ###-####',
        '###-###-####',
        '###.###.####',
        '### ### ####',
      ];
      for (final mask in candidateMasks) {
        final rule = DigitMaskRule(sourceColOffset: colOffset, mask: mask);
        bool matchesAll = true;
        for (int i = 0; i < inputs.length; i++) {
          if (rule.apply(inputs[i]) != outputs[i]) {
            matchesAll = false;
            break;
          }
        }
        if (matchesAll) return rule;
      }
    }

    return null;
  }
}
