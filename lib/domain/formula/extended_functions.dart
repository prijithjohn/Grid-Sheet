import 'dart:math' as math;

import '../cell/cell_value.dart';
import 'ast.dart';
import 'context.dart';
import 'evaluator.dart';

class ExtendedFormulaFunctions {
  const ExtendedFormulaFunctions._();

  static CellValue evaluate(
    String name,
    List<FormulaNode> args,
    FormulaEvaluator evaluator,
    EvaluationContext context,
  ) {
    switch (name) {
      case 'ROUNDUP':
      case 'ROUNDDOWN':
      case 'INT':
      case 'MOD':
      case 'POWER':
      case 'SQRT':
      case 'EXP':
      case 'LN':
      case 'LOG':
      case 'LOG10':
      case 'SIN':
      case 'COS':
      case 'TAN':
      case 'ASIN':
      case 'ACOS':
      case 'ATAN':
      case 'DEGREES':
      case 'RADIANS':
        return _unaryOrNumeric(name, args, evaluator, context);
      case 'PRODUCT':
        return _aggregate(args, evaluator, context, product: true);
      case 'SUMPRODUCT':
        return _sumProduct(args, evaluator, context);
      case 'CEILING':
      case 'FLOOR':
        return _ceilingOrFloor(name, args, evaluator, context);
      case 'RAND':
        return args.isEmpty
            ? NumberCellValue(math.Random().nextDouble())
            : const ErrorCellValue(CellError.value);
      case 'RANDBETWEEN':
        return _randomBetween(args, evaluator, context);
      case 'PI':
        return args.isEmpty
            ? const NumberCellValue(math.pi)
            : const ErrorCellValue(CellError.value);
      case 'IFERROR':
      case 'IFNA':
        return _ifError(name, args, evaluator, context);
      case 'XOR':
        return _xor(args, evaluator, context);
      case 'TRUE':
        return args.isEmpty
            ? const BooleanCellValue(true)
            : const ErrorCellValue(CellError.value);
      case 'FALSE':
        return args.isEmpty
            ? const BooleanCellValue(false)
            : const ErrorCellValue(CellError.value);
      case 'CONCAT':
      case 'CONCATENATE':
        return _concat(args, evaluator, context);
      case 'LEFT':
      case 'RIGHT':
      case 'MID':
      case 'LEN':
      case 'TRIM':
      case 'UPPER':
      case 'LOWER':
      case 'PROPER':
      case 'FIND':
      case 'SEARCH':
      case 'SUBSTITUTE':
      case 'REPLACE':
      case 'TEXT':
      case 'VALUE':
      case 'EXACT':
      case 'TEXTJOIN':
        return _textFunction(name, args, evaluator, context);
      default:
        return const ErrorCellValue(CellError.name);
    }
  }

  static CellValue _concat(
    List<FormulaNode> args,
    FormulaEvaluator evaluator,
    EvaluationContext context,
  ) {
    if (args.isEmpty) return const ErrorCellValue(CellError.value);
    final result = StringBuffer();
    for (final argument in args) {
      for (final value in _values(argument, evaluator, context)) {
        if (value is ErrorCellValue) return value;
        result.write(_toText(value));
      }
    }
    return TextCellValue(result.toString());
  }

