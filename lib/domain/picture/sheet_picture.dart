import 'dart:convert';
import 'dart:typed_data';

/// Represents a persistent raster image inserted on a worksheet canvas.
class SheetPicture {
  const SheetPicture({
    required this.id,
    required this.bytes,
    this.format = 'png',
    this.name = 'Picture',
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    required this.originalWidth,
    required this.originalHeight,
  });

  /// Unique identifier for this picture.
  final String id;

  /// Raw binary image data.
  final Uint8List bytes;

  /// Image file extension or format (e.g., 'png', 'jpeg', 'webp').
  final String format;

  /// Display name or original filename.
  final String name;

  /// Horizontal position on the worksheet canvas in points/pixels.
  final double left;

  /// Vertical position on the worksheet canvas in points/pixels.
  final double top;

  /// Rendered width on the worksheet canvas in points/pixels.
  final double width;

  /// Rendered height on the worksheet canvas in points/pixels.
  final double height;

  /// Intrinsic natural width of the source image.
  final double originalWidth;

  /// Intrinsic natural height of the source image.
  final double originalHeight;

  /// Natural aspect ratio (width / height).
  double get aspectRatio =>
      originalHeight > 0 ? originalWidth / originalHeight : 1.0;

  SheetPicture copyWith({
    String? id,
    Uint8List? bytes,
    String? format,
    String? name,
    double? left,
    double? top,
    double? width,
    double? height,
    double? originalWidth,
    double? originalHeight,
  }) {
    return SheetPicture(
      id: id ?? this.id,
      bytes: bytes ?? this.bytes,
      format: format ?? this.format,
      name: name ?? this.name,
      left: left ?? this.left,
      top: top ?? this.top,
      width: width ?? this.width,
      height: height ?? this.height,
      originalWidth: originalWidth ?? this.originalWidth,
      originalHeight: originalHeight ?? this.originalHeight,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'bytesBase64': base64Encode(bytes),
      'format': format,
      'name': name,
      'left': left,
      'top': top,
      'width': width,
      'height': height,
      'originalWidth': originalWidth,
      'originalHeight': originalHeight,
    };
  }

  factory SheetPicture.fromJson(Map<String, dynamic> json) {
    final bytesBase64 = json['bytesBase64'] as String? ?? '';
    final bytes = bytesBase64.isNotEmpty
        ? base64Decode(bytesBase64)
        : Uint8List(0);

    return SheetPicture(
      id:
          json['id'] as String? ??
          'picture_${DateTime.now().microsecondsSinceEpoch}',
      bytes: bytes,
      format: json['format'] as String? ?? 'png',
      name: json['name'] as String? ?? 'Picture',
      left: (json['left'] as num?)?.toDouble() ?? 20.0,
      top: (json['top'] as num?)?.toDouble() ?? 20.0,
      width: (json['width'] as num?)?.toDouble() ?? 200.0,
      height: (json['height'] as num?)?.toDouble() ?? 150.0,
      originalWidth: (json['originalWidth'] as num?)?.toDouble() ?? 200.0,
      originalHeight: (json['originalHeight'] as num?)?.toDouble() ?? 150.0,
    );
  }
}
