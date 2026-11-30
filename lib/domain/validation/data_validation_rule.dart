import '../cell/cell_range.dart';

/// Supported types of spreadsheet data validation rules.
enum DataValidationType {
  /// User can only select from or enter items in an allowed list.
  list,

  /// User can only enter integers.
  wholeNumber,

  /// User can enter integers or floating-point decimals.
  decimal,

  /// String length must satisfy the operator and length constraint.
  textLength,

  /// Date value must satisfy the operator constraint (ISO YYYY-MM-DD or standard date format).
  date,
}

/// Comparison operators for numeric, date, and text length validation.
enum DataValidationOperator {
  between,
  notBetween,
  equal,
  notEqual,
  greaterThan,
  greaterOrEqual,
  lessThan,
  lessOrEqual,
}

/// Strictness of the validation failure.
enum DataValidationErrorStyle {
  /// Prevents invalid data from being entered.
  stop,

  /// Warns the user but allows proceeding.
  warning,

  /// Displays informational guidance.
  information,
}

/// Result of evaluating a cell value against a [DataValidationRule].
class ValidationResult {
  final bool isValid;
  final String? errorMessage;

  const ValidationResult._({required this.isValid, this.errorMessage});

  const ValidationResult.valid() : this._(isValid: true);

  const ValidationResult.invalid([String? message])
    : this._(isValid: false, errorMessage: message);
}

/// Represents a data validation constraint applied to a [CellRange] in a worksheet.
class DataValidationRule {
  final String id;
  final CellRange range;
  final DataValidationType type;
  final DataValidationOperator? operator;
  final String? value1;
  final String? value2;
  final List<String> listItems;
  final bool allowBlank;
  final DataValidationErrorStyle errorStyle;
  final String? errorTitle;
  final String? errorMessage;
  final bool isEnabled;

  DataValidationRule({
    String? id,
    required this.range,
    required this.type,
    this.operator = DataValidationOperator.between,
    this.value1,
    this.value2,
    List<String>? listItems,
    this.allowBlank = true,
    this.errorStyle = DataValidationErrorStyle.stop,
    this.errorTitle,
    this.errorMessage,
    this.isEnabled = true,
  }) : id = id ?? DateTime.now().microsecondsSinceEpoch.toString(),
       listItems =
           listItems ??
           (type == DataValidationType.list && value1 != null
               ? value1
                     .split(',')
                     .map((e) => e.trim())
                     .where((e) => e.isNotEmpty)
                     .toList()
               : const []);

  /// Validates [rawInput] against this rule's constraints.
  ValidationResult validate(String rawInput) {
    if (!isEnabled) {
      return const ValidationResult.valid();
    }

    final trimmed = rawInput.trim();

    // Excel convention: empty/blank input is allowed if allowBlank is true
    if (trimmed.isEmpty) {
      return allowBlank
          ? const ValidationResult.valid()
          : const ValidationResult.invalid('This cell cannot be blank.');
    }

    // Formulas are allowed by default
    if (trimmed.startsWith('=')) {
      return const ValidationResult.valid();
    }

    switch (type) {
      case DataValidationType.list:
        return _validateList(trimmed);

      case DataValidationType.wholeNumber:
        return _validateWholeNumber(trimmed);

      case DataValidationType.decimal:
        return _validateDecimal(trimmed);

      case DataValidationType.textLength:
        return _validateTextLength(rawInput);

      case DataValidationType.date:
        return _validateDate(trimmed);
    }
  }

  ValidationResult _validateList(String input) {
    if (listItems.isEmpty) return const ValidationResult.valid();

    final matches = listItems.any(
      (item) => item.toLowerCase() == input.toLowerCase(),
    );

    if (matches) {
      return const ValidationResult.valid();
    }

    final defaultMsg =
        'Value "$input" is not in the allowed list: ${listItems.join(', ')}';
    return ValidationResult.invalid(errorMessage ?? defaultMsg);
  }