  static CellValue _textFunction(
    String name,
    List<FormulaNode> args,
    FormulaEvaluator evaluator,
    EvaluationContext context,
  ) {
    final expected = switch (name) {
      'LEN' || 'TRIM' || 'UPPER' || 'LOWER' || 'PROPER' || 'VALUE' => 1,
      'LEFT' || 'RIGHT' => null,
      'MID' => 3,
      'EXACT' => 2,
      'REPLACE' => 4,
      'SUBSTITUTE' => null,
      'TEXT' => 2,
      'TEXTJOIN' => null,
      _ => null,
    };
    if (args.isEmpty ||
        (expected != null && args.length != expected) ||
        (name == 'MID' && args.length != 3) ||
        ((name == 'LEFT' || name == 'RIGHT') && args.length > 2) ||
        (name == 'SUBSTITUTE' && (args.length < 3 || args.length > 4)) ||
        (name == 'REPLACE' && args.length != 4) ||
        ((name == 'FIND' || name == 'SEARCH') &&
            (args.length < 2 || args.length > 3)) ||
        (name == 'TEXTJOIN' && args.length < 3)) {
      return const ErrorCellValue(CellError.value);
    }

    if (name == 'TEXTJOIN') {
      return _textJoin(args, evaluator, context);
    }
    if (name == 'EXACT') {
      final left = _text(args[0], evaluator, context);
      if (left is ErrorCellValue) return left;
      final right = _text(args[1], evaluator, context);
      if (right is ErrorCellValue) return right;
      return BooleanCellValue(
        (left as TextCellValue).text == (right as TextCellValue).text,
      );
    }

    final value = _text(args[0], evaluator, context);
    if (value is ErrorCellValue) return value;
    final text = (value as TextCellValue).text;
    switch (name) {
      case 'LEN':
        return NumberCellValue(text.runes.length);
      case 'TRIM':
        return TextCellValue(text.trim().replaceAll(RegExp(r' +'), ' '));
      case 'UPPER':
        return TextCellValue(text.toUpperCase());
      case 'LOWER':
        return TextCellValue(text.toLowerCase());
      case 'PROPER':
        return TextCellValue(_proper(text));
      case 'LEFT':
      case 'RIGHT':
        final count = args.length == 1
            ? 1
            : _integer(args[1], evaluator, context);
        if (count is ErrorCellValue) return count;
        final runes = text.runes.toList(growable: false);
        final length = (count as int).clamp(0, runes.length);
        final selected = name == 'LEFT'
            ? runes.take(length)
            : runes.skip(runes.length - length);
        return TextCellValue(String.fromCharCodes(selected));
      case 'MID':
        final start = _integer(args[1], evaluator, context);
        if (start is ErrorCellValue) return start;
        final count = _integer(args[2], evaluator, context);
        if (count is ErrorCellValue) return count;
        if ((start as int) < 1 || (count as int) < 0) {
          return const ErrorCellValue(CellError.value);
        }
        final startIndex = start;
        final charCount = count;
        final runes = text.runes.toList(growable: false);
        final offset = (startIndex - 1).clamp(0, runes.length);
        return TextCellValue(
          String.fromCharCodes(runes.skip(offset).take(charCount)),
        );
      case 'FIND':
      case 'SEARCH':
        return _findText(name, args, evaluator, context);
      case 'SUBSTITUTE':
        return _substitute(args, evaluator, context);
      case 'REPLACE':
        return _replace(args, evaluator, context, text);
      case 'TEXT':
        return _formatText(text, args[1], evaluator, context);
      case 'VALUE':
        final parsed = num.tryParse(text.trim());
        return parsed == null
            ? const ErrorCellValue(CellError.value)
            : NumberCellValue(parsed);
      default:
        return const ErrorCellValue(CellError.name);
    }
  }

  static CellValue _textJoin(
    List<FormulaNode> args,
    FormulaEvaluator evaluator,
    EvaluationContext context,
  ) {
    final delimiter = _text(args[0], evaluator, context);
    if (delimiter is ErrorCellValue) return delimiter;
    final ignoreEmpty = evaluator.evaluate(args[1], context);
    if (ignoreEmpty is ErrorCellValue) return ignoreEmpty;
    final ignore = evaluator.coerceToBoolean(ignoreEmpty);
    if (ignore == null) return const ErrorCellValue(CellError.value);
    final parts = <String>[];
    for (final arg in args.skip(2)) {
      for (final value in _values(arg, evaluator, context)) {
        if (value is ErrorCellValue) return value;
        final part = _toText(value);
        if (!ignore || part.isNotEmpty) parts.add(part);
      }
    }
    return TextCellValue(parts.join((delimiter as TextCellValue).text));
  }

