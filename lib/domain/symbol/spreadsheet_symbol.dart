/// Represents a selectable Unicode symbol in Grid Sheet.
class SpreadsheetSymbol {
  const SpreadsheetSymbol({
    required this.char,
    required this.name,
    required this.category,
    this.keywords = const [],
  });

  /// The literal character string (e.g. '₹', '±', 'α').
  final String char;

  /// Human-readable title or English description (e.g. 'Indian Rupee').
  final String name;

  /// Category name (e.g. 'Currency', 'Mathematical', 'Arrows', 'Common', 'Greek Letters').
  final String category;

  /// Search keywords and alternate names (e.g. ['inr', 'rupee', 'money']).
  final List<String> keywords;

  /// Formatted hexadecimal Unicode code point representation (e.g. 'U+20B9').
  String get unicodeHex {
    if (char.isEmpty) return '';
    final code = char.runes.first;
    return 'U+${code.toRadixString(16).toUpperCase().padLeft(4, '0')}';
  }

  /// Whether this symbol matches the given [query] string against char, name, category, or keywords.
  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    if (char == q) return true;
    if (name.toLowerCase().contains(q)) return true;
    if (category.toLowerCase().contains(q)) return true;
    if (unicodeHex.toLowerCase().contains(q)) return true;
    for (final kw in keywords) {
      if (kw.toLowerCase().contains(q)) return true;
    }
    return false;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SpreadsheetSymbol &&
          runtimeType == other.runtimeType &&
          char == other.char &&
          name == other.name &&
          category == other.category;

  @override
  int get hashCode => Object.hash(char, name, category);

  @override
  String toString() => '$char ($name, $category, $unicodeHex)';
}
