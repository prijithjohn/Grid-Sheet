/// Categories implemented by the current formula engine.
enum FormulaFunctionCategory {
  logical('Logical'),
  mathAndTrig('Math & Trig'),
  statistical('Statistical'),
  text('Text');

  const FormulaFunctionCategory(this.label);

  final String label;
}

class FormulaFunctionArgument {
  const FormulaFunctionArgument({
    required this.name,
    required this.description,
    this.isOptional = false,
    this.isVariadic = false,
  });

  final String name;
  final String description;
  final bool isOptional;
  final bool isVariadic;
}

class FormulaFunctionMetadata {
  const FormulaFunctionMetadata({
    required this.name,
    required this.category,
    required this.description,
    required this.arguments,
    required this.example,
    required this.exampleArguments,
    this.keywords = const [],
  });

  final String name;
  final FormulaFunctionCategory category;
  final String description;
  final List<FormulaFunctionArgument> arguments;
  final String example;
  final String exampleArguments;
  final List<String> keywords;

  String get syntax {
    final parts = <String>[];
    for (final argument in arguments) {
      final name = argument.isOptional ? '[${argument.name}]' : argument.name;
      parts.add(argument.isVariadic ? '$name, ...' : name);
    }
    return '$name(${parts.join(', ')})';
  }

  String get searchableText => [
    name,
    description,
    category.label,
    ...keywords,
    ...arguments.map((argument) => '${argument.name} ${argument.description}'),
  ].join(' ').toLowerCase();
}

/// Descriptive help for functions that have real handlers in [FunctionRegistry].
class FormulaFunctionCatalog {
  const FormulaFunctionCatalog._();

  static const Set<String> _textFunctions = {
    'CONCAT',
    'CONCATENATE',
    'LEFT',
    'RIGHT',
    'MID',
    'LEN',
    'TRIM',
    'UPPER',
    'LOWER',
    'PROPER',
    'FIND',
    'SEARCH',
    'SUBSTITUTE',
    'REPLACE',
    'TEXT',
    'VALUE',
    'EXACT',
    'TEXTJOIN',
  };

