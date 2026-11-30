import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../domain/domain.dart';
import '../dialogs/chart_config_dialog.dart';
import 'sheet_chart_painter.dart';

/// Interactive chart widget supporting selection, drag-to-move, drag-to-resize,
/// editing, and deletion with full command stack undo/redo integration.
class SheetChartItemWidget extends StatefulWidget {
  const SheetChartItemWidget({
    super.key,
    required this.state,
    required this.chart,
    required this.isSelected,
    required this.scrollX,
    required this.scrollY,
  });

  final WorkbookState state;
  final SheetChart chart;
  final bool isSelected;
  final double scrollX;
  final double scrollY;

  @override
  State<SheetChartItemWidget> createState() => _SheetChartItemWidgetState();
}

class _SheetChartItemWidgetState extends State<SheetChartItemWidget> {
  late double _left;
  late double _top;
  late double _width;
  late double _height;

  @override
  void initState() {
    super.initState();
    _left = widget.chart.left;
    _top = widget.chart.top;
    _width = widget.chart.width;
    _height = widget.chart.height;
  }

  @override
  void didUpdateWidget(covariant SheetChartItemWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.chart != widget.chart) {
      _left = widget.chart.left;
      _top = widget.chart.top;
      _width = widget.chart.width;
      _height = widget.chart.height;
    }
  }

  void _onDragEnd() {
    if (_left != widget.chart.left ||
        _top != widget.chart.top ||
        _width != widget.chart.width ||
        _height != widget.chart.height) {
      final updated = widget.chart.copyWith(
        left: _left,
        top: _top,
        width: _width,
        height: _height,
      );
      widget.state.updateChart(updated);
    }
  }

  void _openEditDialog() {
    ChartConfigDialog.show(
      context,
      state: widget.state,
      initialRange: widget.chart.sourceRange,
      initialType: widget.chart.type,
      existingChart: widget.chart,
    );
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
          // Chart body with dragging and selection gestures
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                widget.state.selectChart(widget.chart.id);
              },
              onDoubleTap: _openEditDialog,
              onPanUpdate: widget.isSelected
                  ? (details) {
                      setState(() {
                        _left = math.max(0.0, _left + details.delta.dx);
                        _top = math.max(0.0, _top + details.delta.dy);
                      });
                    }
                  : null,
              onPanEnd: widget.isSelected ? (_) => _onDragEnd() : null,
              child: CustomPaint(
                painter: SheetChartPainter(
                  worksheet: widget.state.activeWorksheet,
                  chart: widget.chart.copyWith(width: _width, height: _height),
                ),
              ),
            ),
          ),

          // Selection & resize handles
          if (widget.isSelected) ...[
            // Bounding outline
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.primary, width: 1.5),
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
            ),

            // Quick action buttons (Edit, Delete)
            Positioned(
              top: 4,
              right: 4,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(230),
                  borderRadius: BorderRadius.circular(4),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(25),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit, size: 14),
                      tooltip: 'Edit Chart',
                      constraints: const BoxConstraints(
                        minWidth: 24,
                        minHeight: 24,
                      ),
                      padding: EdgeInsets.zero,
                      onPressed: _openEditDialog,
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 14,
                        color: AppColors.errorRed,
                      ),
                      tooltip: 'Delete Chart',
                      constraints: const BoxConstraints(
                        minWidth: 24,
                        minHeight: 24,
                      ),
                      padding: EdgeInsets.zero,
                      onPressed: () {
                        widget.state.deleteChart(widget.chart.id);
                      },
                    ),
                  ],
                ),
              ),
            ),

            // Bottom-Right resize handle
            Positioned(
              right: -4,
              bottom: -4,
              child: GestureDetector(
                onPanUpdate: (details) {
                  setState(() {
                    _width = math.max(200.0, _width + details.delta.dx);
                    _height = math.max(140.0, _height + details.delta.dy);
                  });
                },
                onPanEnd: (_) => _onDragEnd(),
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    border: Border.all(color: Colors.white, width: 1.5),
                    shape: BoxShape.rectangle,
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
