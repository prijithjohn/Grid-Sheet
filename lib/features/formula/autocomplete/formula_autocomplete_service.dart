import '../../../domain/formula/function_metadata.dart';
import '../../../domain/formula/functions.dart';
import '../../../domain/formula/lexer.dart';
import '../../../domain/formula/token.dart';

/// Internal frame tracking function calls and grouping parentheses.
class _CallFrame {
  final String? functionName;
  final int openParenPos;
  int? closeParenPos;
  final List<int> commaPositions = [];

  _CallFrame({required this.functionName, required this.openParenPos});
}

/// Context representing the enclosing function call and active argument index.
class FormulaArgumentContext {
  const FormulaArgumentContext({
    required this.metadata,
    required this.activeArgumentIndex,
    required this.functionName,
  });

  final FormulaFunctionMetadata metadata;
  final int activeArgumentIndex;
  final String functionName;
}

/// Pure-logic service for formula autocomplete and argument assistance.
class FormulaAutocompleteService {
  // Cached metadata list — computed once on first access.
  static List<FormulaFunctionMetadata>? _cachedMetadata;

  static List<FormulaFunctionMetadata> get _metadata {
    _cachedMetadata ??= FunctionRegistry.supportedMetadata;
    return _cachedMetadata!;
  }

  /// Returns up to 10 autocomplete suggestions for the given formula text
  /// and cursor position.
  ///
  /// Returns empty if:
  /// - [formulaText] is empty or doesn't start with '='
  /// - No alphabetic prefix is found before [cursorPosition]
  /// - Cursor is inside a quoted string
  List<FormulaFunctionMetadata> getSuggestions(
    String formulaText,
    int cursorPosition,
  ) {
    if (formulaText.isEmpty || !formulaText.startsWith('=')) return [];

    final prefix = getActivePrefix(formulaText, cursorPosition);
    if (prefix.isEmpty) return [];

    // Detect if cursor is inside a quoted string.
    final sub = formulaText.substring(0, cursorPosition);
    if (_isInsideQuotedString(sub)) return [];

    final lowerPrefix = prefix.toLowerCase();
    final filtered = _metadata.where((m) {
      return m.name.toLowerCase().startsWith(lowerPrefix);
    }).toList();

    // Sort: exact match (case-insensitive) first, then alphabetical.
    filtered.sort((a, b) {
      final aExact = a.name.toLowerCase() == lowerPrefix;
      final bExact = b.name.toLowerCase() == lowerPrefix;
      if (aExact && !bExact) return -1;
      if (bExact && !aExact) return 1;
      return a.name.compareTo(b.name);
    });

    return filtered.take(10).toList();
  }

  /// Returns the alphabetic prefix at [cursorPosition] in [formulaText].
  /// Scans left from cursor through [A-Za-z_] characters.
  /// Returns empty string if no prefix found or cursor is inside quotes.
  String getActivePrefix(String formulaText, int cursorPosition) {
    if (formulaText.isEmpty || !formulaText.startsWith('=')) return '';
    if (cursorPosition <= 0 || cursorPosition > formulaText.length) return '';

    final sub = formulaText.substring(0, cursorPosition);
    if (_isInsideQuotedString(sub)) return '';

    // Scan leftward through [A-Za-z_] characters.
    int start = cursorPosition;
    while (start > 0) {
      final ch = formulaText[start - 1];
      if (RegExp(r'[A-Za-z_]').hasMatch(ch)) {
        start--;
      } else {
        break;
      }
    }

    if (start == cursorPosition) return '';
    return formulaText.substring(start, cursorPosition);
  }

