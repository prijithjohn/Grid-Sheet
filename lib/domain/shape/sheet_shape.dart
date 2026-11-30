import 'dart:math' as math;

/// Supported shape types in Grid Sheet.
///
/// Only these five shapes are supported in this phase.
enum ShapeType {
  rectangle,
  roundedRectangle,
  ellipse,
  line,
  arrow;

  String get displayName {
    switch (this) {
      case ShapeType.rectangle:
        return 'Rectangle';
      case ShapeType.roundedRectangle:
        return 'Rounded Rectangle';
      case ShapeType.ellipse:
        return 'Ellipse';
      case ShapeType.line:
        return 'Line';
      case ShapeType.arrow:
        return 'Arrow';
    }
  }

  static ShapeType fromString(String? value) {
    switch (value) {
      case 'roundedRectangle':
        return ShapeType.roundedRectangle;
      case 'ellipse':
        return ShapeType.ellipse;
      case 'line':
        return ShapeType.line;
      case 'arrow':
        return ShapeType.arrow;
      case 'rectangle':
      default:
        return ShapeType.rectangle;
    }
  }
}

/// Represents a persistent vector shape inserted on a worksheet canvas.
class SheetShape {
  const SheetShape({
    required this.id,
    required this.type,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    this.startX,
    this.startY,
    this.endX,
    this.endY,
    this.fillColor = 0xFFD6E4FF,
    this.borderColor = 0xFF1B365D,
    this.borderWidth = 2.0,
    this.cornerRadius = 8.0,
    this.rotation = 0.0,
  });

  /// Unique identifier for this shape.
  final String id;

  /// The shape geometry type.
  final ShapeType type;

  /// Horizontal position on the worksheet canvas in points/pixels.
  final double left;

  /// Vertical position on the worksheet canvas in points/pixels.
  final double top;

  /// Bounding box width on the worksheet canvas in points/pixels.
  final double width;

  /// Bounding box height on the worksheet canvas in points/pixels.
  final double height;

  /// Start X coordinate for line/arrow (worksheet canvas coordinate).
  final double? startX;

  /// Start Y coordinate for line/arrow (worksheet canvas coordinate).
  final double? startY;

  /// End X coordinate for line/arrow (worksheet canvas coordinate).
  final double? endX;

  /// End Y coordinate for line/arrow (worksheet canvas coordinate).
  final double? endY;

  /// 32-bit ARGB fill color integer, or `null` for transparent/no-fill.
  final int? fillColor;

  /// 32-bit ARGB border or line stroke color integer.
  final int borderColor;

  /// Border or line stroke thickness in points/pixels.
  final double borderWidth;

  /// Corner radius in points/pixels (applicable to [ShapeType.roundedRectangle]).
  final double cornerRadius;

  /// Optional rotation angle in radians (default 0.0).
  final double rotation;

  /// Whether this shape is a directional line or arrow.
  bool get isLineOrArrow => type == ShapeType.line || type == ShapeType.arrow;

  /// Whether this shape has a non-null fill color and supports filling.
  bool get hasFill => !isLineOrArrow && fillColor != null;

  /// Minimum allowable width or height for bounding boxes.
  static const double minDimension = 10.0;

  /// Creates a [SheetShape] from drag points on the canvas.
  factory SheetShape.fromDrag({
    required String id,
    required ShapeType type,
    required double x1,
    required double y1,
    required double x2,
    required double y2,
    int? fillColor = 0xFFD6E4FF,
    int borderColor = 0xFF1B365D,
    double borderWidth = 2.0,
    double cornerRadius = 8.0,
  }) {
    if (type == ShapeType.line || type == ShapeType.arrow) {
      final left = math.min(x1, x2);
      final top = math.min(y1, y2);
      final width = math.max((x2 - x1).abs(), minDimension);
      final height = math.max((y2 - y1).abs(), minDimension);

      return SheetShape(
        id: id,
        type: type,
        left: left,
        top: top,
        width: width,
        height: height,
        startX: x1,
        startY: y1,
        endX: x2,
        endY: y2,
        fillColor: null, // lines/arrows have no fill
        borderColor: borderColor,
        borderWidth: borderWidth,
        cornerRadius: cornerRadius,
      );
    } else {
      final left = math.min(x1, x2);
      final top = math.min(y1, y2);
      final width = math.max((x2 - x1).abs(), minDimension);
      final height = math.max((y2 - y1).abs(), minDimension);

      return SheetShape(
        id: id,
        type: type,
        left: left,
        top: top,
        width: width,
        height: height,
        fillColor: fillColor,
        borderColor: borderColor,
        borderWidth: borderWidth,
        cornerRadius: cornerRadius,
      );
    }
  }

  SheetShape copyWith({
    String? id,
    ShapeType? type,
    double? left,
    double? top,
    double? width,
    double? height,
    double? startX,
    double? startY,
    double? endX,
    double? endY,
    int? fillColor,
    bool clearFillColor = false,
    int? borderColor,
    double? borderWidth,
    double? cornerRadius,
    double? rotation,
  }) {
    return SheetShape(
      id: id ?? this.id,
      type: type ?? this.type,
      left: left ?? this.left,
      top: top ?? this.top,
      width: width != null ? math.max(minDimension, width) : this.width,
      height: height != null ? math.max(minDimension, height) : this.height,
      startX: startX ?? this.startX,
      startY: startY ?? this.startY,
      endX: endX ?? this.endX,
      endY: endY ?? this.endY,
      fillColor: clearFillColor ? null : (fillColor ?? this.fillColor),
      borderColor: borderColor ?? this.borderColor,
      borderWidth: borderWidth ?? this.borderWidth,
      cornerRadius: cornerRadius ?? this.cornerRadius,
      rotation: rotation ?? this.rotation,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'left': left,
      'top': top,
      'width': width,
      'height': height,
      if (startX != null) 'startX': startX,
      if (startY != null) 'startY': startY,
      if (endX != null) 'endX': endX,
      if (endY != null) 'endY': endY,
      'fillColor': fillColor,
      'borderColor': borderColor,
      'borderWidth': borderWidth,
      'cornerRadius': cornerRadius,
      'rotation': rotation,
    };
  }

  factory SheetShape.fromJson(Map<String, dynamic> json) {
    return SheetShape(
      id:
          json['id'] as String? ??
          'shape_${DateTime.now().microsecondsSinceEpoch}',
      type: ShapeType.fromString(json['type'] as String?),
      left: (json['left'] as num?)?.toDouble() ?? 20.0,
      top: (json['top'] as num?)?.toDouble() ?? 20.0,
      width: math.max(
        minDimension,
        (json['width'] as num?)?.toDouble() ?? 120.0,
      ),
      height: math.max(
        minDimension,
        (json['height'] as num?)?.toDouble() ?? 80.0,
      ),
      startX: (json['startX'] as num?)?.toDouble(),
      startY: (json['startY'] as num?)?.toDouble(),
      endX: (json['endX'] as num?)?.toDouble(),
      endY: (json['endY'] as num?)?.toDouble(),
      fillColor: json['fillColor'] as int?,
      borderColor: (json['borderColor'] as num?)?.toInt() ?? 0xFF1B365D,
      borderWidth: (json['borderWidth'] as num?)?.toDouble() ?? 2.0,
      cornerRadius: (json['cornerRadius'] as num?)?.toDouble() ?? 8.0,
      rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
    );
  }
}
