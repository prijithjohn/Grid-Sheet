import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../domain/domain.dart';
import '../dialogs/shape_format_dialog.dart';
import 'sheet_shape_painter.dart';

/// Interactive worksheet shape widget supporting selection, drag-to-move,
/// corner/endpoint resizing, formatting dialog, and deletion with command stack integration.
class SheetShapeItemWidget extends StatefulWidget {
  const SheetShapeItemWidget({
    super.key,
    required this.state,
    required this.shape,
    required this.isSelected,
    required this.scrollX,
    required this.scrollY,
  });

  final WorkbookState state;
  final SheetShape shape;
  final bool isSelected;
  final double scrollX;
  final double scrollY;

  @override
  State<SheetShapeItemWidget> createState() => _SheetShapeItemWidgetState();
}

class _SheetShapeItemWidgetState extends State<SheetShapeItemWidget> {
  late double _left;
  late double _top;
  late double _width;
  late double _height;
  double? _startX;
  double? _startY;
  double? _endX;
  double? _endY;
  bool _isResizing = false;

  @override
  void initState() {
    super.initState();
    _syncFromShape(widget.shape);
  }

  @override
  void didUpdateWidget(covariant SheetShapeItemWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shape != widget.shape) {
      _syncFromShape(widget.shape);
    }
  }

  void _syncFromShape(SheetShape s) {
    _left = s.left;
    _top = s.top;
    _width = s.width;
    _height = s.height;
    _startX = s.startX;
    _startY = s.startY;
    _endX = s.endX;
    _endY = s.endY;
  }

  void _onDragEnd() {
    _isResizing = false;
    final hasChanged =
        _left != widget.shape.left ||
        _top != widget.shape.top ||
        _width != widget.shape.width ||
        _height != widget.shape.height ||
        _startX != widget.shape.startX ||
        _startY != widget.shape.startY ||
        _endX != widget.shape.endX ||
        _endY != widget.shape.endY;

    if (hasChanged) {
      widget.state.updateShape(
        widget.shape.copyWith(
          left: _left,
          top: _top,
          width: _width,
          height: _height,
          startX: _startX,
          startY: _startY,
          endX: _endX,
          endY: _endY,
        ),
      );
    }
  }

  SheetShape _currentRenderShape() {
    return widget.shape.copyWith(
      left: _left,
      top: _top,
      width: _width,
      height: _height,
      startX: _startX,
      startY: _startY,
      endX: _endX,
      endY: _endY,
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenLeft = _left - widget.scrollX;
    final screenTop = _top - widget.scrollY;
    final isLine = widget.shape.isLineOrArrow;

    return Positioned(
      left: screenLeft,
      top: screenTop,
      width: _width,
      height: _height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Shape body with dragging and selection gestures
          Positioned.fill(
            child: Listener(
              onPointerDown: (_) {
                if (!widget.isSelected) {
                  widget.state.selectShape(widget.shape.id);
                }
              },
              child: GestureDetector(
                key: Key('shape_body_${widget.shape.id}'),
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  widget.state.selectShape(widget.shape.id);
                },
                onPanStart: (details) {
                  if (_isResizing) return;
                  if (!widget.isSelected) {
                    widget.state.selectShape(widget.shape.id);
                  }
                },
                onPanUpdate: (details) {
                  if (_isResizing) return;
                  setState(() {
                    final dx = details.delta.dx;
                    final dy = details.delta.dy;
                    _left = math.max(0.0, _left + dx);
                    _top = math.max(0.0, _top + dy);
                    if (isLine) {
                      if (_startX != null) {
                        _startX = math.max(0.0, _startX! + dx);
                      }
                      if (_startY != null) {
                        _startY = math.max(0.0, _startY! + dy);
                      }
                      if (_endX != null) {
                        _endX = math.max(0.0, _endX! + dx);
                      }
                      if (_endY != null) {
                        _endY = math.max(0.0, _endY! + dy);
                      }
                    }
                  });
                },
                onPanEnd: (_) {
                  if (_isResizing) return;
                  _onDragEnd();
                },
                onPanCancel: () {
                  _isResizing = false;
                },
                child: Container(
                  color: Colors.transparent,
                  width: _width,
                  height: _height,
                  child: CustomPaint(
                    size: Size(_width, _height),
                    painter: SheetShapePainter(shape: _currentRenderShape()),
                  ),
                ),
              ),
            ),
          ),

          // Selection border and controls when selected
          if (widget.isSelected) ...[
            // Selection bounding box outline
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.primary, width: 1.5),
                    borderRadius: BorderRadius.circular(
                      widget.shape.type == ShapeType.roundedRectangle
                          ? widget.shape.cornerRadius
                          : 2.0,
                    ),
                  ),
                ),
              ),
            ),

            // Resize Handles
            if (!isLine) ...[
              // 4 Corner handles for box shapes
              // Top-Left
              _buildResizeHandle(
                key: Key('shape_handle_tl_${widget.shape.id}'),
                alignment: Alignment.topLeft,
                offset: const Offset(-6, -6),
                cursor: SystemMouseCursors.resizeUpLeftDownRight,
                onPanUpdate: (delta) {
                  setState(() {
                    final newWidth = math.max(
                      SheetShape.minDimension,
                      _width - delta.dx,
                    );
                    final actualDx = _width - newWidth;
                    _left += actualDx;
                    _width = newWidth;

                    final newHeight = math.max(
                      SheetShape.minDimension,
                      _height - delta.dy,
                    );
                    final actualDy = _height - newHeight;
                    _top += actualDy;
                    _height = newHeight;
                  });
                },
              ),
              // Top-Right
              _buildResizeHandle(
                key: Key('shape_handle_tr_${widget.shape.id}'),
                alignment: Alignment.topRight,
                offset: const Offset(6, -6),
                cursor: SystemMouseCursors.resizeUpRightDownLeft,
                onPanUpdate: (delta) {
                  setState(() {
                    _width = math.max(
                      SheetShape.minDimension,
                      _width + delta.dx,
                    );
                    final newHeight = math.max(
                      SheetShape.minDimension,
                      _height - delta.dy,
                    );
                    final actualDy = _height - newHeight;
                    _top += actualDy;
                    _height = newHeight;
                  });
                },
              ),
              // Bottom-Left
              _buildResizeHandle(
                key: Key('shape_handle_bl_${widget.shape.id}'),
                alignment: Alignment.bottomLeft,
                offset: const Offset(-6, 6),
                cursor: SystemMouseCursors.resizeUpRightDownLeft,
                onPanUpdate: (delta) {
                  setState(() {
                    final newWidth = math.max(
                      SheetShape.minDimension,
                      _width - delta.dx,
                    );
                    final actualDx = _width - newWidth;
                    _left += actualDx;
                    _width = newWidth;
                    _height = math.max(
                      SheetShape.minDimension,
                      _height + delta.dy,
                    );
                  });
                },
              ),
              // Bottom-Right
              _buildResizeHandle(
                key: Key('shape_handle_br_${widget.shape.id}'),
                alignment: Alignment.bottomRight,
                offset: const Offset(6, 6),
                cursor: SystemMouseCursors.resizeUpLeftDownRight,
                onPanUpdate: (delta) {
                  setState(() {
                    _width = math.max(
                      SheetShape.minDimension,
                      _width + delta.dx,
                    );
                    _height = math.max(
                      SheetShape.minDimension,
                      _height + delta.dy,
                    );
                  });
                },
              ),
            ] else ...[
              // Endpoint handles for line and arrow shapes
              _buildEndpointHandle(
                key: Key('shape_handle_start_${widget.shape.id}'),
                isStart: true,
              ),
              _buildEndpointHandle(
                key: Key('shape_handle_end_${widget.shape.id}'),
                isStart: false,
              ),
            ],

            // Top-right action toolbar (Format & Delete) rendered above handles
            Positioned(
              top: 4,
              right: 18,
              child: Material(
                elevation: 3,
                borderRadius: BorderRadius.circular(4),
                color: Colors.white,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: IconButton(
                        key: Key('shape_format_button_${widget.shape.id}'),
                        icon: const Icon(
                          Icons.palette_outlined,
                          size: 14,
                          color: AppColors.primary,
                        ),
                        tooltip: 'Format Shape',
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          SheetShapeFormatDialog.show(
                            context,
                            widget.state,
                            widget.shape,
                          );
                        },
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 16,
                      color: AppColors.neutralBorder,
                    ),
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: IconButton(
                        key: Key('shape_delete_button_${widget.shape.id}'),
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 14,
                          color: AppColors.errorRed,
                        ),
                        tooltip: 'Delete Shape (Del / Backspace)',
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          widget.state.deleteShape(widget.shape.id);
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildResizeHandle({
    required Key key,
    required Alignment alignment,
    required Offset offset,
    required MouseCursor cursor,
    required void Function(Offset delta) onPanUpdate,
  }) {
    return Align(
      alignment: alignment,
      child: Transform.translate(
        offset: offset,
        child: Listener(
          onPointerDown: (_) => _isResizing = true,
          child: GestureDetector(
            key: key,
            behavior: HitTestBehavior.opaque,
            onPanStart: (_) => _isResizing = true,
            onPanUpdate: (details) => onPanUpdate(details.delta),
            onPanEnd: (_) => _onDragEnd(),
            onPanCancel: () => _isResizing = false,
            child: MouseRegion(
              cursor: cursor,
              child: Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.primary, width: 2),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 3,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEndpointHandle({required Key key, required bool isStart}) {
    final ptX =
        (isStart ? (_startX ?? _left) : (_endX ?? (_left + _width))) - _left;
    final ptY =
        (isStart ? (_startY ?? _top) : (_endY ?? (_top + _height))) - _top;

    return Positioned(
      left: ptX - 12,
      top: ptY - 12,
      child: Listener(
        onPointerDown: (_) => _isResizing = true,
        child: GestureDetector(
          key: key,
          behavior: HitTestBehavior.opaque,
          onPanStart: (_) => _isResizing = true,
          onPanUpdate: (details) {
            setState(() {
              if (isStart) {
                _startX = math.max(0.0, (_startX ?? _left) + details.delta.dx);
                _startY = math.max(0.0, (_startY ?? _top) + details.delta.dy);
              } else {
                _endX = math.max(
                  0.0,
                  (_endX ?? (_left + _width)) + details.delta.dx,
                );
                _endY = math.max(
                  0.0,
                  (_endY ?? (_top + _height)) + details.delta.dy,
                );
              }
              // Recompute bounding box
              final p1x = _startX ?? _left;
              final p1y = _startY ?? _top;
              final p2x = _endX ?? (_left + _width);
              final p2y = _endY ?? (_top + _height);

              _left = math.min(p1x, p2x);
              _top = math.min(p1y, p2y);
              _width = math.max((p2x - p1x).abs(), SheetShape.minDimension);
              _height = math.max((p2y - p1y).abs(), SheetShape.minDimension);
            });
          },
          onPanEnd: (_) => _onDragEnd(),
          onPanCancel: () => _isResizing = false,
          child: MouseRegion(
            cursor: SystemMouseCursors.precise,
            child: Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: isStart
                      ? AppColors.primary
                      : AppColors.primaryContainer,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black38,
                      blurRadius: 3,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
