import '../cell/cell_range.dart';

/// Supported fundamental spreadsheet chart types.
enum ChartType {
  column('Column'),
  bar('Bar'),
  line('Line'),
  pie('Pie'),
  area('Area'),
  doughnut('Doughnut'),
  scatter('Scatter'),
  combo('Combo');

  final String displayName;
  const ChartType(this.displayName);

  static ChartType fromString(String value) {
    return ChartType.values.firstWhere(
      (t) => t.name.toLowerCase() == value.toLowerCase(),
      orElse: () => ChartType.column,
    );
  }
}

/// Persistent domain entity representing a chart object attached to a worksheet.
class SheetChart {
  SheetChart({
    required this.id,
    required this.type,
    required this.sourceRange,
    required this.title,
    this.hasSeriesHeaders = true,
    this.hasCategoryLabels = true,
    this.showLegend = true,
    this.left = 120.0,
    this.top = 40.0,
    this.width = 460.0,
    this.height = 280.0,
  });

  /// Unique identifier for this chart.
  final String id;

  /// The visual chart type (Column, Bar, Line, Pie).
  final ChartType type;

  /// Bounding rectangular data range on the worksheet.
  final CellRange sourceRange;

  /// Display title shown on the chart.
  final String title;

  /// Whether the first row of [sourceRange] represents series names.
  final bool hasSeriesHeaders;

  /// Whether the first column of [sourceRange] represents category labels.
  final bool hasCategoryLabels;

  /// Whether to display a series/category legend.
  final bool showLegend;

  /// Pixel x-coordinate relative to the worksheet canvas origin (0,0).
  final double left;

  /// Pixel y-coordinate relative to the worksheet canvas origin (0,0).
  final double top;

  /// Width in logical pixels.
  final double width;

  /// Height in logical pixels.
  final double height;

  SheetChart copyWith({
    String? id,
    ChartType? type,
    CellRange? sourceRange,
    String? title,
    bool? hasSeriesHeaders,
    bool? hasCategoryLabels,
    bool? showLegend,
    double? left,
    double? top,
    double? width,
    double? height,
  }) {
    return SheetChart(
      id: id ?? this.id,
      type: type ?? this.type,
      sourceRange: sourceRange ?? this.sourceRange,
      title: title ?? this.title,
      hasSeriesHeaders: hasSeriesHeaders ?? this.hasSeriesHeaders,
      hasCategoryLabels: hasCategoryLabels ?? this.hasCategoryLabels,
      showLegend: showLegend ?? this.showLegend,
      left: left ?? this.left,
      top: top ?? this.top,
      width: width ?? this.width,
      height: height ?? this.height,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'title': title,
      'range': {
        'topRow': sourceRange.topRow,
        'bottomRow': sourceRange.bottomRow,
        'leftCol': sourceRange.leftCol,
        'rightCol': sourceRange.rightCol,
      },
      'hasSeriesHeaders': hasSeriesHeaders,
      'hasCategoryLabels': hasCategoryLabels,
      'showLegend': showLegend,
      'left': left,
      'top': top,
      'width': width,
      'height': height,
    };
  }

  factory SheetChart.fromJson(Map<String, dynamic> json) {
    final rangeMap = json['range'] as Map<String, dynamic>;
    final range = CellRange.fromBounds(
      topRow: (rangeMap['topRow'] as num).toInt(),
      bottomRow: (rangeMap['bottomRow'] as num).toInt(),
      leftCol: (rangeMap['leftCol'] as num).toInt(),
      rightCol: (rangeMap['rightCol'] as num).toInt(),
    );

    return SheetChart(
      id: json['id'] as String,
      type: ChartType.fromString(json['type'] as String? ?? 'column'),
      title: json['title'] as String? ?? 'Chart',
      sourceRange: range,
      hasSeriesHeaders: json['hasSeriesHeaders'] as bool? ?? true,
      hasCategoryLabels: json['hasCategoryLabels'] as bool? ?? true,
      showLegend: json['showLegend'] as bool? ?? true,
      left: (json['left'] as num?)?.toDouble() ?? 120.0,
      top: (json['top'] as num?)?.toDouble() ?? 40.0,
      width: (json['width'] as num?)?.toDouble() ?? 460.0,
      height: (json['height'] as num?)?.toDouble() ?? 280.0,
    );
  }
}
