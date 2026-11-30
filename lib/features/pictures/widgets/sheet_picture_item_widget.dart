import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../domain/domain.dart';

/// Interactive worksheet picture widget supporting selection, drag-to-move,
/// aspect-ratio-preserving corner resize, and deletion with command stack integration.
class SheetPictureItemWidget extends StatefulWidget {
  const SheetPictureItemWidget({
    super.key,
    required this.state,
    required this.picture,
    required this.isSelected,
    required this.scrollX,
    required this.scrollY,
  });

  final WorkbookState state;
  final SheetPicture picture;
  final bool isSelected;
  final double scrollX;
  final double scrollY;

  @override
  State<SheetPictureItemWidget> createState() => _SheetPictureItemWidgetState();
}

class _SheetPictureItemWidgetState extends State<SheetPictureItemWidget> {
  late double _left;
  late double _top;
  late double _width;
  late double _height;
  bool _isResizing = false;

  @override
  void initState() {
    super.initState();
    _left = widget.picture.left;
    _top = widget.picture.top;
    _width = widget.picture.width;
    _height = widget.picture.height;
  }

  @override
  void didUpdateWidget(covariant SheetPictureItemWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.picture.left != widget.picture.left ||
        oldWidget.picture.top != widget.picture.top ||
        oldWidget.picture.width != widget.picture.width ||
        oldWidget.picture.height != widget.picture.height) {
      _left = widget.picture.left;
      _top = widget.picture.top;
      _width = widget.picture.width;
      _height = widget.picture.height;
    }
  }

  void _onDragEnd() {
    if (_left != widget.picture.left ||
        _top != widget.picture.top ||
        _width != widget.picture.width ||
        _height != widget.picture.height) {
      widget.state.updatePicture(
        widget.picture.copyWith(
          left: _left,
          top: _top,
          width: _width,
          height: _height,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenLeft = _left - widget.scrollX;
    final screenTop = _top - widget.scrollY;

    return Positioned(
      left: screenLeft,
      top: screenTop,
      width: _width,
      height: _height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Picture body with dragging and selection gestures
          Positioned.fill(
            child: Listener(
              onPointerDown: (_) {
                if (!widget.isSelected) {
                  widget.state.selectPicture(widget.picture.id);
                }
              },
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  widget.state.selectPicture(widget.picture.id);
                },
                onPanStart: (details) {
                  if (_isResizing) return;
                  if (!widget.isSelected) {
                    widget.state.selectPicture(widget.picture.id);
                  }
                },
                onPanUpdate: (details) {
                  if (_isResizing) return;
                  setState(() {
                    _left = math.max(0.0, _left + details.delta.dx);
                    _top = math.max(0.0, _top + details.delta.dy);
                  });
                },
                onPanEnd: (_) {
                  if (_isResizing) return;
                  _onDragEnd();
                },
                onPanCancel: () {
                  _isResizing = false;
                },
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: Image.memory(
                    widget.picture.bytes,
                    fit: BoxFit.fill,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        color: AppColors.recessedChrome,
                        child: const Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.broken_image,
                                size: 28,
                                color: AppColors.errorRed,
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Unable to load image',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),

          // Selection border and handles when active
          if (widget.isSelected) ...[
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.primary, width: 2.0),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),

            // Delete action button
            Positioned(
              top: 4,
              right: 4,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(235),
                  borderRadius: BorderRadius.circular(4),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(35),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: IconButton(
                  key: const Key('picture_delete_button'),
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 16,
                    color: AppColors.errorRed,
                  ),
                  tooltip: 'Delete Picture',
                  constraints: const BoxConstraints(
                    minWidth: 26,
                    minHeight: 26,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: () {
                    widget.state.deletePicture(widget.picture.id);
                  },
                ),
              ),
            ),

            // Bottom-right corner resize handle (aspect ratio preserving)
            Positioned(
              right: 0,
              bottom: 0,
              child: Listener(
                onPointerDown: (_) {
                  _isResizing = true;
                },
                child: GestureDetector(
                  key: const Key('picture_resize_handle'),
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (_) {
                    _isResizing = true;
                  },
                  onPanUpdate: (details) {
                    setState(() {
                      final aspect = widget.picture.aspectRatio;
                      final effectiveAspect = aspect > 0 ? aspect : 1.0;
                      // Use dominant axis delta to support dragging horizontally or vertically
                      final delta =
                          details.delta.dx.abs() >= details.delta.dy.abs()
                          ? details.delta.dx
                          : details.delta.dy * effectiveAspect;
                      final newWidth = math.max(40.0, _width + delta);
                      final newHeight = math.max(
                        30.0,
                        newWidth / effectiveAspect,
                      );
                      _width = newWidth;
                      _height = newHeight;
                    });
                  },
                  onPanEnd: (_) {
                    _isResizing = false;
                    _onDragEnd();
                  },
                  onPanCancel: () {
                    _isResizing = false;
                  },
                  child: MouseRegion(
                    cursor: SystemMouseCursors.resizeDownRight,
                    child: Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.bottomRight,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          border: Border.all(color: Colors.white, width: 1.5),
                          shape: BoxShape.rectangle,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