  static CellValue _findText(
    String name,
    List<FormulaNode> args,
    FormulaEvaluator evaluator,
    EvaluationContext context,
  ) {
    final search = _text(args[0], evaluator, context);
    if (search is ErrorCellValue) return search;
    final within = _text(args[1], evaluator, context);
    if (within is ErrorCellValue) return within;
    final start = args.length == 3 ? _integer(args[2], evaluator, context) : 1;
    if (start is ErrorCellValue) return start;
    if ((start as int) < 1) return const ErrorCellValue(CellError.value);

    final needle = (search as TextCellValue).text.runes.toList();
    final haystack = (within as TextCellValue).text.runes.toList();
    final first = start - 1;
    if (first > haystack.length) return const ErrorCellValue(CellError.value);
    if (needle.isEmpty) return NumberCellValue(start);
    for (var index = first; index + needle.length <= haystack.length; index++) {
      var matches = true;
      for (var offset = 0; offset < needle.length; offset++) {
        final left = String.fromCharCode(needle[offset]);
        final right = String.fromCharCode(haystack[index + offset]);
        if (name == 'FIND'
            ? left != right
            : left.toLowerCase() != right.toLowerCase()) {
          matches = false;
          break;
        }
      }
      if (matches) return NumberCellValue(index + 1);
    }
    return const ErrorCellValue(CellError.value);
  }

  static CellValue _substitute(
    List<FormulaNode> args,
    FormulaEvaluator evaluator,
    EvaluationContext context,
  ) {
    final source = _text(args[0], evaluator, context);
    if (source is ErrorCellValue) return source;
    final oldText = _text(args[1], evaluator, context);
    if (oldText is ErrorCellValue) return oldText;
    final newText = _text(args[2], evaluator, context);
    if (newText is ErrorCellValue) return newText;
    final input = (source as TextCellValue).text;
    final old = (oldText as TextCellValue).text;
    final replacement = (newText as TextCellValue).text;
    if (old.isEmpty) return source;
    if (args.length == 3) {
      return TextCellValue(input.replaceAll(old, replacement));
    }
    final instance = _integer(args[3], evaluator, context);
    if (instance is ErrorCellValue) return instance;
    if ((instance as int) < 1) return const ErrorCellValue(CellError.value);
    var found = 0;
    var offset = 0;
    while (true) {
      final index = input.indexOf(old, offset);
      if (index < 0) return source;
      found++;
      if (found == instance) {
        return TextCellValue(
          input.replaceRange(index, index + old.length, replacement),
        );
      }
      offset = index + old.length;
    }
  }

  static CellValue _replace(
    List<FormulaNode> args,
    FormulaEvaluator evaluator,
    EvaluationContext context,
    String input,
  ) {
    final start = _integer(args[1], evaluator, context);
    if (start is ErrorCellValue) return start;
    final count = _integer(args[2], evaluator, context);
    if (count is ErrorCellValue) return count;
    if ((start as int) < 1 || (count as int) < 0) {
      return const ErrorCellValue(CellError.value);
    }
    final startIndex = start;
    final charCount = count;
    final replacement = _text(args[3], evaluator, context);
    if (replacement is ErrorCellValue) return replacement;
    final runes = input.runes.toList();
    final offset = (startIndex - 1).clamp(0, runes.length);
    final end = (offset + charCount).clamp(offset, runes.length);
    return TextCellValue(
      '${String.fromCharCodes(runes.take(offset))}'
      '${(replacement as TextCellValue).text}'
      '${String.fromCharCodes(runes.skip(end))}',
    );
  }

  static CellValue _formatText(
    String valueText,
    FormulaNode formatNode,
    FormulaEvaluator evaluator,
    EvaluationContext context,
  ) {
    final value = num.tryParse(valueText.trim());
    if (value == null) return const ErrorCellValue(CellError.value);
    final format = _text(formatNode, evaluator, context);
    if (format is ErrorCellValue) return format;
    final pattern = (format as TextCellValue).text;
    final percent = pattern.contains('%');
    final scaled = percent ? value * 100 : value;
    final decimals = pattern.split('.').length > 1
        ? pattern.split('.').last.replaceAll(RegExp(r'[^0#].*$'), '').length
        : 0;
    var output = scaled.toStringAsFixed(decimals.clamp(0, 15));
    if (pattern.contains(',')) output = _groupThousands(output);
    if (percent) output += '%';
    final currency = RegExp(r'[\$€£]').firstMatch(pattern)?.group(0);
    if (currency != null) output = '$currency$output';
    return TextCellValue(output);
  }

