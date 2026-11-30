import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../domain/domain.dart';

/// Compact modal dialog for formatting the selected shape's fill color,
/// border/line color, and thickness.
class SheetShapeFormatDialog extends StatefulWidget {
  const SheetShapeFormatDialog({
    super.key,
    required this.state,
    required this.shape,
  });

  final WorkbookState state;
  final SheetShape shape;

  static Future<void> show(
    BuildContext context,
    WorkbookState state,
    SheetShape shape,
  ) {
    return showDialog(
      context: context,
      builder: (context) => SheetShapeFormatDialog(state: state, shape: shape),
    );
  }

  @override
  State<SheetShapeFormatDialog> createState() => _SheetShapeFormatDialogState();
}

class _SheetShapeFormatDialogState extends State<SheetShapeFormatDialog> {
  late int? _fillColor;
  late int _borderColor;
  late double _borderWidth;

  static const List<int> _palette = [
    0xFF1B365D, // Navy
    0xFF4A90E2, // Blue
    0xFF00A86B, // Emerald Green
    0xFFE53935, // Red
    0xFFFB8C00, // Amber / Orange
    0xFF8E24AA, // Purple
    0xFF424242, // Dark Gray
    0xFF000000, // Black
    0xFFD6E4FF, // Soft Light Blue
    0xFFD4EDDA, // Soft Green
    0xFFFFF3CD, // Soft Amber
    0xFFF8D7DA, // Soft Coral
    0xFFF0F2F5, // Light Gray
    0xFFFFFFFF, // White
  ];

  static const List<double> _strokeWidths = [1.0, 2.0, 3.0, 4.0, 6.0];

  @override
  void initState() {
    super.initState();
    _fillColor = widget.shape.fillColor;
    _borderColor = widget.shape.borderColor;
    _borderWidth = widget.shape.borderWidth;
  }

  void _applyChanges() {
    final updated = widget.shape.copyWith(
      fillColor: _fillColor,
      clearFillColor: _fillColor == null,
      borderColor: _borderColor,
      borderWidth: _borderWidth,
    );
    widget.state.updateShape(updated);
  }

  @override
  Widget build(BuildContext context) {
    final isLine = widget.shape.isLineOrArrow;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Title bar
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.palette_outlined,
                        size: 20,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Format ${widget.shape.type.displayName}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(height: 24),

              // Fill Color (only for box shapes)
              if (!isLine) ...[
                const Text(
                  'Fill Color',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    // No Fill button
                    OutlinedButton.icon(
                      icon: Icon(
                        Icons.format_color_reset,
                        size: 16,
                        color: _fillColor == null
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                      label: const Text(
                        'No Fill',
                        style: TextStyle(fontSize: 12),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: _fillColor == null
                            ? AppColors.primary.withAlpha(25)
                            : Colors.transparent,
                        side: BorderSide(
                          color: _fillColor == null
                              ? AppColors.primary
                              : AppColors.neutralBorder,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                      ),
                      onPressed: () {
                        setState(() {
                          _fillColor = null;
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _palette.map((c) {
                    final isSelected = _fillColor == c;
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          _fillColor = c;
                        });
                      },
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: Color(c),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : Colors.black26,
                            width: isSelected ? 2.5 : 1.0,
                          ),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: AppColors.primary.withAlpha(80),
                                    blurRadius: 4,
                                    spreadRadius: 1,
                                  ),
                                ]
                              : null,
                        ),
                        child: isSelected
                            ? Icon(
                                Icons.check,
                                size: 14,
                                color:
                                    (c == 0xFFFFFFFF ||
                                        c == 0xFFF0F2F5 ||
                                        c == 0xFFD6E4FF)
                                    ? Colors.black
                                    : Colors.white,
                              )
                            : null,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
              ],

              // Border / Line Color
              Text(
                isLine ? 'Line Color' : 'Border Color',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _palette.map((c) {
                  final isSelected = _borderColor == c;
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _borderColor = c;
                      });
                    },
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: Color(c),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected
                              ? AppColors.primary
                              : Colors.black26,
                          width: isSelected ? 2.5 : 1.0,
                        ),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: AppColors.primary.withAlpha(80),
                                  blurRadius: 4,
                                  spreadRadius: 1,
                                ),
                              ]
                            : null,
                      ),
                      child: isSelected
                          ? Icon(
                              Icons.check,
                              size: 14,
                              color:
                                  (c == 0xFFFFFFFF ||
                                      c == 0xFFF0F2F5 ||
                                      c == 0xFFD6E4FF)
                                  ? Colors.black
                                  : Colors.white,
                            )
                          : null,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              // Border / Line Thickness
              Text(
                isLine ? 'Line Thickness' : 'Border Thickness',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _strokeWidths.map((w) {
                  final isSelected = (_borderWidth - w).abs() < 0.1;
                  return ChoiceChip(
                    label: Text(
                      '${w.toInt()} pt',
                      style: const TextStyle(fontSize: 12),
                    ),
                    selected: isSelected,
                    selectedColor: AppColors.primary.withAlpha(35),
                    onSelected: (selected) {
                      if (selected) {
                        setState(() {
                          _borderWidth = w;
                        });
                      }
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),

              // Close / Done button
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: () {
                    _applyChanges();
                    Navigator.of(context).pop();
                  },
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
