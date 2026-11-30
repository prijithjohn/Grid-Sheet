import 'dart:math' as math;

import '../cell/cell_coordinate.dart';
import '../cell/cell_model.dart';
import '../cell/cell_range.dart';
import '../cell/cell_value.dart';
import '../worksheet/worksheet_model.dart';

/// The condition operator for a conditional formatting rule.
enum ConditionalRuleType {
  greaterThan,
  lessThan,
  equalTo,
  between,
  textContains,
  duplicateValues,
}

/// Visual style applied to a cell when a conditional formatting rule evaluates to true.
class ConditionalStyle {
  final int? fillColor; // ARGB integer (e.g. 0xFFFFC7CE)
  final int? textColor; // ARGB integer (e.g. 0xFF9C0006)
  final bool? isBold;
  final bool? isItalic;

  const ConditionalStyle({
    this.fillColor,
    this.textColor,
    this.isBold,
    this.isItalic,
  });

  /// Preset 1: Light Red Fill with Dark Red Text (Alert / Greater Than / Negative)
  static const lightRed = ConditionalStyle(
    fillColor: 0xFFFFC7CE,
    textColor: 0xFF9C0006,
  );

  /// Preset 2: Light Green Fill with Dark Green Text (Success / Less Than / Positive)
  static const lightGreen = ConditionalStyle(
    fillColor: 0xFFC6EFCE,
    textColor: 0xFF006100,
  );

  /// Preset 3: Light Yellow Fill with Dark Yellow Text (Warning / Equal / Between)
  static const lightYellow = ConditionalStyle(
    fillColor: 0xFFFFEB9C,
    textColor: 0xFF9C6500,
  );

  /// Preset 4: Light Blue Fill with Dark Blue Text (Info / Text Contains)
  static const lightBlue = ConditionalStyle(
    fillColor: 0xFFBDD7EE,
    textColor: 0xFF1F4E78,
  );

  /// Preset 5: Red Text
  static const redText = ConditionalStyle(textColor: 0xFF9C0006, isBold: true);

  Map<String, dynamic> toJson() => {
    if (fillColor != null) 'fillColor': fillColor,
    if (textColor != null) 'textColor': textColor,
    if (isBold != null) 'isBold': isBold,
    if (isItalic != null) 'isItalic': isItalic,
  };

  factory ConditionalStyle.fromJson(Map<String, dynamic> json) =>
      ConditionalStyle(
        fillColor: json['fillColor'] as int?,
        textColor: json['textColor'] as int?,
        isBold: json['isBold'] as bool?,
        isItalic: json['isItalic'] as bool?,
      );
}

/// Represents a single rule that evaluates dynamically on a cell range.
class ConditionalFormatRule {
  final String id;
  final CellRange range;
  final ConditionalRuleType type;
  final String value1;
  final String? value2;
  final ConditionalStyle style;

  ConditionalFormatRule({
    required this.id,
    required this.range,
    required this.type,
    required this.value1,
    this.value2,
    required this.style,
  });

  /// Returns true if [coordinate] falls within this rule's target range.
  bool appliesTo(CellCoordinate coordinate) {
    return coordinate.row >= range.topRow &&
        coordinate.row <= range.bottomRow &&
        coordinate.col >= range.leftCol &&
        coordinate.col <= range.rightCol;
  }

  /// Evaluates this rule for [cell] within [worksheet].
  bool evaluate(Cell cell, Worksheet worksheet) {
    if (!appliesTo(cell.coordinate)) return false;

    // Resolve numeric value from computed value or formatted text
    double? numVal;
    final compVal = cell.computedValue;
    if (compVal is NumberCellValue) {
      numVal = compVal.value.toDouble();
    } else {
      final parsed = double.tryParse(cell.formattedText.trim());
      if (parsed != null) numVal = parsed;
    }

    final targetVal1 = double.tryParse(value1.trim());
    final targetVal2 = value2 != null ? double.tryParse(value2!.trim()) : null;

    switch (type) {
      case ConditionalRuleType.greaterThan:
        if (numVal == null || targetVal1 == null) return false;
        return numVal > targetVal1;

      case ConditionalRuleType.lessThan:
        if (numVal == null || targetVal1 == null) return false;
        return numVal < targetVal1;

      case ConditionalRuleType.equalTo:
        if (numVal != null && targetVal1 != null) {
          return (numVal - targetVal1).abs() < 1e-9;
        }
        return cell.formattedText.trim().toLowerCase() ==
            value1.trim().toLowerCase();

      case ConditionalRuleType.between:
        if (numVal == null || targetVal1 == null || targetVal2 == null) {
          return false;
        }
        final minV = math.min(targetVal1, targetVal2);
        final maxV = math.max(targetVal1, targetVal2);
        return numVal >= minV && numVal <= maxV;

      case ConditionalRuleType.textContains:
        if (value1.isEmpty) return false;
        return cell.formattedText.toLowerCase().contains(
          value1.trim().toLowerCase(),
        );

      case ConditionalRuleType.duplicateValues:
        final targetText = cell.formattedText.trim().toLowerCase();
        if (targetText.isEmpty) return false;
        int count = 0;
        for (int r = range.topRow; r <= range.bottomRow; r++) {
          for (int c = range.leftCol; c <= range.rightCol; c++) {
            final other = worksheet.getCell(CellCoordinate(r, c));
            if (other != null &&
                other.formattedText.trim().toLowerCase() == targetText) {
              count++;
              if (count > 1) return true;
            }
          }
        }
        return false;
    }
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'range': {
      'topRow': range.topRow,
      'leftCol': range.leftCol,
      'bottomRow': range.bottomRow,
      'rightCol': range.rightCol,
    },
    'type': type.name,
    'value1': value1,
    if (value2 != null) 'value2': value2,
    'style': style.toJson(),
  };

  factory ConditionalFormatRule.fromJson(Map<String, dynamic> json) {
    final rMap = json['range'] as Map<String, dynamic>;
    final range = CellRange.fromBounds(
      topRow: rMap['topRow'] as int,
      bottomRow: rMap['bottomRow'] as int,
      leftCol: rMap['leftCol'] as int,
      rightCol: rMap['rightCol'] as int,
    );
    final typeStr = json['type'] as String;
    final type = ConditionalRuleType.values.firstWhere(
      (e) => e.name == typeStr,
      orElse: () => ConditionalRuleType.greaterThan,
    );

    return ConditionalFormatRule(
      id: json['id'] as String,
      range: range,
      type: type,
      value1: json['value1'] as String,
      value2: json['value2'] as String?,
      style: ConditionalStyle.fromJson(json['style'] as Map<String, dynamic>),
    );
  }
}