  ValidationResult _validateWholeNumber(String input) {
    final intVal = int.tryParse(input);
    if (intVal == null) {
      return ValidationResult.invalid(
        errorMessage ?? 'The value must be an integer (whole number).',
      );
    }

    final v1 = int.tryParse(value1?.trim() ?? '');
    final v2 = int.tryParse(value2?.trim() ?? '');

    final passed = _evaluateComparison<num>(intVal, v1, v2);
    if (!passed) {
      return ValidationResult.invalid(
        errorMessage ?? _buildOperatorErrorMessage('number', v1, v2),
      );
    }

    return const ValidationResult.valid();
  }

  ValidationResult _validateDecimal(String input) {
    final doubleVal = double.tryParse(input);
    if (doubleVal == null) {
      return ValidationResult.invalid(
        errorMessage ?? 'The value must be a valid number.',
      );
    }

    final v1 = double.tryParse(value1?.trim() ?? '');
    final v2 = double.tryParse(value2?.trim() ?? '');

    final passed = _evaluateComparison<num>(doubleVal, v1, v2);
    if (!passed) {
      return ValidationResult.invalid(
        errorMessage ?? _buildOperatorErrorMessage('number', v1, v2),
      );
    }

    return const ValidationResult.valid();
  }

  ValidationResult _validateTextLength(String input) {
    final length = input.length;
    final v1 = int.tryParse(value1?.trim() ?? '');
    final v2 = int.tryParse(value2?.trim() ?? '');

    final passed = _evaluateComparison<num>(length, v1, v2);
    if (!passed) {
      return ValidationResult.invalid(
        errorMessage ?? _buildOperatorErrorMessage('text length', v1, v2),
      );
    }

    return const ValidationResult.valid();
  }

  ValidationResult _validateDate(String input) {
    final dateVal = DateTime.tryParse(input);
    if (dateVal == null) {
      return ValidationResult.invalid(
        errorMessage ?? 'The value must be a valid date format (YYYY-MM-DD).',
      );
    }

    final v1 = value1 != null ? DateTime.tryParse(value1!.trim()) : null;
    final v2 = value2 != null ? DateTime.tryParse(value2!.trim()) : null;

    final passed = _evaluateDateComparison(dateVal, v1, v2);
    if (!passed) {
      return ValidationResult.invalid(
        errorMessage ?? _buildOperatorErrorMessage('date', value1, value2),
      );
    }

    return const ValidationResult.valid();
  }

  bool _evaluateComparison<T extends Comparable<dynamic>>(
    T val,
    T? min,
    T? max,
  ) {
    final op = operator ?? DataValidationOperator.between;
    switch (op) {
      case DataValidationOperator.between:
        if (min == null || max == null) return true;
        return val.compareTo(min) >= 0 && val.compareTo(max) <= 0;

      case DataValidationOperator.notBetween:
        if (min == null || max == null) return true;
        return val.compareTo(min) < 0 || val.compareTo(max) > 0;

      case DataValidationOperator.equal:
        if (min == null) return true;
        return val.compareTo(min) == 0;

      case DataValidationOperator.notEqual:
        if (min == null) return true;
        return val.compareTo(min) != 0;

      case DataValidationOperator.greaterThan:
        if (min == null) return true;
        return val.compareTo(min) > 0;

      case DataValidationOperator.greaterOrEqual:
        if (min == null) return true;
        return val.compareTo(min) >= 0;

      case DataValidationOperator.lessThan:
        if (min == null) return true;
        return val.compareTo(min) < 0;

      case DataValidationOperator.lessOrEqual:
        if (min == null) return true;
        return val.compareTo(min) <= 0;
    }
  }

