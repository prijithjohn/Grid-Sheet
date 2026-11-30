import '../cell/cell_coordinate.dart';

/// Represents a persistent note attached to a spreadsheet cell.
class CellNote {
  const CellNote({
    required this.coordinate,
    required this.text,
    this.author,
    this.updatedAt,
  });

  /// The coordinate of the cell this note belongs to.
  final CellCoordinate coordinate;

  /// The plain text content of the note.
  final String text;

  /// Optional author name (e.g. user profile or system).
  final String? author;

  /// Optional timestamp when this note was created or last updated.
  final DateTime? updatedAt;

  CellNote copyWith({
    CellCoordinate? coordinate,
    String? text,
    String? author,
    DateTime? updatedAt,
  }) {
    return CellNote(
      coordinate: coordinate ?? this.coordinate,
      text: text ?? this.text,
      author: author ?? this.author,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'row': coordinate.row,
    'col': coordinate.col,
    'text': text,
    if (author != null) 'author': author,
    if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
  };

  factory CellNote.fromJson(Map<String, dynamic> json) {
    return CellNote(
      coordinate: CellCoordinate(json['row'] as int, json['col'] as int),
      text: json['text'] as String? ?? '',
      author: json['author'] as String?,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'] as String)
          : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CellNote &&
          runtimeType == other.runtimeType &&
          coordinate == other.coordinate &&
          text == other.text &&
          author == other.author;

  @override
  int get hashCode => Object.hash(coordinate, text, author);

  @override
  String toString() =>
      'CellNote(${coordinate.a1}, text: "$text", author: $author)';
}