  static const List<FormulaFunctionMetadata> all = [
    FormulaFunctionMetadata(
      name: 'SUM',
      category: FormulaFunctionCategory.mathAndTrig,
      description: 'Adds numbers, cell references, and ranges.',
      arguments: [
        FormulaFunctionArgument(
          name: 'number1',
          description: 'A number, cell reference, or range to add.',
        ),
        FormulaFunctionArgument(
          name: 'number2',
          description: 'Additional numbers or ranges to add.',
          isOptional: true,
          isVariadic: true,
        ),
      ],
      example: '=SUM(A1:A10)',
      exampleArguments: 'A1:A10',
      keywords: ['add', 'total', 'addition'],
    ),
    FormulaFunctionMetadata(
      name: 'AVERAGE',
      category: FormulaFunctionCategory.statistical,
      description: 'Returns the arithmetic mean of numeric values.',
      arguments: [
        FormulaFunctionArgument(
          name: 'number1',
          description: 'A number, cell reference, or range.',
        ),
        FormulaFunctionArgument(
          name: 'number2',
          description: 'Additional numbers or ranges.',
          isOptional: true,
          isVariadic: true,
        ),
      ],
      example: '=AVERAGE(B2:B8)',
      exampleArguments: 'B2:B8',
      keywords: ['mean', 'average value'],
    ),
    FormulaFunctionMetadata(
      name: 'MIN',
      category: FormulaFunctionCategory.statistical,
      description: 'Returns the smallest numeric value.',
      arguments: [
        FormulaFunctionArgument(
          name: 'number1',
          description: 'A number, cell reference, or range.',
        ),
        FormulaFunctionArgument(
          name: 'number2',
          description: 'Additional numbers or ranges.',
          isOptional: true,
          isVariadic: true,
        ),
      ],
      example: '=MIN(A1:A10)',
      exampleArguments: 'A1:A10',
      keywords: ['minimum', 'smallest'],
    ),
    FormulaFunctionMetadata(
      name: 'MAX',
      category: FormulaFunctionCategory.statistical,
      description: 'Returns the largest numeric value.',
      arguments: [
        FormulaFunctionArgument(
          name: 'number1',
          description: 'A number, cell reference, or range.',
        ),
        FormulaFunctionArgument(
          name: 'number2',
          description: 'Additional numbers or ranges.',
          isOptional: true,
          isVariadic: true,
        ),
      ],
      example: '=MAX(A1:A10)',
      exampleArguments: 'A1:A10',
      keywords: ['maximum', 'largest'],
    ),
    FormulaFunctionMetadata(
      name: 'COUNT',
      category: FormulaFunctionCategory.statistical,
      description: 'Counts numeric values in the supplied arguments.',
      arguments: [
        FormulaFunctionArgument(
          name: 'value1',
          description: 'A number, cell reference, or range.',
        ),
        FormulaFunctionArgument(
          name: 'value2',
          description: 'Additional numbers or ranges.',
          isOptional: true,
          isVariadic: true,
        ),
      ],
      example: '=COUNT(A1:A10)',
      exampleArguments: 'A1:A10',
      keywords: ['count numbers', 'numeric count'],
    ),
    FormulaFunctionMetadata(
      name: 'COUNTA',
      category: FormulaFunctionCategory.statistical,
      description: 'Counts non-empty values in the supplied arguments.',
      arguments: [
        FormulaFunctionArgument(
          name: 'value1',
          description: 'A cell reference or range.',
        ),
        FormulaFunctionArgument(
          name: 'value2',
          description: 'Additional values or ranges.',
          isOptional: true,
          isVariadic: true,
        ),
      ],
      example: '=COUNTA(A1:A10)',
      exampleArguments: 'A1:A10',
      keywords: ['count all', 'nonblank', 'non-empty'],
    ),
    FormulaFunctionMetadata(
      name: 'IF',
      category: FormulaFunctionCategory.logical,
      description:
          'Returns one value when a condition is true, another when false.',
      arguments: [
        FormulaFunctionArgument(
          name: 'logical_test',
          description: 'A comparison or logical expression.',
        ),
        FormulaFunctionArgument(
          name: 'value_if_true',
          description: 'The result when the test is true.',
        ),
        FormulaFunctionArgument(
          name: 'value_if_false',
          description: 'The result when the test is false.',
          isOptional: true,
        ),
      ],
      example: '=IF(A1>0,"Positive","Not positive")',
      exampleArguments: 'A1>0,"Positive","Not positive"',
      keywords: ['condition', 'conditional', 'then', 'otherwise'],
    ),
    FormulaFunctionMetadata(
      name: 'ABS',
      category: FormulaFunctionCategory.mathAndTrig,
      description: 'Returns the absolute (non-negative) value of a number.',
      arguments: [
        FormulaFunctionArgument(
          name: 'number',
          description: 'The number whose absolute value is required.',
        ),
      ],
      example: '=ABS(A1)',
      exampleArguments: 'A1',
      keywords: ['absolute value', 'positive'],
    ),
    FormulaFunctionMetadata(
      name: 'ROUND',
      category: FormulaFunctionCategory.mathAndTrig,
      description: 'Rounds a number to the specified number of digits.',
      arguments: [
        FormulaFunctionArgument(
          name: 'number',
          description: 'The number to round.',
        ),
        FormulaFunctionArgument(
          name: 'num_digits',
          description: 'Digits to retain; positive for decimals.',
          isOptional: true,
        ),
      ],
      example: '=ROUND(A1,2)',
      exampleArguments: 'A1,2',
      keywords: ['rounding', 'decimal places'],
    ),
    FormulaFunctionMetadata(
      name: 'NOT',
      category: FormulaFunctionCategory.logical,
      description: 'Reverses a logical value.',
      arguments: [
        FormulaFunctionArgument(
          name: 'logical',
          description: 'A value or expression to reverse.',
        ),
      ],
      example: '=NOT(A1>0)',
      exampleArguments: 'A1>0',
      keywords: ['negate', 'invert', 'boolean'],
    ),
    FormulaFunctionMetadata(
      name: 'AND',
      category: FormulaFunctionCategory.logical,
      description: 'Returns true only when all supplied conditions are true.',
      arguments: [
        FormulaFunctionArgument(
          name: 'logical1',
          description: 'A logical value or expression.',
        ),
        FormulaFunctionArgument(
          name: 'logical2',
          description: 'Additional logical values or expressions.',
          isOptional: true,
          isVariadic: true,
        ),
      ],
      example: '=AND(A1>0,B1<10)',
      exampleArguments: 'A1>0,B1<10',
      keywords: ['all conditions', 'every', 'boolean'],
    ),
    FormulaFunctionMetadata(
      name: 'OR',
      category: FormulaFunctionCategory.logical,
      description: 'Returns true when any supplied condition is true.',
      arguments: [
        FormulaFunctionArgument(
          name: 'logical1',
          description: 'A logical value or expression.',
        ),
        FormulaFunctionArgument(
          name: 'logical2',
          description: 'Additional logical values or expressions.',
          isOptional: true,
          isVariadic: true,
        ),
      ],
      example: '=OR(A1>0,B1<10)',
      exampleArguments: 'A1>0,B1<10',
      keywords: ['any condition', 'one of', 'boolean'],
    ),
    FormulaFunctionMetadata(
      name: 'SUMIF',
      category: FormulaFunctionCategory.mathAndTrig,
      description: 'Adds the cells specified by a given condition or criteria.',
      arguments: [
        FormulaFunctionArgument(
          name: 'range',
          description: 'The range of cells to evaluate.',
        ),
        FormulaFunctionArgument(
          name: 'criteria',
          description: 'The condition that determines which cells to add.',
        ),
        FormulaFunctionArgument(
          name: 'sum_range',
          description: 'The cells to add; if omitted, range is used.',
          isOptional: true,
        ),
      ],
      example: '=SUMIF(A1:A10, ">0", B1:B10)',
      exampleArguments: 'A1:A10, ">0", B1:B10',
      keywords: ['conditional sum', 'criteria', 'filter add'],
    ),
    FormulaFunctionMetadata(
      name: 'SUMIFS',
      category: FormulaFunctionCategory.mathAndTrig,
      description: 'Adds the cells in a range that meet multiple criteria.',
      arguments: [
        FormulaFunctionArgument(
          name: 'sum_range',
          description: 'The range of cells to sum.',
        ),
        FormulaFunctionArgument(
          name: 'criteria_range1',
          description: 'The range to evaluate with criteria1.',
        ),
        FormulaFunctionArgument(
          name: 'criteria1',
          description: 'The condition that determines which cells to sum.',
        ),
        FormulaFunctionArgument(
          name: 'criteria_range2',
          description: 'Additional range to evaluate.',
          isOptional: true,
          isVariadic: true,
        ),
        FormulaFunctionArgument(
          name: 'criteria2',
          description: 'Additional criteria.',
          isOptional: true,
          isVariadic: true,
        ),
      ],
      example: '=SUMIFS(B1:B10, A1:A10, ">0")',
      exampleArguments: 'B1:B10, A1:A10, ">0"',
      keywords: ['multi-criteria sum', 'sumifs'],
    ),
    FormulaFunctionMetadata(
      name: 'VLOOKUP',
      category: FormulaFunctionCategory.statistical,
      description: 'Looks for a value in the leftmost column and returns a value in the same row.',
      arguments: [
        FormulaFunctionArgument(
          name: 'lookup_value',
          description: 'The value to search for in the first column.',
        ),
        FormulaFunctionArgument(
          name: 'table_array',
          description: 'The table range of cells to search.',
        ),
        FormulaFunctionArgument(
          name: 'col_index_num',
          description: 'The 1-based column index of the value to return.',
        ),
        FormulaFunctionArgument(
          name: 'range_lookup',
          description: 'TRUE for approximate match, FALSE for exact match.',
          isOptional: true,
        ),
      ],
      example: '=VLOOKUP(A1, B1:C10, 2, FALSE)',
      exampleArguments: 'A1, B1:C10, 2, FALSE',
      keywords: ['lookup', 'table', 'vertical lookup', 'search'],
    ),
    FormulaFunctionMetadata(
      name: 'IFERROR',
      category: FormulaFunctionCategory.logical,
      description:
          'Returns a fallback value when the expression evaluates to an error.',
      arguments: [
        FormulaFunctionArgument(
          name: 'value',
          description: 'The value or formula to check for an error.',
        ),
        FormulaFunctionArgument(
          name: 'value_if_error',
          description: 'The value to return if an error occurs.',
        ),
      ],
      example: '=IFERROR(A1/B1, 0)',
      exampleArguments: 'A1/B1, 0',
      keywords: ['error handling', 'fallback', 'catch'],
    ),
  ];