  bool _evaluateDateComparison(DateTime val, DateTime? min, DateTime? max) {
    final op = operator ?? DataValidationOperator.between;
    switch (op) {
      case DataValidationOperator.between:
        if (min == null || max == null) return true;
        return (val.isAfter(min) || val.isAtSameMomentAs(min)) &&
            (val.isBefore(max) || val.isAtSameMomentAs(max));

      case DataValidationOperator.notBetween:
        if (min == null || max == null) return true;
        return val.isBefore(min) || val.isAfter(max);

      case DataValidationOperator.equal:
        if (min == null) return true;
        return val.year == min.year &&
            val.month == min.month &&
            val.day == min.day;

      case DataValidationOperator.notEqual:
        if (min == null) return true;
        return !(val.year == min.year &&
            val.month == min.month &&
            val.day == min.day);

      case DataValidationOperator.greaterThan:
        if (min == null) return true;
        return val.isAfter(min);

      case DataValidationOperator.greaterOrEqual:
        if (min == null) return true;
        return val.isAfter(min) || val.isAtSameMomentAs(min);

      case DataValidationOperator.lessThan:
        if (min == null) return true;
        return val.isBefore(min);

      case DataValidationOperator.lessOrEqual:
        if (min == null) return true;
        return val.isBefore(min) || val.isAtSameMomentAs(min);
    }
  }

  String _buildOperatorErrorMessage(String category, dynamic v1, dynamic v2) {
    final op = operator ?? DataValidationOperator.between;
    switch (op) {
      case DataValidationOperator.between:
        return 'The $category must be between $v1 and $v2.';
      case DataValidationOperator.notBetween:
        return 'The $category must not be between $v1 and $v2.';
      case DataValidationOperator.equal:
        return 'The $category must equal $v1.';
      case DataValidationOperator.notEqual:
        return 'The $category must not equal $v1.';
      case DataValidationOperator.greaterThan:
        return 'The $category must be greater than $v1.';
      case DataValidationOperator.greaterOrEqual:
        return 'The $category must be greater than or equal to $v1.';
      case DataValidationOperator.lessThan:
        return 'The $category must be less than $v1.';
      case DataValidationOperator.lessOrEqual:
        return 'The $category must be less than or equal to $v1.';
    }
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'range': {
      'topRow': range.topRow,
      'bottomRow': range.bottomRow,
      'leftCol': range.leftCol,
      'rightCol': range.rightCol,
    },
    'type': type.name,
    'operator': operator?.name,
    'value1': value1,
    'value2': value2,
    'listItems': listItems,
    'allowBlank': allowBlank,
    'errorStyle': errorStyle.name,
    'errorTitle': errorTitle,
    'errorMessage': errorMessage,
    'isEnabled': isEnabled,
  };

  factory DataValidationRule.fromJson(Map<String, dynamic> json) {
    final rangeMap = json['range'] as Map<String, dynamic>;
    final top = (rangeMap['topRow'] as num?)?.toInt() ?? 0;
    final bot = (rangeMap['bottomRow'] as num?)?.toInt() ?? 0;
    final left = (rangeMap['leftCol'] as num?)?.toInt() ?? 0;
    final right = (rangeMap['rightCol'] as num?)?.toInt() ?? 0;

    final typeStr = json['type'] as String? ?? 'wholeNumber';
    final type = DataValidationType.values.firstWhere(
      (e) => e.name == typeStr,
      orElse: () => DataValidationType.wholeNumber,
    );

    final opStr = json['operator'] as String?;
    final op = opStr != null
        ? DataValidationOperator.values.firstWhere(
            (e) => e.name == opStr,
            orElse: () => DataValidationOperator.between,
          )
        : null;

    final errStyleStr = json['errorStyle'] as String? ?? 'stop';
    final errStyle = DataValidationErrorStyle.values.firstWhere(
      (e) => e.name == errStyleStr,
      orElse: () => DataValidationErrorStyle.stop,
    );

    final listItems =
        (json['listItems'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        [];

    return DataValidationRule(
      id: json['id'] as String?,
      range: CellRange.fromBounds(
        topRow: top,
        bottomRow: bot,
        leftCol: left,
        rightCol: right,
      ),
      type: type,
      operator: op,
      value1: json['value1'] as String?,
      value2: json['value2'] as String?,
      listItems: listItems,
      allowBlank: json['allowBlank'] as bool? ?? true,
      errorStyle: errStyle,
      errorTitle: json['errorTitle'] as String?,
      errorMessage: json['errorMessage'] as String?,
      isEnabled: json['isEnabled'] as bool? ?? true,
    );
  }
}
