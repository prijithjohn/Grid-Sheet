import '../cell/cell_coordinate.dart';

/// A local, non-collaborative comment attached to a worksheet cell.
class CellComment {
  const CellComment({
    required this.id,
    required this.sheetId,
    required this.coordinate,
    required this.text,
    required this.createdAt,
    required this.updatedAt,
    this.author = 'Local user',
    this.isResolved = false,
  });

  final String id;
  final String sheetId;
  final CellCoordinate coordinate;
  final String text;
  final String author;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isResolved;

  CellComment copyWith({
    String? id,
    String? sheetId,
    CellCoordinate? coordinate,
    String? text,
    String? author,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isResolved,
  }) {
    return CellComment(
      id: id ?? this.id,
      sheetId: sheetId ?? this.sheetId,
      coordinate: coordinate ?? this.coordinate,
      text: text ?? this.text,
      author: author ?? this.author,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isResolved: isResolved ?? this.isResolved,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'sheetId': sheetId,
    'row': coordinate.row,
    'col': coordinate.col,
    'text': text,
    'author': author,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'isResolved': isResolved,
  };

  factory CellComment.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    return CellComment(
      id: json['id'] as String? ?? 'comment_legacy',
      sheetId: json['sheetId'] as String? ?? '',
      coordinate: CellCoordinate(json['row'] as int, json['col'] as int),
      text: json['text'] as String? ?? '',
      author: json['author'] as String? ?? 'Local user',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? now,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? now,
      isResolved: json['isResolved'] as bool? ?? false,
    );
  }
}
