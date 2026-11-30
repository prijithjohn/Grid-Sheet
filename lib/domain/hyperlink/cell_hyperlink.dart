import '../cell/cell_coordinate.dart';

/// Pure Dart entity representing a hyperlink attached to a spreadsheet cell.
class CellHyperlink {
  /// The 0-indexed cell coordinate this hyperlink is attached to.
  final CellCoordinate coordinate;

  /// The web address or URL (must be valid http:// or https://).
  final String url;

  /// Optional tooltip / screen-tip displayed on hover.
  final String? tooltip;

  const CellHyperlink({
    required this.coordinate,
    required this.url,
    this.tooltip,
  });

  /// Creates a copy with optional property replacements.
  CellHyperlink copyWith({
    CellCoordinate? coordinate,
    String? url,
    String? tooltip,
    bool clearTooltip = false,
  }) {
    return CellHyperlink(
      coordinate: coordinate ?? this.coordinate,
      url: url ?? this.url,
      tooltip: clearTooltip ? null : (tooltip ?? this.tooltip),
    );
  }

  /// Serializes this hyperlink to a JSON-compatible map for `.gsheet` files.
  Map<String, dynamic> toJson() {
    return {
      'row': coordinate.row,
      'col': coordinate.col,
      'url': url,
      if (tooltip != null && tooltip!.trim().isNotEmpty)
        'tooltip': tooltip!.trim(),
    };
  }

  /// Deserializes a hyperlink from a `.gsheet` JSON map.
  factory CellHyperlink.fromJson(Map<String, dynamic> json) {
    final row = (json['row'] as num?)?.toInt() ?? 0;
    final col = (json['col'] as num?)?.toInt() ?? 0;
    final url = json['url'] as String? ?? '';
    final tooltip = json['tooltip'] as String?;

    return CellHyperlink(
      coordinate: CellCoordinate(row, col),
      url: url,
      tooltip: tooltip,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CellHyperlink &&
          runtimeType == other.runtimeType &&
          coordinate == other.coordinate &&
          url == other.url &&
          tooltip == other.tooltip;

  @override
  int get hashCode => Object.hash(coordinate, url, tooltip);

  @override
  String toString() =>
      'CellHyperlink(${coordinate.toA1()}: "$url"${tooltip != null ? ' ($tooltip)' : ''})';
}