  static String _groupThousands(String value) {
    final parts = value.split('.');
    final whole = parts.first;
    final sign = whole.startsWith('-') ? '-' : '';
    final digits = sign.isEmpty ? whole : whole.substring(1);
    final grouped = digits.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    return '$sign$grouped${parts.length == 1 ? '' : '.${parts[1]}'}';
  }

  static String _proper(String value) {
    var capitalize = true;
    final result = StringBuffer();
    for (final rune in value.runes) {
      final char = String.fromCharCode(rune);
      final isWord =
          char.toLowerCase() != char.toUpperCase() ||
          int.tryParse(char) != null;
      result.write(capitalize ? char.toUpperCase() : char.toLowerCase());
      capitalize = !isWord;
    }
    return result.toString();
  }

  static CellValue _text(
    FormulaNode node,
    FormulaEvaluator evaluator,
    EvaluationContext context,
  ) {
    final value = evaluator.evaluate(node, context);
    if (value is ErrorCellValue) return value;
    return TextCellValue(_toText(value));
  }

  static String _toText(CellValue value) => switch (value) {
    TextCellValue(:final text) => text,
    NumberCellValue(:final value) => value.toString(),
    BooleanCellValue(:final value) => value ? 'TRUE' : 'FALSE',
    DateTimeCellValue(:final dateTime) => dateTime.toIso8601String(),
    ErrorCellValue(:final error) => error.code,
    EmptyCellValue() => '',
  };

  static Object _integer(
    FormulaNode node,
    FormulaEvaluator evaluator,
    EvaluationContext context,
  ) {
    final number = _number(node, evaluator, context);
    if (number is ErrorCellValue) return number;
    final value = (number as NumberCellValue).value;
    if (!value.isFinite || value < -2147483648 || value > 2147483647) {
      return const ErrorCellValue(CellError.num);
    }
    return value.toInt();
  }

  static CellValue _unaryOrNumeric(
    String name,
    List<FormulaNode> args,
    FormulaEvaluator evaluator,
    EvaluationContext context,
  ) {
    final expected = switch (name) {
      'MOD' || 'POWER' || 'LOG' => 2,
      'ROUNDUP' || 'ROUNDDOWN' => null,
      _ => 1,
    };
    if (args.isEmpty ||
        args.length > (name == 'ROUNDUP' || name == 'ROUNDDOWN' ? 2 : 2) ||
        (expected != null && args.length != expected)) {
      return const ErrorCellValue(CellError.value);
    }

    final input = _number(args[0], evaluator, context);
    if (input is ErrorCellValue) return input;
    final value = (input as NumberCellValue).value.toDouble();
    final second = args.length == 2
        ? _number(args[1], evaluator, context)
        : const NumberCellValue(0);
    if (second is ErrorCellValue) return second;
    final parameter = (second as NumberCellValue).value.toDouble();

    switch (name) {
      case 'ROUNDUP':
        return _roundByDigits(value, parameter, awayFromZero: true);
      case 'ROUNDDOWN':
        return _roundByDigits(value, parameter, awayFromZero: false);
      case 'INT':
        return NumberCellValue(value.floor());
      case 'MOD':
        if (parameter == 0) return const ErrorCellValue(CellError.divZero);
        return NumberCellValue(value - (value / parameter).floor() * parameter);
      case 'POWER':
        return _finiteMathResult(math.pow(value, parameter));
      case 'SQRT':
        return value < 0
            ? const ErrorCellValue(CellError.num)
            : NumberCellValue(math.sqrt(value));
      case 'EXP':
        return _finiteMathResult(math.exp(value));
      case 'LN':
        return value <= 0
            ? const ErrorCellValue(CellError.num)
            : NumberCellValue(math.log(value));
      case 'LOG':
        if (value <= 0 || parameter <= 0 || parameter == 1) {
          return const ErrorCellValue(CellError.num);
        }
        return NumberCellValue(math.log(value) / math.log(parameter));
      case 'LOG10':
        return value <= 0
            ? const ErrorCellValue(CellError.num)
            : NumberCellValue(math.log(value) / math.ln10);
      case 'SIN':
        return NumberCellValue(math.sin(value));
      case 'COS':
        return NumberCellValue(math.cos(value));
      case 'TAN':
        return _finiteMathResult(math.tan(value));
      case 'ASIN':
        return value < -1 || value > 1
            ? const ErrorCellValue(CellError.num)
            : NumberCellValue(math.asin(value));
      case 'ACOS':
        return value < -1 || value > 1
            ? const ErrorCellValue(CellError.num)
            : NumberCellValue(math.acos(value));
      case 'ATAN':
        return NumberCellValue(math.atan(value));
      case 'DEGREES':
        return NumberCellValue(value * 180 / math.pi);
      case 'RADIANS':
        return NumberCellValue(value * math.pi / 180);
      default:
        return const ErrorCellValue(CellError.name);
    }
  }