  static FormulaFunctionMetadata? byName(String name) {
    final normalized = name.toUpperCase();
    for (final metadata in all) {
      if (metadata.name == normalized) return metadata;
    }
    return null;
  }

  static FormulaFunctionMetadata metadataFor(String name) {
    final normalized = name.toUpperCase();
    final existing = byName(normalized);
    if (existing != null) return existing;

    final noArguments = {'PI', 'RAND', 'TRUE', 'FALSE'};
    final twoRequired = {
      'MOD',
      'POWER',
      'SUMPRODUCT',
      'RANDBETWEEN',
      'IFNA',
      'XOR',
    };
    final optionalSecond = {'ROUNDUP', 'ROUNDDOWN', 'LOG', 'CEILING', 'FLOOR'};
    final args = switch (normalized) {
      _ when noArguments.contains(normalized) =>
        const <FormulaFunctionArgument>[],
      _ when twoRequired.contains(normalized) => const [
        FormulaFunctionArgument(name: 'value1', description: 'First value.'),
        FormulaFunctionArgument(name: 'value2', description: 'Second value.'),
      ],
      'LEFT' || 'RIGHT' => const [
        FormulaFunctionArgument(name: 'text', description: 'The source text.'),
        FormulaFunctionArgument(
          name: 'num_chars',
          description: 'Number of characters to extract.',
          isOptional: true,
        ),
      ],
      'MID' => const [
        FormulaFunctionArgument(name: 'text', description: 'The source text.'),
        FormulaFunctionArgument(
          name: 'start_num',
          description: '1-based start.',
        ),
        FormulaFunctionArgument(
          name: 'num_chars',
          description: 'Character count.',
        ),
      ],
      'LEN' || 'TRIM' || 'UPPER' || 'LOWER' || 'PROPER' || 'VALUE' => const [
        FormulaFunctionArgument(name: 'text', description: 'The text value.'),
      ],
      'FIND' || 'SEARCH' => const [
        FormulaFunctionArgument(
          name: 'find_text',
          description: 'Text to locate.',
        ),
        FormulaFunctionArgument(
          name: 'within_text',
          description: 'Text to search.',
        ),
        FormulaFunctionArgument(
          name: 'start_num',
          description: '1-based search start.',
          isOptional: true,
        ),
      ],
      'SUBSTITUTE' => const [
        FormulaFunctionArgument(name: 'text', description: 'The source text.'),
        FormulaFunctionArgument(
          name: 'old_text',
          description: 'Text to replace.',
        ),
        FormulaFunctionArgument(
          name: 'new_text',
          description: 'Replacement text.',
        ),
        FormulaFunctionArgument(
          name: 'instance_num',
          description: 'Occurrence to replace; omit to replace all.',
          isOptional: true,
        ),
      ],
      'REPLACE' => const [
        FormulaFunctionArgument(
          name: 'old_text',
          description: 'The source text.',
        ),
        FormulaFunctionArgument(
          name: 'start_num',
          description: '1-based start.',
        ),
        FormulaFunctionArgument(
          name: 'num_chars',
          description: 'Character count.',
        ),
        FormulaFunctionArgument(
          name: 'new_text',
          description: 'Replacement text.',
        ),
      ],
      'TEXT' => const [
        FormulaFunctionArgument(
          name: 'value',
          description: 'The numeric value.',
        ),
        FormulaFunctionArgument(
          name: 'format_text',
          description: 'Number format.',
        ),
      ],
      'EXACT' => const [
        FormulaFunctionArgument(
          name: 'text1',
          description: 'First text value.',
        ),
        FormulaFunctionArgument(
          name: 'text2',
          description: 'Second text value.',
        ),
      ],
      'CONCAT' || 'CONCATENATE' => const [
        FormulaFunctionArgument(
          name: 'text1',
          description: 'Text or range to join.',
        ),
        FormulaFunctionArgument(
          name: 'text2',
          description: 'Additional text values or ranges.',
          isOptional: true,
          isVariadic: true,
        ),
      ],
      'TEXTJOIN' => const [
        FormulaFunctionArgument(
          name: 'delimiter',
          description: 'Join delimiter.',
        ),
        FormulaFunctionArgument(
          name: 'ignore_empty',
          description: 'Whether empty values are skipped.',
        ),
        FormulaFunctionArgument(
          name: 'text1',
          description: 'Text values or ranges to join.',
          isVariadic: true,
        ),
      ],
      _ when optionalSecond.contains(normalized) => const [
        FormulaFunctionArgument(
          name: 'number',
          description: 'The input number.',
        ),
        FormulaFunctionArgument(
          name: 'digits',
          description: 'Optional precision or significance.',
          isOptional: true,
        ),
      ],
      'PRODUCT' => const [
        FormulaFunctionArgument(
          name: 'number1',
          description: 'A number or range of numbers.',
        ),
        FormulaFunctionArgument(
          name: 'number2',
          description: 'Additional numbers or ranges.',
          isOptional: true,
          isVariadic: true,
        ),
      ],
      _ => const [
        FormulaFunctionArgument(
          name: 'number',
          description: 'The input number.',
        ),
      ],
    };
    final category = _textFunctions.contains(normalized)
        ? FormulaFunctionCategory.text
        : normalized == 'IFERROR' ||
              normalized == 'IFNA' ||
              normalized == 'XOR' ||
              normalized == 'TRUE' ||
              normalized == 'FALSE'
        ? FormulaFunctionCategory.logical
        : FormulaFunctionCategory.mathAndTrig;
    final description = switch (normalized) {
      'ROUNDUP' => 'Rounds away from zero at the requested precision.',
      'ROUNDDOWN' => 'Rounds toward zero at the requested precision.',
      'INT' => 'Rounds a number down to the nearest integer.',
      'MOD' => 'Returns the remainder after division.',
      'POWER' => 'Raises a number to a power.',
      'SQRT' => 'Returns the positive square root.',
      'PRODUCT' => 'Multiplies the supplied numbers.',
      'SUMPRODUCT' => 'Returns the sum of corresponding array products.',
      'CEILING' => 'Rounds up to a multiple of the significance.',
      'FLOOR' => 'Rounds down to a multiple of the significance.',
      'RAND' => 'Returns a random decimal between zero and one.',
      'RANDBETWEEN' => 'Returns a random integer within the bounds.',
      'PI' => 'Returns the mathematical constant pi.',
      'EXP' => 'Returns e raised to the specified power.',
      'LN' => 'Returns the natural logarithm.',
      'LOG' => 'Returns the logarithm for the specified base.',
      'LOG10' => 'Returns the base-10 logarithm.',
      'SIN' => 'Returns the sine of an angle in radians.',
      'COS' => 'Returns the cosine of an angle in radians.',
      'TAN' => 'Returns the tangent of an angle in radians.',
      'ASIN' => 'Returns the arcsine in radians.',
      'ACOS' => 'Returns the arccosine in radians.',
      'ATAN' => 'Returns the arctangent in radians.',
      'DEGREES' => 'Converts radians to degrees.',
      'RADIANS' => 'Converts degrees to radians.',
      'IFERROR' => 'Returns a fallback value when the first value is an error.',
      'IFNA' => 'Returns a fallback value when the first value is #N/A.',
      'XOR' => 'Returns true when an odd number of conditions are true.',
      'TRUE' => 'Returns the logical value TRUE.',
      'FALSE' => 'Returns the logical value FALSE.',
      'CONCAT' || 'CONCATENATE' => 'Joins text values and ranges.',
      'LEFT' => 'Returns characters from the start of text.',
      'RIGHT' => 'Returns characters from the end of text.',
      'MID' => 'Returns a substring from a 1-based position.',
      'LEN' => 'Returns the character count of text.',
      'TRIM' => 'Removes repeated and surrounding ASCII spaces.',
      'UPPER' => 'Converts text to uppercase.',
      'LOWER' => 'Converts text to lowercase.',
      'PROPER' => 'Capitalizes the first letter of each word.',
      'FIND' => 'Finds text using case-sensitive matching.',
      'SEARCH' => 'Finds text using case-insensitive matching.',
      'SUBSTITUTE' => 'Replaces matching text.',
      'REPLACE' => 'Replaces characters at a 1-based position.',
      'TEXT' => 'Formats a number as text using a common format pattern.',
      'VALUE' => 'Converts numeric text to a number.',
      'EXACT' => 'Compares text values with case sensitivity.',
      'TEXTJOIN' => 'Joins values with a delimiter and empty handling.',
      _ => 'Evaluates the $normalized function.',
    };
    final exampleArguments = switch (normalized) {
      _ when noArguments.contains(normalized) => '',
      _ when twoRequired.contains(normalized) => '1,2',
      _ when optionalSecond.contains(normalized) => '1.234,2',
      'LEFT' || 'RIGHT' => '"Grid",2',
      'MID' => '"Grid",2,2',
      'FIND' || 'SEARCH' => '"ri","Grid"',
      'SUBSTITUTE' => '"Grid","i","o"',
      'REPLACE' => '"Grid",2,2,"o"',
      'TEXT' => '1234.5,"#,##0.00"',
      'EXACT' => '"Grid","grid"',
      'TEXTJOIN' => '", ",TRUE,A1:A3',
      'CONCAT' || 'CONCATENATE' => '"Grid", "Sheet"',
      _
          when {
            'LEN',
            'TRIM',
            'UPPER',
            'LOWER',
            'PROPER',
            'VALUE',
          }.contains(normalized) =>
        '"Grid"',
      _ => '1',
    };

    return FormulaFunctionMetadata(
      name: normalized,
      category: category,
      description: description,
      arguments: args,
      example: '=$normalized($exampleArguments)',
      exampleArguments: exampleArguments,
    );
  }
}
