import 'spreadsheet_symbol.dart';

/// Predefined catalog of spreadsheet symbols organized by categories.
class SymbolCatalog {
  SymbolCatalog._();

  static const String categoryAll = 'All';
  static const String categoryCurrency = 'Currency';
  static const String categoryMathematical = 'Mathematical';
  static const String categoryArrows = 'Arrows';
  static const String categoryCommon = 'Common';
  static const String categoryGreek = 'Greek Letters';

  static const List<String> categories = [
    categoryAll,
    categoryCurrency,
    categoryMathematical,
    categoryArrows,
    categoryCommon,
    categoryGreek,
  ];

  /// The standard collection of spreadsheet symbols.
  static const List<SpreadsheetSymbol> allSymbols = [
    // -------------------------------------------------------------------------
    // Currency
    // -------------------------------------------------------------------------
    SpreadsheetSymbol(
      char: '₹',
      name: 'Indian Rupee',
      category: categoryCurrency,
      keywords: ['rupee', 'inr', 'india', 'currency', 'money'],
    ),
    SpreadsheetSymbol(
      char: r'$',
      name: 'Dollar Sign',
      category: categoryCurrency,
      keywords: ['dollar', 'usd', 'money', 'currency'],
    ),
    SpreadsheetSymbol(
      char: '€',
      name: 'Euro Sign',
      category: categoryCurrency,
      keywords: ['euro', 'eur', 'europe', 'currency', 'money'],
    ),
    SpreadsheetSymbol(
      char: '£',
      name: 'Pound Sign',
      category: categoryCurrency,
      keywords: ['pound', 'gbp', 'sterling', 'britain', 'uk', 'currency'],
    ),
    SpreadsheetSymbol(
      char: '¥',
      name: 'Yen / Yuan Sign',
      category: categoryCurrency,
      keywords: ['yen', 'yuan', 'jpy', 'cny', 'japan', 'china', 'currency'],
    ),
    SpreadsheetSymbol(
      char: '₩',
      name: 'Won Sign',
      category: categoryCurrency,
      keywords: ['won', 'krw', 'korea', 'currency'],
    ),
    SpreadsheetSymbol(
      char: '₽',
      name: 'Ruble Sign',
      category: categoryCurrency,
      keywords: ['ruble', 'rouble', 'rub', 'russia', 'currency'],
    ),

    // -------------------------------------------------------------------------
    // Mathematical
    // -------------------------------------------------------------------------
    SpreadsheetSymbol(
      char: '±',
      name: 'Plus-Minus Sign',
      category: categoryMathematical,
      keywords: ['plus', 'minus', 'plus minus', 'math', 'tolerance'],
    ),
    SpreadsheetSymbol(
      char: '×',
      name: 'Multiplication Sign',
      category: categoryMathematical,
      keywords: ['multiply', 'times', 'x', 'product', 'math'],
    ),
    SpreadsheetSymbol(
      char: '÷',
      name: 'Division Sign',
      category: categoryMathematical,
      keywords: ['divide', 'division', 'ratio', 'math'],
    ),
    SpreadsheetSymbol(
      char: '≠',
      name: 'Not Equal To',
      category: categoryMathematical,
      keywords: ['not equal', 'different', 'inequality', 'math'],
    ),
    SpreadsheetSymbol(
      char: '≤',
      name: 'Less-Than or Equal To',
      category: categoryMathematical,
      keywords: ['less than equal', 'lte', 'smaller equal', 'math'],
    ),
    SpreadsheetSymbol(
      char: '≥',
      name: 'Greater-Than or Equal To',
      category: categoryMathematical,
      keywords: ['greater than equal', 'gte', 'larger equal', 'math'],
    ),
    SpreadsheetSymbol(
      char: '√',
      name: 'Square Root',
      category: categoryMathematical,
      keywords: ['root', 'radical', 'sqrt', 'math'],
    ),
    SpreadsheetSymbol(
      char: '∞',
      name: 'Infinity',
      category: categoryMathematical,
      keywords: ['infinity', 'infinite', 'forever', 'math'],
    ),
    SpreadsheetSymbol(
      char: '≈',
      name: 'Almost Equal To',
      category: categoryMathematical,
      keywords: ['approx', 'approximately', 'similar', 'tilde', 'math'],
    ),
    SpreadsheetSymbol(
      char: '∑',
      name: 'N-Ary Summation',
      category: categoryMathematical,
      keywords: ['sum', 'sigma', 'summation', 'math'],
    ),
    SpreadsheetSymbol(
      char: '°',
      name: 'Degree Sign',
      category: categoryMathematical,
      keywords: ['degree', 'celsius', 'fahrenheit', 'angle', 'temperature'],
    ),
    SpreadsheetSymbol(
      char: '%',
      name: 'Percent Sign',
      category: categoryMathematical,
      keywords: ['percent', 'percentage', 'math', 'ratio'],
    ),

    // -------------------------------------------------------------------------
    // Arrows
    // -------------------------------------------------------------------------
    SpreadsheetSymbol(
      char: '←',
      name: 'Leftwards Arrow',
      category: categoryArrows,
      keywords: ['left', 'back', 'arrow'],
    ),
    SpreadsheetSymbol(
      char: '→',
      name: 'Rightwards Arrow',
      category: categoryArrows,
      keywords: ['right', 'forward', 'next', 'arrow'],
    ),
    SpreadsheetSymbol(
      char: '↑',
      name: 'Upwards Arrow',
      category: categoryArrows,
      keywords: ['up', 'above', 'arrow'],
    ),
    SpreadsheetSymbol(
      char: '↓',
      name: 'Downwards Arrow',
      category: categoryArrows,
      keywords: ['down', 'below', 'arrow'],
    ),
    SpreadsheetSymbol(
      char: '↔',
      name: 'Left Right Arrow',
      category: categoryArrows,
      keywords: ['horizontal', 'bidirectional', 'both sides', 'arrow'],
    ),
    SpreadsheetSymbol(
      char: '⇒',
      name: 'Rightwards Double Arrow',
      category: categoryArrows,
      keywords: ['implies', 'double arrow', 'forward', 'arrow'],
    ),
    SpreadsheetSymbol(
      char: '⇐',
      name: 'Leftwards Double Arrow',
      category: categoryArrows,
      keywords: ['is implied by', 'double arrow', 'back', 'arrow'],
    ),

    // -------------------------------------------------------------------------
    // Common
    // -------------------------------------------------------------------------
    SpreadsheetSymbol(
      char: '©',
      name: 'Copyright Sign',
      category: categoryCommon,
      keywords: ['copyright', 'legal', 'c', 'rights'],
    ),
    SpreadsheetSymbol(
      char: '®',
      name: 'Registered Sign',
      category: categoryCommon,
      keywords: ['registered', 'trademark', 'r', 'legal'],
    ),
    SpreadsheetSymbol(
      char: '™',
      name: 'Trade Mark Sign',
      category: categoryCommon,
      keywords: ['trademark', 'tm', 'brand', 'legal'],
    ),
    SpreadsheetSymbol(
      char: '•',
      name: 'Bullet',
      category: categoryCommon,
      keywords: ['bullet', 'dot', 'point', 'list'],
    ),
    SpreadsheetSymbol(
      char: '✓',
      name: 'Check Mark',
      category: categoryCommon,
      keywords: ['check', 'tick', 'done', 'yes', 'verified', 'correct'],
    ),
    SpreadsheetSymbol(
      char: '✗',
      name: 'Ballot X / Cross Mark',
      category: categoryCommon,
      keywords: ['cross', 'x', 'no', 'wrong', 'cancel', 'failed'],
    ),
    SpreadsheetSymbol(
      char: '★',
      name: 'Black Star',
      category: categoryCommon,
      keywords: ['star', 'favorite', 'rating', 'filled star'],
    ),
    SpreadsheetSymbol(
      char: '☆',
      name: 'White Star',
      category: categoryCommon,
      keywords: ['star', 'unfilled star', 'rating', 'empty star'],
    ),
    SpreadsheetSymbol(
      char: '♥',
      name: 'Black Heart Suit',
      category: categoryCommon,
      keywords: ['heart', 'love', 'favorite', 'like'],
    ),

    // -------------------------------------------------------------------------
    // Greek letters
    // -------------------------------------------------------------------------
    SpreadsheetSymbol(
      char: 'α',
      name: 'Alpha (small)',
      category: categoryGreek,
      keywords: ['alpha', 'greek', 'a'],
    ),
    SpreadsheetSymbol(
      char: 'β',
      name: 'Beta (small)',
      category: categoryGreek,
      keywords: ['beta', 'greek', 'b'],
    ),
    SpreadsheetSymbol(
      char: 'γ',
      name: 'Gamma (small)',
      category: categoryGreek,
      keywords: ['gamma', 'greek', 'g'],
    ),
    SpreadsheetSymbol(
      char: 'δ',
      name: 'Delta (small)',
      category: categoryGreek,
      keywords: ['delta', 'greek', 'd', 'difference'],
    ),
    SpreadsheetSymbol(
      char: 'θ',
      name: 'Theta (small)',
      category: categoryGreek,
      keywords: ['theta', 'greek', 'angle'],
    ),
    SpreadsheetSymbol(
      char: 'λ',
      name: 'Lambda (small)',
      category: categoryGreek,
      keywords: ['lambda', 'greek', 'wavelength'],
    ),
    SpreadsheetSymbol(
      char: 'μ',
      name: 'Mu / Micro Sign',
      category: categoryGreek,
      keywords: ['mu', 'micro', 'greek', 'u'],
    ),
    SpreadsheetSymbol(
      char: 'π',
      name: 'Pi (small)',
      category: categoryGreek,
      keywords: ['pi', 'greek', 'math', 'circle', 'constant', '3.14'],
    ),
    SpreadsheetSymbol(
      char: 'σ',
      name: 'Sigma (small)',
      category: categoryGreek,
      keywords: ['sigma', 'greek', 'stddev', 'deviation'],
    ),
    SpreadsheetSymbol(
      char: 'Ω',
      name: 'Omega (capital)',
      category: categoryGreek,
      keywords: ['omega', 'ohm', 'greek', 'resistance'],
    ),
  ];

  /// Filters symbols by category and/or search query.
  static List<SpreadsheetSymbol> filter({
    String category = categoryAll,
    String query = '',
  }) {
    return allSymbols.where((s) {
      if (category != categoryAll && s.category != category) {
        return false;
      }
      return s.matches(query);
    }).toList();
  }
}