  static CellValue _aggregate(
    List<FormulaNode> args,
    FormulaEvaluator evaluator,
    EvaluationContext context, {
    required bool product,
  }) {
    if (args.isEmpty) return const ErrorCellValue(CellError.value);
    var result = product ? 1.0 : 0.0;
    for (final argument in args) {
      for (final value in _values(argument, evaluator, context)) {
        if (value is ErrorCellValue) return value;
        if (value is NumberCellValue) {
          result = product ? result * value.value : result + value.value;
        } else if (argument is! RangeReferenceNode &&
            argument is! CellReferenceNode &&
            value is TextCellValue) {
          final parsed = num.tryParse(value.text.trim());
          if (parsed == null) return const ErrorCellValue(CellError.value);
          result = product ? result * parsed : result + parsed;
        }
      }
    }
    return NumberCellValue(result);
  }

  static CellValue _sumProduct(
    List<FormulaNode> args,
    FormulaEvaluator evaluator,
    EvaluationContext context,
  ) {
    if (args.isEmpty) return const ErrorCellValue(CellError.value);
    final arrays = <List<num>>[];
    for (final arg in args) {
      final values = _values(arg, evaluator, context).toList();
      if (values.any((value) => value is ErrorCellValue)) {
        return values.firstWhere((value) => value is ErrorCellValue);
      }
      arrays.add(
        values
            .map((value) {
              if (value is NumberCellValue) return value.value;
              if (value is BooleanCellValue) return value.value ? 1 : 0;
              if (value is EmptyCellValue || value is TextCellValue) return 0;
              return 0;
            })
            .toList(growable: false),
      );
    }
    final size = arrays.first.length;
    if (arrays.any((array) => array.length != size)) {
      return const ErrorCellValue(CellError.value);
    }
    var total = 0.0;
    for (var index = 0; index < size; index++) {
      var product = 1.0;
      for (final array in arrays) {
        product *= array[index];
      }
      total += product;
    }
    return NumberCellValue(total);
  }

  static CellValue _ceilingOrFloor(
    String name,
    List<FormulaNode> args,
    FormulaEvaluator evaluator,
    EvaluationContext context,
  ) {
    if (args.length != 2) return const ErrorCellValue(CellError.value);
    final value = _number(args[0], evaluator, context);
    if (value is ErrorCellValue) return value;
    final significance = _number(args[1], evaluator, context);
    if (significance is ErrorCellValue) return significance;
    final number = (value as NumberCellValue).value.toDouble();
    final multiple = (significance as NumberCellValue).value.toDouble().abs();
    if (multiple == 0) return const NumberCellValue(0);
    final quotient = number / multiple;
    final rounded = name == 'CEILING' ? quotient.ceil() : quotient.floor();
    return NumberCellValue(rounded * multiple);
  }

