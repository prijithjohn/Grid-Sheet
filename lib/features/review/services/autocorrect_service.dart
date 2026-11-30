/// Manages AutoCorrect replacement rules and text substitution.
class AutoCorrectService {
  AutoCorrectService({this.isEnabled = true, Map<String, String>? initialRules})
    : _rules = Map.of(initialRules ?? _defaultRules);

  /// Whether AutoCorrect is actively enabled.
  bool isEnabled;
  final Map<String, String> _rules;

  /// Default spreadsheet autocorrect substitutions.
  static final Map<String, String> _defaultRules = {
    '(c)': '©',
    '(r)': '®',
    '(tm)': '™',
    '(p)': '§',
    '+-': '±',
    '!=': '≠',
    '<=': '≤',
    '>=': '≥',
    '-->': '→',
    '<--': '←',
    'teh': 'the',
    'adn': 'and',
    'waht': 'what',
    'recieve': 'receive',
    'seperate': 'separate',
    'occured': 'occurred',
    'untill': 'until',
    'accomodate': 'accommodate',
    'definitly': 'definitely',
  };

  /// Unmodifiable view of all active replacement rules.
  Map<String, String> get rules => Map.unmodifiable(_rules);

  /// Adds or updates an AutoCorrect replacement rule.
  void addRule(String replace, String withText) {
    final key = replace.trim();
    final value = withText.trim();
    if (key.isNotEmpty && value.isNotEmpty) {
      _rules[key] = value;
    }
  }

  /// Removes an AutoCorrect replacement rule.
  void removeRule(String replace) {
    _rules.remove(replace.trim());
  }

  /// Resets rules back to factory defaults.
  void resetToDefaults() {
    _rules.clear();
    _rules.addAll(_defaultRules);
  }

  /// Applies autocorrect replacements to [input] unless it is a formula.
  String apply(String input) {
    if (!isEnabled || input.isEmpty || input.startsWith('=')) {
      return input;
    }

    // Exact match substitution
    if (_rules.containsKey(input)) {
      return _rules[input]!;
    }

    String result = input;
    // Word-based and symbol-based substitutions
    for (final entry in _rules.entries) {
      final key = entry.key;
      final val = entry.value;

      // Symbol replacements (e.g. (c), +-, -->)
      if (key.startsWith('(') ||
          key.contains('-') ||
          key.contains('=') ||
          key.contains('+')) {
        if (result.contains(key)) {
          result = result.replaceAll(key, val);
        }
      } else {
        // Whole word replacements (e.g. \bteh\b -> the)
        final wordRegex = RegExp(
          '\\b${RegExp.escape(key)}\\b',
          caseSensitive: false,
        );
        result = result.replaceAllMapped(wordRegex, (m) {
          final matched = m.group(0)!;
          if (matched.length > 1 && matched[0] == matched[0].toUpperCase()) {
            return val[0].toUpperCase() + val.substring(1);
          }
          return val;
        });
      }
    }

    return result;
  }
}