  /// Inspects [formulaText] at [cursorPosition] to find the enclosing function
  /// and the active argument index (0-based comma count).
  ///
  /// Uses [FormulaLexer] to tokenize the formula and tracks nested function
  /// calls, grouping parentheses, and argument commas.
  ///
  /// Returns null if the cursor is not inside function parentheses or outside the formula.
  FormulaArgumentContext? getArgumentContext(
    String formulaText,
    int cursorPosition,
  ) {
    if (formulaText.isEmpty || !formulaText.startsWith('=')) return null;
    if (cursorPosition <= 0 || cursorPosition > formulaText.length) return null;

    final tokens = FormulaLexer(formulaText).tokenize();
    // relativeCursor is 0-indexed position within FormulaLexer.source (i.e. excluding '=')
    final relativeCursor = cursorPosition - 1;
    if (relativeCursor <= 0) return null;

    final stack = <_CallFrame>[];
    final allFrames = <_CallFrame>[];
    FormulaToken? prevToken;

    for (final token in tokens) {
      if (token.type == TokenType.openParen) {
        String? fnName;
        if (prevToken != null && prevToken.type == TokenType.identifier) {
          fnName = prevToken.lexeme.toUpperCase();
        }
        final frame = _CallFrame(
          functionName: fnName,
          openParenPos: token.position,
        );
        stack.add(frame);
        allFrames.add(frame);
      } else if (token.type == TokenType.comma) {
        if (stack.isNotEmpty) {
          stack.last.commaPositions.add(token.position);
        }
      } else if (token.type == TokenType.closeParen) {
        if (stack.isNotEmpty) {
          final frame = stack.removeLast();
          frame.closeParenPos = token.position;
        }
      }
      prevToken = token;
    }

    _CallFrame? targetFrame;
    for (final frame in allFrames) {
      if (frame.functionName == null) continue;
      // Cursor must be strictly after the open parenthesis
      if (relativeCursor > frame.openParenPos) {
        // And before or at the closing parenthesis (if closed)
        if (frame.closeParenPos == null ||
            relativeCursor <= frame.closeParenPos! + 1) {
          // Innermost enclosing frame has the greatest openParenPos
          if (targetFrame == null ||
              frame.openParenPos > targetFrame.openParenPos) {
            targetFrame = frame;
          }
        }
      }
    }

    // Fallback: If cursor is at or near the end of a formula that ends with a function call,
    // e.g. `=sum(e2:e5)` or `=sum(e2:e5) ` with trailing space, check if there are no
    // subsequent operator/function tokens after the last closed top-level function.
    if (targetFrame == null && allFrames.isNotEmpty) {
      final fnFrames = allFrames.where((f) => f.functionName != null).toList();
      if (fnFrames.isNotEmpty) {
        final lastFn = fnFrames.last;
        if (lastFn.closeParenPos != null) {
          bool hasTrailingExpression = false;
          for (final token in tokens) {
            if (token.position > lastFn.closeParenPos! &&
                token.type != TokenType.closeParen &&
                token.type != TokenType.eof) {
              hasTrailingExpression = true;
              break;
            }
          }
          if (!hasTrailingExpression && relativeCursor > lastFn.openParenPos) {
            targetFrame = lastFn;
          }
        }
      }
    }

    if (targetFrame == null) return null;

    int commaCount = 0;
    for (final commaPos in targetFrame.commaPositions) {
      if (commaPos < relativeCursor) {
        commaCount++;
      }
    }

    final fnName = targetFrame.functionName!;
    final meta =
        FormulaFunctionCatalog.byName(fnName) ??
        (FunctionRegistry.hasFunction(fnName)
            ? FormulaFunctionCatalog.metadataFor(fnName)
            : null);
    if (meta == null) return null;

    return FormulaArgumentContext(
      metadata: meta,
      activeArgumentIndex: commaCount,
      functionName: meta.name,
    );
  }

  /// Builds the new formula text and cursor offset after inserting [functionName].
  ///
  /// Finds the prefix before [cursorPosition], replaces it with
  /// `functionName()`, and positions cursor inside the parens.
  /// If the text after cursor already begins with '(', it does not duplicate parens.
  ({String newText, int newCursorOffset}) buildInsertionText(
    String formulaText,
    int cursorPosition,
    String functionName,
  ) {
    final prefix = getActivePrefix(formulaText, cursorPosition);
    final prefixStart = cursorPosition - prefix.length;

    final before = formulaText.substring(0, prefixStart);
    final after = formulaText.substring(cursorPosition);

    if (after.startsWith('(')) {
      final newText = '$before$functionName$after';
      final newCursorOffset = prefixStart + functionName.length + 1;
      return (newText: newText, newCursorOffset: newCursorOffset);
    } else {
      final insertion = '$functionName()';
      final newText = '$before$insertion$after';
      final newCursorOffset = prefixStart + functionName.length + 1;
      return (newText: newText, newCursorOffset: newCursorOffset);
    }
  }

  /// Returns true if [text] ends inside an open double-quoted string
  /// (i.e. there's an odd number of unescaped double-quotes).
  bool _isInsideQuotedString(String text) {
    int quoteCount = 0;
    for (int i = 0; i < text.length; i++) {
      if (text[i] == '"') {
        quoteCount++;
      }
    }
    return quoteCount.isOdd;
  }
}