  static CellValue _randomBetween(
    List<FormulaNode> args,
    FormulaEvaluator evaluator,
    EvaluationContext context,
  ) {
    if (args.length != 2) return const ErrorCellValue(CellError.value);
    final lower = _number(args[0], evaluator, context);
    if (lower is ErrorCellValue) return lower;
    final upper = _number(args[1], evaluator, context);
    if (upper is ErrorCellValue) return upper;
    final min = (lower as NumberCellValue).value.ceil();
    final max = (upper as NumberCellValue).value.floor();
    if (min > max || max - min > 0x7fffffff) {
      return const ErrorCellValue(CellError.num);
    }
    return NumberCellValue(min + math.Random().nextInt(max - min + 1));
  }

  static CellValue _ifError(
    String name,
    List<FormulaNode> args,
    FormulaEvaluator evaluator,
    EvaluationContext context,
  ) {
    if (args.length != 2) return const ErrorCellValue(CellError.value);
    final value = evaluator.evaluate(args.first, context);
    if (value is ErrorCellValue &&
        (name == 'IFERROR' || value.error == CellError.na)) {
      return evaluator.evaluate(args[1], context);
    }
    return value;
  }

  static CellValue _xor(
    List<FormulaNode> args,
    FormulaEvaluator evaluator,
    EvaluationContext context,
  ) {
    if (args.isEmpty) return const ErrorCellValue(CellError.value);
    var trueCount = 0;
    for (final arg in args) {
      for (final value in _values(arg, evaluator, context)) {
        if (value is ErrorCellValue) return value;
        final boolean = evaluator.coerceToBoolean(value);
        if (boolean == null) return const ErrorCellValue(CellError.value);
        if (boolean) trueCount++;
      }
    }
    return BooleanCellValue(trueCount.isOdd);
  }

  static CellValue _roundByDigits(
    double value,
    double rawDigits, {
    required bool awayFromZero,
  }) {
    if (!rawDigits.isFinite || rawDigits.abs() > 308) {
      return const ErrorCellValue(CellError.num);
    }
    final digits = rawDigits.truncate();
    final factor = math.pow(10, digits.abs()).toDouble();
    if (!factor.isFinite || factor == 0) {
      return const ErrorCellValue(CellError.num);
    }
    final scaled = digits >= 0 ? value * factor : value / factor;
    final rounded = awayFromZero
        ? (scaled.isNegative ? scaled.floor() : scaled.ceil())
        : scaled.truncate();
    return NumberCellValue(digits >= 0 ? rounded / factor : rounded * factor);
  }

  static CellValue _number(
    FormulaNode node,
    FormulaEvaluator evaluator,
    EvaluationContext context,
  ) {
    final value = evaluator.evaluate(node, context);
    if (value is ErrorCellValue) return value;
    final number = evaluator.coerceToNumber(value);
    return number == null
        ? const ErrorCellValue(CellError.value)
        : NumberCellValue(number);
  }

  static Iterable<CellValue> _values(
    FormulaNode node,
    FormulaEvaluator evaluator,
    EvaluationContext context,
  ) sync* {
    if (node is RangeReferenceNode) {
      yield* context.getRangeValues(node.range, sheetName: node.sheetName);
    } else if (node is CellReferenceNode) {
      yield context.getCellValue(node.coordinate, sheetName: node.sheetName);
    } else if (node is NameReferenceNode) {
      final workbook = context.workbook;
      final definedName = workbook?.getDefinedName(
        node.name,
        scopeSheetId: context.activeWorksheet.id,
      );
      if (definedName == null) {
        yield const ErrorCellValue(CellError.name);
        return;
      }
      final sheet = definedName.targetSheetId == null
          ? context.activeWorksheet
          : workbook?.getSheetById(definedName.targetSheetId!);
      if (sheet == null) {
        yield const ErrorCellValue(CellError.ref);
        return;
      }
      yield* context.getRangeValues(definedName.range, sheetName: sheet.name);
    } else {
      yield evaluator.evaluate(node, context);
    }
  }

  static CellValue _finiteMathResult(num value) {
    return value.isFinite
        ? NumberCellValue(value)
        : const ErrorCellValue(CellError.num);
  }
}
