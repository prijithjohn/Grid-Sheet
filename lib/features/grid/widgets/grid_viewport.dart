import 'dart:async';

import 'dart:math' as math;

import 'package:flutter/gestures.dart';

import 'package:flutter/material.dart';

import 'package:flutter/services.dart';

import '../../../app/state/workbook_state.dart';

import '../../../core/responsive/responsive_layout.dart';

import '../../../core/theme/app_colors.dart';

import '../../../core/theme/app_dimensions.dart';

import '../../../core/theme/app_typography.dart';

import '../../../domain/domain.dart';

import '../../mobile/widgets/mobile_cell_context_menu.dart';

import '../painters/grid_painter.dart';

import '../painters/selection_painter.dart';

import '../../charts/widgets/sheet_chart_item_widget.dart';

import '../../hyperlink/widgets/cell_hyperlink_preview_card.dart';

import '../../notes/widgets/cell_note_preview_card.dart';

import '../../notes/widgets/cell_comment_preview_card.dart';

import '../../pictures/widgets/sheet_picture_item_widget.dart';

import '../../shapes/widgets/sheet_shape_item_widget.dart';

import '../../shapes/widgets/sheet_shape_painter.dart';

import '../../formula/autocomplete/formula_autocomplete.dart';

import '../../validation/widgets/cell_dropdown_button.dart';

import 'column_header_strip.dart';

import 'row_header_strip.dart';

/// Two-dimensional virtualized spreadsheet grid canvas with sticky headers,

/// cell hit-testing, selection highlights, and in-grid editing.

class GridViewport extends StatefulWidget {
  const GridViewport({super.key, required this.state});

  final WorkbookState state;

  @override
  State<GridViewport> createState() => _GridViewportState();
}

enum _TouchSelectionHandle { topLeft, bottomRight }

class _GridViewportState extends State<GridViewport> {
  final ScrollController _horizontalScrollController = ScrollController();

  final ScrollController _verticalScrollController = ScrollController();

  double _scrollX = 0;

  double _scrollY = 0;

  double _lastViewportWidth = 0;

  double _lastViewportHeight = 0;

  late double _lastZoomFactor;

  CellCoordinate? _lastActiveCoord;

  // In-grid editing state

  late final TextEditingController _cellEditController;

  late final FocusNode _cellEditFocusNode;

  final FocusNode _gridFocusNode = FocusNode(debugLabel: 'GridFocusNode');

  CellCoordinate? _panStartCoord;

  DateTime _lastTapTime = DateTime.fromMillisecondsSinceEpoch(0);

  CellCoordinate? _lastTapCoord;

  Offset? _shapeDrawingStart;

  Offset? _shapeDrawingCurrent;

  // Touch panning & long press state for mobile

  Offset? _touchStartPos;
  Offset? _touchLastPos;
  bool _isTouchPanning = false;
  _TouchSelectionHandle? _activeTouchHandle;
  CellCoordinate? _touchHandleAnchorCoord;
  CellCoordinate? _formulaRefStartCoord;

  Timer? _longPressTimer;

  double _initialPinchDistance = 0.0;

  double _initialZoomOnPinch = 1.0;

  final Map<int, Offset> _touchPointers = {};

  Rect _getSelectionBoundingRect() {
    final worksheet = widget.state.activeWorksheet;
    final range = widget.state.selection.activeRange;

    int leftCol = range.leftCol;
    int rightCol = range.rightCol;
    int topRow = range.topRow;
    int bottomRow = range.bottomRow;

    for (final m in worksheet.mergedRanges) {
      if (m.intersects(range)) {
        if (m.leftCol < leftCol) leftCol = m.leftCol;
        if (m.rightCol > rightCol) rightCol = m.rightCol;
        if (m.topRow < topRow) topRow = m.topRow;
        if (m.bottomRow > bottomRow) bottomRow = m.bottomRow;
      }
    }

    final startX = leftCol < worksheet.frozenCols
        ? worksheet.getColumnOffset(leftCol)
        : worksheet.getColumnOffset(leftCol) - _scrollX;
    final endX = rightCol + 1 < worksheet.frozenCols
        ? worksheet.getColumnOffset(rightCol + 1)
        : worksheet.getColumnOffset(rightCol + 1) - _scrollX;
    final startY = topRow < worksheet.frozenRows
        ? worksheet.getRowOffset(topRow)
        : worksheet.getRowOffset(topRow) - _scrollY;
    final endY = bottomRow + 1 < worksheet.frozenRows
        ? worksheet.getRowOffset(bottomRow + 1)
        : worksheet.getRowOffset(bottomRow + 1) - _scrollY;

    return Rect.fromLTRB(startX, startY, endX, endY);
  }

  _TouchSelectionHandle? _hitTestSelectionHandle(Offset pos) {
    if (!ResponsiveBreakpoints.isMobile(context)) {
      return null;
    }
    final range = widget.state.selection.activeRange;
    final rect = _getSelectionBoundingRect();
    const handleHitRadius = 12.0;
    if ((pos - rect.bottomRight).distance <= handleHitRadius) {
      return _TouchSelectionHandle.bottomRight;
    }
    if (range.cellCount > 1 &&
        (pos - rect.topLeft).distance <= handleHitRadius) {
      return _TouchSelectionHandle.topLeft;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();

    _lastZoomFactor = widget.state.activeWorksheet.zoomFactor;

    _cellEditController = TextEditingController();

    _cellEditController.addListener(() {
      if (widget.state.isEditing) {
        final offset = _cellEditController.selection.baseOffset;

        if (offset >= 0) {
          widget.state.updateCursorOffset(offset);
        }
      }
    });

    _cellEditFocusNode = FocusNode(
      debugLabel: 'CellEditFocusNode',

      onKeyEvent: (node, event) {
        if (event is KeyDownEvent) {
          // When suggestions are open, intercept arrow keys and accept keys.

          final autocomplete = widget.state.autocompleteController;

          if (autocomplete.hasSuggestions) {
            if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
              autocomplete.moveDown();

              return KeyEventResult.handled;
            } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
              autocomplete.moveUp();

              return KeyEventResult.handled;
            } else if (event.logicalKey == LogicalKeyboardKey.enter ||
                event.logicalKey == LogicalKeyboardKey.tab) {
              _acceptAutocompleteSuggestion();

              return KeyEventResult.handled;
            } else if (event.logicalKey == LogicalKeyboardKey.escape) {
              autocomplete.closeSuggestions();

              return KeyEventResult.handled;
            }
          } else if (event.logicalKey == LogicalKeyboardKey.escape &&
              autocomplete.isOpen) {
            autocomplete.close();

            return KeyEventResult.handled;
          }

          // Normal editing key handling.

          if (event.logicalKey == LogicalKeyboardKey.enter) {
            _commitEditingCell(advanceDown: true);

            return KeyEventResult.handled;
          } else if (event.logicalKey == LogicalKeyboardKey.tab) {
            _commitEditingCell(advanceRight: true);

            return KeyEventResult.handled;
          } else if (event.logicalKey == LogicalKeyboardKey.escape) {
            _cancelEditingCell();

            return KeyEventResult.handled;
          }
        }

        return KeyEventResult.ignored;
      },
    );

    _horizontalScrollController.addListener(_onScroll);

    _verticalScrollController.addListener(_onScroll);

    widget.state.addListener(_onStateChange);
  }

  void _onStateChange() {
    if (!mounted) return;

    final zoomFactor = widget.state.activeWorksheet.zoomFactor;

    if (zoomFactor != _lastZoomFactor) {
      final zoomRatio = zoomFactor / _lastZoomFactor;

      _lastZoomFactor = zoomFactor;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;

        if (_horizontalScrollController.hasClients) {
          final position = _horizontalScrollController.position;

          _horizontalScrollController.jumpTo(
            (_horizontalScrollController.offset * zoomRatio).clamp(
              0.0,

              position.maxScrollExtent,
            ),
          );
        }

        if (_verticalScrollController.hasClients) {
          final position = _verticalScrollController.position;

          _verticalScrollController.jumpTo(
            (_verticalScrollController.offset * zoomRatio).clamp(
              0.0,

              position.maxScrollExtent,
            ),
          );
        }

        _scrollX = _horizontalScrollController.hasClients
            ? _horizontalScrollController.offset / zoomFactor
            : 0;

        _scrollY = _verticalScrollController.hasClients
            ? _verticalScrollController.offset / zoomFactor
            : 0;

        final range = widget.state.selection.activeRange;

        _scrollToMakeCellVisible(CellCoordinate(range.topRow, range.leftCol));
      });
    }

    if (widget.state.isEditing) {
      if (_cellEditController.text != widget.state.editingText) {
        _cellEditController.text = widget.state.editingText;

        _cellEditController.selection = TextSelection.fromPosition(
          TextPosition(offset: _cellEditController.text.length),
        );
      }
    }

    final currentCoord = widget.state.selection.primaryCell;

    if (_lastActiveCoord != currentCoord) {
      _lastActiveCoord = currentCoord;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _scrollToMakeCellVisible(currentCoord);
        }
      });
    }

    setState(() {});
  }

  void _handlePointerScroll(PointerScrollEvent event) {
    final isShift = HardwareKeyboard.instance.isShiftPressed;

    if (isShift || event.scrollDelta.dx.abs() > event.scrollDelta.dy.abs()) {
      if (!_horizontalScrollController.hasClients) return;

      final delta = event.scrollDelta.dx != 0
          ? event.scrollDelta.dx
          : event.scrollDelta.dy;

      final maxExtent = _horizontalScrollController.position.maxScrollExtent;

      final current = _horizontalScrollController.offset;

      final target = (current + delta).clamp(0.0, maxExtent);

      if ((target - current).abs() > 0.01) {
        _horizontalScrollController.jumpTo(target);
      }
    } else {
      if (!_verticalScrollController.hasClients) return;

      final delta = event.scrollDelta.dy;

      final maxExtent = _verticalScrollController.position.maxScrollExtent;

      final current = _verticalScrollController.offset;

      final target = (current + delta).clamp(0.0, maxExtent);

      if ((target - current).abs() > 0.01) {
        _verticalScrollController.jumpTo(target);
      }
    }
  }

  void _scrollToMakeCellVisible(CellCoordinate coord) {
    if (!_verticalScrollController.hasClients ||
        !_horizontalScrollController.hasClients) {
      return;
    }

    final worksheet = widget.state.activeWorksheet;

    final vWidth = _lastViewportWidth;

    final vHeight = _lastViewportHeight;

    if (vWidth <= 0 || vHeight <= 0) return;

    final cellX = worksheet.getColumnOffset(coord.col);

    final cellWidth = worksheet.getColumnWidth(coord.col);

    final cellY = worksheet.getRowOffset(coord.row);

    final cellHeight = worksheet.getRowHeight(coord.row);

    final frozenWidth = worksheet.getColumnOffset(worksheet.frozenCols);

    final frozenHeight = worksheet.getRowOffset(worksheet.frozenRows);

    if (coord.col >= worksheet.frozenCols) {
      if (cellX < _scrollX + frozenWidth) {
        final targetX = (cellX - frozenWidth).clamp(
          0.0,

          _horizontalScrollController.position.maxScrollExtent /
              worksheet.zoomFactor,
        );

        _horizontalScrollController.jumpTo(targetX * worksheet.zoomFactor);
      } else if (cellX + cellWidth > _scrollX + vWidth) {
        final targetX = (cellX + cellWidth - vWidth).clamp(
          0.0,

          _horizontalScrollController.position.maxScrollExtent /
              worksheet.zoomFactor,
        );

        _horizontalScrollController.jumpTo(targetX * worksheet.zoomFactor);
      }
    }

    if (coord.row >= worksheet.frozenRows) {
      if (cellY < _scrollY + frozenHeight) {
        final targetY = (cellY - frozenHeight).clamp(
          0.0,

          _verticalScrollController.position.maxScrollExtent /
              worksheet.zoomFactor,
        );

        _verticalScrollController.jumpTo(targetY * worksheet.zoomFactor);
      } else if (cellY + cellHeight > _scrollY + vHeight) {
        final targetY = (cellY + cellHeight - vHeight).clamp(
          0.0,

          _verticalScrollController.position.maxScrollExtent /
              worksheet.zoomFactor,
        );

        _verticalScrollController.jumpTo(targetY * worksheet.zoomFactor);
      }
    }
  }

  @override
  void didUpdateWidget(covariant GridViewport oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.state != widget.state) {
      oldWidget.state.removeListener(_onStateChange);

      widget.state.addListener(_onStateChange);
    }
  }

  void _onScroll() {
    setState(() {
      _scrollX = _horizontalScrollController.hasClients
          ? _horizontalScrollController.offset /
                widget.state.activeWorksheet.zoomFactor
          : 0;

      _scrollY = _verticalScrollController.hasClients
          ? _verticalScrollController.offset /
                widget.state.activeWorksheet.zoomFactor
          : 0;
    });
  }

  @override
  void dispose() {
    _longPressTimer?.cancel();

    widget.state.removeListener(_onStateChange);

    _horizontalScrollController.dispose();

    _verticalScrollController.dispose();

    _cellEditController.dispose();

    _cellEditFocusNode.dispose();

    _gridFocusNode.dispose();

    super.dispose();
  }

  String? _getPrintableCharacter(KeyEvent event) {
    if (HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isAltPressed) {
      return null;
    }

    if (event.character != null && event.character!.isNotEmpty) {
      final code = event.character!.codeUnitAt(0);

      if (code >= 32 && code != 127) {
        return event.character;
      }
    }

    // Fallback for Web/Desktop where event.character may be null

    final label = event.logicalKey.keyLabel;

    if (label.length == 1) {
      final code = label.codeUnitAt(0);

      if (code >= 32 && code != 127) {
        final isShift = HardwareKeyboard.instance.isShiftPressed;

        if (isShift) {
          const shiftMap = {
            '1': '!',

            '2': '@',

            '3': '#',

            '4': '\$',

            '5': '%',

            '6': '^',

            '7': '&',

            '8': '*',

            '9': '(',

            '0': ')',

            '-': '_',

            '=': '+',

            '[': '{',

            ']': '}',

            '\\': '|',

            ';': ':',

            "'": '"',

            ',': '<',

            '.': '>',

            '/': '?',

            '`': '~',
          };

          return shiftMap[label] ?? label.toUpperCase();
        }

        return label.toLowerCase();
      }
    }

    if (event.logicalKey == LogicalKeyboardKey.space) {
      return ' ';
    } else if (event.logicalKey == LogicalKeyboardKey.numpadAdd ||
        event.logicalKey == LogicalKeyboardKey.add) {
      return '+';
    } else if (event.logicalKey == LogicalKeyboardKey.numpadSubtract) {
      return '-';
    } else if (event.logicalKey == LogicalKeyboardKey.numpadMultiply) {
      return '*';
    } else if (event.logicalKey == LogicalKeyboardKey.numpadDivide) {
      return '/';
    } else if (event.logicalKey == LogicalKeyboardKey.numpadDecimal) {
      return '.';
    } else if (event.logicalKey == LogicalKeyboardKey.equal) {
      return HardwareKeyboard.instance.isShiftPressed ? '+' : '=';
    }

    return null;
  }

  void _startEditingCell([String? initialText]) {
    widget.state.startEditing(initialText: initialText);

    _cellEditController.text = widget.state.editingText;

    _cellEditController.selection = TextSelection.fromPosition(
      TextPosition(offset: _cellEditController.text.length),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.state.isEditing) {
        _cellEditFocusNode.requestFocus();
      }
    });
  }

  void _acceptAutocompleteSuggestion() {
    final text = _cellEditController.text;

    final offset = _cellEditController.selection.baseOffset;

    final result = widget.state.autocompleteController.acceptSelected(
      text,

      offset < 0 ? text.length : offset,
    );

    if (result == null) return;

    _cellEditController.value = TextEditingValue(
      text: result.newText,

      selection: TextSelection.collapsed(offset: result.newCursorOffset),
    );

    widget.state.updateEditingText(result.newText);

    widget.state.updateCursorOffset(result.newCursorOffset);
  }

  void _commitEditingCell({
    bool advanceDown = false,

    bool advanceRight = false,
  }) {
    widget.state.autocompleteController.close();

    widget.state.commitEdit(
      advanceDown: advanceDown,

      advanceRight: advanceRight,
    );

    _cellEditFocusNode.unfocus();

    _gridFocusNode.requestFocus();
  }

  void _cancelEditingCell() {
    widget.state.autocompleteController.close();

    widget.state.cancelEdit();

    _cellEditFocusNode.unfocus();

    _gridFocusNode.requestFocus();
  }

  CellCoordinate? _hitTestCoordinate(Offset localOffset) {
    final worksheet = widget.state.activeWorksheet;

    final frozenCols = worksheet.frozenCols;

    final frozenRows = worksheet.frozenRows;

    int col;

    final frozenWidth = worksheet.getColumnOffset(frozenCols);

    if (frozenCols > 0 && localOffset.dx < frozenWidth) {
      col = worksheet.getColumnAtOffset(localOffset.dx);

      if (col >= frozenCols) col = frozenCols - 1;
    } else {
      final targetX = localOffset.dx + _scrollX;

      col = worksheet.getColumnAtOffset(targetX);
    }

    int row;

    final frozenHeight = worksheet.getRowOffset(frozenRows);

    if (frozenRows > 0 && localOffset.dy < frozenHeight) {
      row = worksheet.getRowAtOffset(localOffset.dy);

      if (row >= frozenRows) row = frozenRows - 1;
    } else {
      final targetY = localOffset.dy + _scrollY;

      row = worksheet.getRowAtOffset(targetY);
    }

    if (col < CellCoordinate.maxCols && row < CellCoordinate.maxRows) {
      return worksheet.resolveAnchor(CellCoordinate(row, col));
    }

    return null;
  }

  bool _isPointerOverPicture(Offset localPosition) {
    for (final picture in widget.state.activeWorksheet.pictures) {
      final screenLeft = picture.left - _scrollX;

      final screenTop = picture.top - _scrollY;

      final isSelected = widget.state.selectedPictureId == picture.id;

      final hitRect = Rect.fromLTWH(
        screenLeft,

        screenTop,

        picture.width,

        picture.height,
      ).inflate(isSelected ? 10.0 : 0.0);

      if (hitRect.contains(localPosition)) {
        return true;
      }
    }

    return false;
  }

  bool _isPointerOverChart(Offset localPosition) {
    for (final chart in widget.state.activeWorksheet.charts) {
      final screenLeft = chart.left - _scrollX;

      final screenTop = chart.top - _scrollY;

      final isSelected = widget.state.selectedChartId == chart.id;

      final hitRect = Rect.fromLTWH(
        screenLeft,

        screenTop,

        chart.width,

        chart.height,
      ).inflate(isSelected ? 10.0 : 0.0);

      if (hitRect.contains(localPosition)) {
        return true;
      }
    }

    return false;
  }

  bool _isPointerOverShape(Offset localPosition) {
    for (final shape in widget.state.activeWorksheet.shapes) {
      final screenLeft = shape.left - _scrollX;

      final screenTop = shape.top - _scrollY;

      final isSelected = widget.state.selectedShapeId == shape.id;

      final hitRect = Rect.fromLTWH(
        screenLeft,

        screenTop,

        shape.width,

        shape.height,
      ).inflate(isSelected ? 30.0 : 0.0);

      if (hitRect.contains(localPosition)) {
        return true;
      }
    }

    return false;
  }

  Widget _buildDrawingPreview(Offset p1, Offset p2, ShapeType type) {
    final left = math.min(p1.dx, p2.dx);

    final top = math.min(p1.dy, p2.dy);

    final width = math.max((p2.dx - p1.dx).abs(), SheetShape.minDimension);

    final height = math.max((p2.dy - p1.dy).abs(), SheetShape.minDimension);

    final previewShape = SheetShape.fromDrag(
      id: 'preview',

      type: type,

      x1: p1.dx,

      y1: p1.dy,

      x2: p2.dx,

      y2: p2.dy,

      fillColor: 0x334A90E2,

      borderColor: 0xFF1B365D,

      borderWidth: 1.5,
    );

    return Positioned(
      left: left,

      top: top,

      width: width,

      height: height,

      child: IgnorePointer(
        child: CustomPaint(
          size: Size(width, height),

          painter: SheetShapePainter(shape: previewShape),
        ),
      ),
    );
  }

  Rect _getCellRect(CellCoordinate coord) {
    final worksheet = widget.state.activeWorksheet;

    final mergedRange = worksheet.getMergedRange(coord);

    final startCol = mergedRange != null ? mergedRange.leftCol : coord.col;

    final endCol = mergedRange != null ? mergedRange.rightCol : coord.col;

    final startRow = mergedRange != null ? mergedRange.topRow : coord.row;

    final endRow = mergedRange != null ? mergedRange.bottomRow : coord.row;

    final x = worksheet.getColumnOffset(startCol);

    double width = 0;

    for (int c = startCol; c <= endCol; c++) {
      width += worksheet.getColumnWidth(c);
    }

    final y = worksheet.getRowOffset(startRow);

    double height = 0;

    for (int r = startRow; r <= endRow; r++) {
      height += worksheet.getRowHeight(r);
    }

    final offsetX = startCol < worksheet.frozenCols ? x : x - _scrollX;

    final offsetY = startRow < worksheet.frozenRows ? y : y - _scrollY;

    return Rect.fromLTWH(offsetX, offsetY, width, height);
  }

  @override
  Widget build(BuildContext context) {
    final worksheet = widget.state.activeWorksheet;

    // Total virtual dimensions: at least 1,000 cols and 1,000 rows, or beyond if populated

    final maxCols = (worksheet.maxPopulatedCol + 100).clamp(
      1000,

      CellCoordinate.maxCols,
    );

    final maxRows = (worksheet.maxPopulatedRow + 100).clamp(
      1000,

      CellCoordinate.maxRows,
    );

    final totalWidth = worksheet.getColumnOffset(maxCols);

    final totalHeight = worksheet.getRowOffset(maxRows);

    return LayoutBuilder(
      builder: (context, constraints) {
        const double kScrollbarSize = 14.0;

        final hasHeadings = worksheet.showHeadings;

        final rowHeaderWidth = hasHeadings ? AppDimensions.rowHeaderWidth : 0.0;

        final columnHeaderHeight = hasHeadings
            ? AppDimensions.columnHeaderHeight
            : 0.0;

        final bodyWidth = constraints.maxWidth - rowHeaderWidth;

        final bodyHeight = constraints.maxHeight - columnHeaderHeight;

        final canvasWidth = (bodyWidth - kScrollbarSize).clamp(
          1.0,

          double.infinity,
        );

        final canvasHeight = (bodyHeight - kScrollbarSize).clamp(
          1.0,

          double.infinity,
        );

        final zoomFactor = worksheet.zoomFactor;

        final logicalCanvasWidth = canvasWidth / zoomFactor;

        final logicalCanvasHeight = canvasHeight / zoomFactor;

        _lastViewportWidth = logicalCanvasWidth;

        _lastViewportHeight = logicalCanvasHeight;

        widget.state.updateGridViewportSize(
          width: logicalCanvasWidth,

          height: logicalCanvasHeight,
        );

        final activeCellCoord = widget.state.selection.primaryCell;

        final activeCellRect = _getCellRect(activeCellCoord);

        final activeCell = worksheet.getCell(activeCellCoord);

        return Container(
          color: AppColors.canvasWhite,

          child: Column(
            children: [
              // Header Row: Top-Left Corner Box + Column Headers + Scrollbar Top-Right Spacer

              Row(
                children: [
                  // Select All Corner Box

                  InkWell(
                    onTap: widget.state.selectAll,

                    child: Container(
                      width: rowHeaderWidth,

                      height: columnHeaderHeight,

                      decoration: const BoxDecoration(
                        color: AppColors.recessedChrome,

                        border: Border(
                          right: BorderSide(
                            color: AppColors.neutralBorder,

                            width: 1,
                          ),

                          bottom: BorderSide(
                            color: AppColors.neutralBorder,

                            width: 1,
                          ),
                        ),
                      ),

                      alignment: Alignment.center,

                      child: CustomPaint(
                        size: const Size(10, 10),

                        painter: _SelectAllCornerPainter(),
                      ),
                    ),
                  ),

                  // Synchronized Column Header Strip
                  Expanded(
                    child: ClipRect(
                      child: Align(
                        alignment: Alignment.topLeft,

                        child: Transform.scale(
                          scaleX: zoomFactor,

                          alignment: Alignment.topLeft,

                          child: SizedBox(
                            width: logicalCanvasWidth,

                            height: columnHeaderHeight,

                            child: Listener(
                              onPointerSignal: (event) {
                                if (event is PointerScrollEvent) {
                                  _handlePointerScroll(event);
                                }
                              },

                              child: ColumnHeaderStrip(
                                state: widget.state,

                                scrollX: _scrollX,

                                viewportWidth: logicalCanvasWidth,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Top-Right spacer matching vertical scrollbar width
                  Container(
                    width: kScrollbarSize,

                    height: columnHeaderHeight,

                    decoration: const BoxDecoration(
                      color: AppColors.recessedChrome,

                      border: Border(
                        bottom: BorderSide(
                          color: AppColors.neutralBorder,

                          width: 1,
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              // Body: Sticky Row Headers + Virtualized Canvas + Dedicated Interactive Scrollbars
              Expanded(
                child: Row(
                  children: [
                    // Synchronized Row Header Strip

                    Padding(
                      padding: const EdgeInsets.only(bottom: kScrollbarSize),

                      child: SizedBox(
                        width: rowHeaderWidth,

                        height: canvasHeight,

                        child: ClipRect(
                          child: Align(
                            alignment: Alignment.topLeft,

                            child: Transform.scale(
                              scaleY: zoomFactor,

                              alignment: Alignment.topLeft,

                              child: SizedBox(
                                width: rowHeaderWidth,

                                height: logicalCanvasHeight,

                                child: Listener(
                                  onPointerSignal: (event) {
                                    if (event is PointerScrollEvent) {
                                      _handlePointerScroll(event);
                                    }
                                  },

                                  child: RowHeaderStrip(
                                    state: widget.state,

                                    scrollY: _scrollY,

                                    viewportHeight: logicalCanvasHeight,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                    // Grid Body Viewport
                    Expanded(
                      child: Stack(
                        children: [
                          // 1. Custom Canvas Layer (Pinned to viewport dimensions)

                          Positioned(
                            left: 0,

                            top: 0,

                            width: canvasWidth,

                            height: canvasHeight,

                            child: ClipRect(
                              child: Align(
                                alignment: Alignment.topLeft,

                                child: Transform.scale(
                                  scale: zoomFactor,

                                  alignment: Alignment.topLeft,

                                  child: SizedBox(
                                    width: logicalCanvasWidth,

                                    height: logicalCanvasHeight,

                                    child: Focus(
                                      focusNode: _gridFocusNode,

                                      autofocus: true,

                                      onKeyEvent: (node, event) {
                                        if (event is! KeyDownEvent) {
                                          return KeyEventResult.ignored;
                                        }

                                        // Chart Selection Hotkeys (Delete, Escape)

                                        if (widget.state.selectedChartId !=
                                                null &&
                                            !widget.state.isEditing) {
                                          if (event.logicalKey ==
                                                  LogicalKeyboardKey.delete ||
                                              event.logicalKey ==
                                                  LogicalKeyboardKey
                                                      .backspace) {
                                            widget.state.deleteChart(
                                              widget.state.selectedChartId!,
                                            );

                                            return KeyEventResult.handled;
                                          }

                                          if (event.logicalKey ==
                                              LogicalKeyboardKey.escape) {
                                            widget.state.selectChart(null);

                                            return KeyEventResult.handled;
                                          }
                                        }

                                        // Picture Selection Hotkeys (Delete, Escape)

                                        if (widget.state.selectedPictureId !=
                                                null &&
                                            !widget.state.isEditing) {
                                          if (event.logicalKey ==
                                                  LogicalKeyboardKey.delete ||
                                              event.logicalKey ==
                                                  LogicalKeyboardKey
                                                      .backspace) {
                                            widget.state.deletePicture(
                                              widget.state.selectedPictureId!,
                                            );

                                            return KeyEventResult.handled;
                                          }

                                          if (event.logicalKey ==
                                              LogicalKeyboardKey.escape) {
                                            widget.state.selectPicture(null);

                                            return KeyEventResult.handled;
                                          }
                                        }

                                        if (event.logicalKey ==
                                            LogicalKeyboardKey.f2) {
                                          if (!widget.state.isEditing) {
                                            _startEditingCell();
                                          }

                                          return KeyEventResult.handled;
                                        }

                                        if (event.logicalKey ==
                                            LogicalKeyboardKey.escape) {
                                          if (widget.state.isEditing) {
                                            _cancelEditingCell();

                                            return KeyEventResult.handled;
                                          }
                                        }

                                        if (widget.state.isEditing) {
                                          if (event.logicalKey ==
                                              LogicalKeyboardKey.enter) {
                                            _commitEditingCell(
                                              advanceDown: true,
                                            );

                                            return KeyEventResult.handled;
                                          }

                                          if (event.logicalKey ==
                                              LogicalKeyboardKey.tab) {
                                            _commitEditingCell(
                                              advanceRight: true,
                                            );

                                            return KeyEventResult.handled;
                                          }

                                          if (event.logicalKey ==
                                              LogicalKeyboardKey.backspace) {
                                            final curr =
                                                widget.state.editingText;

                                            if (curr.isNotEmpty) {
                                              final updated = curr.substring(
                                                0,

                                                curr.length - 1,
                                              );

                                              widget.state.updateEditingText(
                                                updated,
                                              );

                                              _cellEditController.text =
                                                  updated;

                                              _cellEditController.selection =
                                                  TextSelection.fromPosition(
                                                    TextPosition(
                                                      offset: updated.length,
                                                    ),
                                                  );
                                            }

                                            return KeyEventResult.handled;
                                          }

                                          final char = _getPrintableCharacter(
                                            event,
                                          );

                                          if (char != null) {
                                            final updated =
                                                widget.state.editingText + char;

                                            widget.state.updateEditingText(
                                              updated,
                                            );

                                            _cellEditController.text = updated;

                                            _cellEditController.selection =
                                                TextSelection.fromPosition(
                                                  TextPosition(
                                                    offset: updated.length,
                                                  ),
                                                );

                                            return KeyEventResult.handled;
                                          }
                                        } else {
                                          final char = _getPrintableCharacter(
                                            event,
                                          );

                                          if (char != null) {
                                            _startEditingCell(char);

                                            return KeyEventResult.handled;
                                          }
                                        }

                                        return KeyEventResult.ignored;
                                      },

                                      child: Listener(
                                        behavior: HitTestBehavior.opaque,

                                        onPointerSignal: (event) {
                                          if (event is PointerScrollEvent) {
                                            _handlePointerScroll(event);
                                          }
                                        },

                                        onPointerDown: (event) {
                                          if (event.kind ==
                                              PointerDeviceKind.touch) {
                                            _touchPointers[event.pointer] =
                                                event.localPosition;
                                            _touchLastPos = event.localPosition;
                                            _isTouchPanning = false;

                                            if (_touchPointers.length == 1) {
                                              _touchStartPos =
                                                  event.localPosition;

                                              final handle =
                                                  _hitTestSelectionHandle(
                                                    event.localPosition,
                                                  );
                                              if (handle != null) {
                                                _activeTouchHandle = handle;
                                                final range = widget
                                                    .state
                                                    .selection
                                                    .activeRange;
                                                if (handle ==
                                                    _TouchSelectionHandle
                                                        .bottomRight) {
                                                  _touchHandleAnchorCoord =
                                                      CellCoordinate(
                                                        range.topRow,
                                                        range.leftCol,
                                                      );
                                                } else {
                                                  _touchHandleAnchorCoord =
                                                      CellCoordinate(
                                                        range.bottomRow,
                                                        range.rightCol,
                                                      );
                                                }
                                                _longPressTimer?.cancel();
                                                _gridFocusNode.requestFocus();
                                                return;
                                              }
                                              _activeTouchHandle = null;
                                              _touchHandleAnchorCoord = null;

                                              final coord = _hitTestCoordinate(
                                                event.localPosition,
                                              );
                                              if (coord != null) {
                                                _longPressTimer?.cancel();
                                                _longPressTimer = Timer(
                                                  const Duration(
                                                    milliseconds: 550,
                                                  ),
                                                  () {
                                                    if (mounted &&
                                                        _touchPointers.length ==
                                                            1 &&
                                                        !_isTouchPanning) {
                                                      MobileCellContextMenu.show(
                                                        context,
                                                        state: widget.state,
                                                      );
                                                    }
                                                  },
                                                );
                                              }
                                            } else if (_touchPointers.length ==
                                                2) {
                                              _longPressTimer?.cancel();
                                              _activeTouchHandle = null;
                                              _touchHandleAnchorCoord = null;
                                              final p = _touchPointers.values
                                                  .toList();
                                              _initialPinchDistance =
                                                  (p[0] - p[1]).distance;
                                              _initialZoomOnPinch = widget
                                                  .state
                                                  .activeWorksheet
                                                  .zoomFactor;
                                            }
                                          }

                                          if (widget.state.drawingShapeType !=
                                              null) {
                                            _shapeDrawingStart =
                                                event.localPosition;

                                            _shapeDrawingCurrent =
                                                event.localPosition;

                                            _panStartCoord = null;

                                            _gridFocusNode.requestFocus();

                                            setState(() {});

                                            return;
                                          }

                                          if (_isPointerOverPicture(
                                                event.localPosition,
                                              ) ||
                                              _isPointerOverChart(
                                                event.localPosition,
                                              ) ||
                                              _isPointerOverShape(
                                                event.localPosition,
                                              )) {
                                            _panStartCoord = null;

                                            _gridFocusNode.requestFocus();

                                            return;
                                          }

                                          final coord = _hitTestCoordinate(
                                            event.localPosition,
                                          );

                                          if (coord != null) {
                                            final isCtrl =
                                                HardwareKeyboard
                                                    .instance
                                                    .isControlPressed ||
                                                HardwareKeyboard
                                                    .instance
                                                    .isMetaPressed;

                                            if (isCtrl) {
                                              final link = worksheet
                                                  .getHyperlink(coord);

                                              if (link != null) {
                                                widget.state.openHyperlink(
                                                  link.url,
                                                );

                                                _gridFocusNode.requestFocus();

                                                return;
                                              }
                                            }

                                            final now = DateTime.now();

                                            final isDoubleTap =
                                                _lastTapCoord == coord &&
                                                now.difference(_lastTapTime) <
                                                    const Duration(
                                                      milliseconds: 500,
                                                    );

                                            _lastTapTime = now;

                                            _lastTapCoord = coord;

                                            if (widget.state.isEditing &&
                                                widget.state.editingText
                                                    .startsWith('=')) {
                                              final text =
                                                  widget.state.editingText;
                                              final endsWithOp =
                                                  text.endsWith('(') ||
                                                  text.endsWith(',') ||
                                                  text.endsWith('+') ||
                                                  text.endsWith('-') ||
                                                  text.endsWith('*') ||
                                                  text.endsWith('/') ||
                                                  text.endsWith('=') ||
                                                  text.endsWith(':');
                                              if (endsWithOp || text == '=') {
                                                final refStr = coord.toA1();
                                                final newText = '$text$refStr';
                                                widget.state.updateEditingText(
                                                  newText,
                                                  newText.length,
                                                );
                                                _formulaRefStartCoord = coord;
                                                _panStartCoord = null;
                                                _gridFocusNode.requestFocus();
                                                return;
                                              }
                                            }

                                            if (widget.state.isEditing &&
                                                coord !=
                                                    widget
                                                        .state
                                                        .selection
                                                        .primaryCell) {
                                              _commitEditingCell();
                                            }

                                            widget.state.selectCell(coord);

                                            _panStartCoord = coord;

                                            if (isDoubleTap) {
                                              _startEditingCell();
                                            }
                                          }

                                          _gridFocusNode.requestFocus();
                                        },

                                        onPointerMove: (event) {
                                          if (event.kind ==
                                              PointerDeviceKind.touch) {
                                            _touchPointers[event.pointer] =
                                                event.localPosition;

                                            if (_activeTouchHandle != null &&
                                                _touchHandleAnchorCoord !=
                                                    null) {
                                              _longPressTimer?.cancel();
                                              final coord = _hitTestCoordinate(
                                                event.localPosition,
                                              );
                                              if (coord != null) {
                                                widget.state.selectRange(
                                                  CellRange(
                                                    _touchHandleAnchorCoord!,
                                                    coord,
                                                  ),
                                                );
                                              }
                                              return;
                                            }

                                            if (_formulaRefStartCoord != null &&
                                                widget.state.isEditing) {
                                              final coord = _hitTestCoordinate(
                                                event.localPosition,
                                              );
                                              if (coord != null &&
                                                  coord !=
                                                      _formulaRefStartCoord) {
                                                final text =
                                                    widget.state.editingText;
                                                final startA1 =
                                                    _formulaRefStartCoord!
                                                        .toA1();
                                                final regex = RegExp(
                                                  '$startA1(:[A-Z]+[0-9]+)?\$',
                                                );
                                                if (regex.hasMatch(text)) {
                                                  final newText = text
                                                      .replaceFirst(
                                                        regex,
                                                        '$startA1:${coord.toA1()}',
                                                      );
                                                  widget.state
                                                      .updateEditingText(
                                                        newText,
                                                        newText.length,
                                                      );
                                                }
                                              }
                                              return;
                                            }

                                            if (ResponsiveBreakpoints.isMobile(
                                                  context,
                                                ) &&
                                                _touchPointers.length == 1 &&
                                                _touchStartPos != null) {
                                              final moveDistance =
                                                  (event.localPosition -
                                                          _touchStartPos!)
                                                      .distance;
                                              if (moveDistance > 8) {
                                                _longPressTimer?.cancel();
                                              }

                                              if (_touchLastPos != null &&
                                                  widget
                                                          .state
                                                          .drawingShapeType ==
                                                      null) {
                                                final dx =
                                                    event.localPosition.dx -
                                                    _touchLastPos!.dx;
                                                final dy =
                                                    event.localPosition.dy -
                                                    _touchLastPos!.dy;
                                                _touchLastPos =
                                                    event.localPosition;

                                                if (!_isTouchPanning &&
                                                    moveDistance > 8.0) {
                                                  _isTouchPanning = true;
                                                }

                                                if (_isTouchPanning) {
                                                  final zoomFactor = widget
                                                      .state
                                                      .activeWorksheet
                                                      .zoomFactor;
                                                  if (_horizontalScrollController
                                                      .hasClients) {
                                                    final targetX =
                                                        (_horizontalScrollController
                                                                    .offset -
                                                                dx * zoomFactor)
                                                            .clamp(
                                                              0.0,
                                                              _horizontalScrollController
                                                                  .position
                                                                  .maxScrollExtent,
                                                            );
                                                    _horizontalScrollController
                                                        .jumpTo(targetX);
                                                  }
                                                  if (_verticalScrollController
                                                      .hasClients) {
                                                    final targetY =
                                                        (_verticalScrollController
                                                                    .offset -
                                                                dy * zoomFactor)
                                                            .clamp(
                                                              0.0,
                                                              _verticalScrollController
                                                                  .position
                                                                  .maxScrollExtent,
                                                            );
                                                    _verticalScrollController
                                                        .jumpTo(targetY);
                                                  }
                                                  return;
                                                }
                                              }
                                            } else if (_touchPointers.length >=
                                                2) {
                                              _longPressTimer?.cancel();
                                              final p = _touchPointers.values
                                                  .toList();
                                              final currentDistance =
                                                  (p[0] - p[1]).distance;
                                              if (_initialPinchDistance > 10 &&
                                                  (currentDistance -
                                                              _initialPinchDistance)
                                                          .abs() >
                                                      15) {
                                                final scale =
                                                    currentDistance /
                                                    _initialPinchDistance;
                                                final newZoom =
                                                    (_initialZoomOnPinch *
                                                            scale)
                                                        .clamp(0.5, 2.5);
                                                widget.state.setZoomFactor(
                                                  newZoom,
                                                );
                                                return;
                                              } else if (_touchLastPos !=
                                                  null) {
                                                final mid = Offset(
                                                  (p[0].dx + p[1].dx) / 2,
                                                  (p[0].dy + p[1].dy) / 2,
                                                );
                                                final dx =
                                                    mid.dx - _touchLastPos!.dx;
                                                final dy =
                                                    mid.dy - _touchLastPos!.dy;
                                                _touchLastPos = mid;
                                                final zoomFactor = widget
                                                    .state
                                                    .activeWorksheet
                                                    .zoomFactor;
                                                if (_horizontalScrollController
                                                    .hasClients) {
                                                  final targetX =
                                                      (_horizontalScrollController
                                                                  .offset -
                                                              dx * zoomFactor)
                                                          .clamp(
                                                            0.0,
                                                            _horizontalScrollController
                                                                .position
                                                                .maxScrollExtent,
                                                          );
                                                  _horizontalScrollController
                                                      .jumpTo(targetX);
                                                }
                                                if (_verticalScrollController
                                                    .hasClients) {
                                                  final targetY =
                                                      (_verticalScrollController
                                                                  .offset -
                                                              dy * zoomFactor)
                                                          .clamp(
                                                            0.0,
                                                            _verticalScrollController
                                                                .position
                                                                .maxScrollExtent,
                                                          );
                                                  _verticalScrollController
                                                      .jumpTo(targetY);
                                                }
                                                return;
                                              }
                                            }
                                          }

                                          if (_shapeDrawingStart != null) {
                                            setState(() {
                                              _shapeDrawingCurrent =
                                                  event.localPosition;
                                            });

                                            return;
                                          }

                                          if (_panStartCoord != null) {
                                            final coord = _hitTestCoordinate(
                                              event.localPosition,
                                            );

                                            if (coord != null &&
                                                coord != _panStartCoord) {
                                              widget.state.extendSelection(
                                                coord,
                                              );
                                            }
                                          }
                                        },

                                        onPointerUp: (event) {
                                          if (event.kind ==
                                              PointerDeviceKind.touch) {
                                            _touchPointers.remove(
                                              event.pointer,
                                            );
                                            if (_touchPointers.isEmpty) {
                                              _longPressTimer?.cancel();
                                              _touchStartPos = null;
                                              _touchLastPos = null;
                                              _isTouchPanning = false;
                                              _activeTouchHandle = null;
                                              _touchHandleAnchorCoord = null;
                                              _formulaRefStartCoord = null;
                                            }
                                          }

                                          if (_shapeDrawingStart != null) {
                                            final start = _shapeDrawingStart!;

                                            final end =
                                                _shapeDrawingCurrent ?? start;

                                            final startCanvasX =
                                                start.dx + _scrollX;

                                            final startCanvasY =
                                                start.dy + _scrollY;

                                            final endCanvasX =
                                                end.dx + _scrollX;

                                            final endCanvasY =
                                                end.dy + _scrollY;

                                            final dx =
                                                (endCanvasX - startCanvasX)
                                                    .abs();

                                            final dy =
                                                (endCanvasY - startCanvasY)
                                                    .abs();

                                            if (dx >= 5.0 || dy >= 5.0) {
                                              final shape = SheetShape.fromDrag(
                                                id: 'shape_${DateTime.now().microsecondsSinceEpoch}',

                                                type: widget
                                                    .state
                                                    .drawingShapeType!,

                                                x1: startCanvasX,

                                                y1: startCanvasY,

                                                x2: endCanvasX,

                                                y2: endCanvasY,
                                              );

                                              widget.state.insertShape(shape);
                                            } else {
                                              widget.state.setDrawingShapeType(
                                                null,
                                              );
                                            }

                                            _shapeDrawingStart = null;

                                            _shapeDrawingCurrent = null;

                                            setState(() {});

                                            return;
                                          }

                                          _panStartCoord = null;
                                        },

                                        onPointerCancel: (event) {
                                          if (event.kind ==
                                              PointerDeviceKind.touch) {
                                            _touchPointers.remove(
                                              event.pointer,
                                            );
                                            if (_touchPointers.isEmpty) {
                                              _longPressTimer?.cancel();
                                              _touchStartPos = null;
                                              _touchLastPos = null;
                                              _isTouchPanning = false;
                                              _activeTouchHandle = null;
                                              _touchHandleAnchorCoord = null;
                                              _formulaRefStartCoord = null;
                                            }
                                          }

                                          if (_shapeDrawingStart != null) {
                                            _shapeDrawingStart = null;

                                            _shapeDrawingCurrent = null;

                                            widget.state.setDrawingShapeType(
                                              null,
                                            );

                                            setState(() {});
                                          }

                                          _panStartCoord = null;
                                        },

                                        child: MouseRegion(
                                          cursor:
                                              widget.state.drawingShapeType !=
                                                  null
                                              ? SystemMouseCursors.precise
                                              : MouseCursor.defer,

                                          child: Stack(
                                            children: [
                                              // Grid Background & Text Painter

                                              CustomPaint(
                                                size: Size(
                                                  logicalCanvasWidth,

                                                  logicalCanvasHeight,
                                                ),

                                                painter: GridPainter(
                                                  worksheet: worksheet,

                                                  scrollX: _scrollX,

                                                  scrollY: _scrollY,

                                                  viewportWidth:
                                                      logicalCanvasWidth,

                                                  viewportHeight:
                                                      logicalCanvasHeight,

                                                  showGridlines:
                                                      worksheet.showGridlines,

                                                  traceCoordinates: widget
                                                      .state
                                                      .formulaTraceCoordinates,

                                                  selectedCoordinate: widget
                                                      .state
                                                      .formulaTraceOrigin,

                                                  traceTowardsSelection: widget
                                                      .state
                                                      .traceTowardsSelection,

                                                  findMatches:
                                                      widget.state.findMatches,

                                                  currentFindMatch: widget
                                                      .state
                                                      .currentFindMatch,
                                                ),
                                              ),

                                              // Selection Ring & Autofill Painter
                                              CustomPaint(
                                                size: Size(
                                                  logicalCanvasWidth,

                                                  logicalCanvasHeight,
                                                ),

                                                painter: SelectionPainter(
                                                  worksheet: worksheet,

                                                  selection:
                                                      widget.state.selection,

                                                  scrollX: _scrollX,

                                                  scrollY: _scrollY,

                                                  formulaReferences: widget
                                                      .state
                                                      .activeFormulaReferences,

                                                  isTouchMode:
                                                      ResponsiveBreakpoints.isMobile(
                                                        context,
                                                      ),
                                                ),
                                              ),

                                              // Floating Worksheet Charts Layer
                                              for (final chart
                                                  in worksheet.charts) ...[
                                                SheetChartItemWidget(
                                                  key: ValueKey(chart.id),

                                                  state: widget.state,

                                                  chart: chart,

                                                  isSelected:
                                                      widget
                                                          .state
                                                          .selectedChartId ==
                                                      chart.id,

                                                  scrollX: _scrollX,

                                                  scrollY: _scrollY,
                                                ),
                                              ],

                                              // Floating Worksheet Pictures Layer
                                              for (final picture
                                                  in worksheet.pictures) ...[
                                                SheetPictureItemWidget(
                                                  key: ValueKey(picture.id),

                                                  state: widget.state,

                                                  picture: picture,

                                                  isSelected:
                                                      widget
                                                          .state
                                                          .selectedPictureId ==
                                                      picture.id,

                                                  scrollX: _scrollX,

                                                  scrollY: _scrollY,
                                                ),
                                              ],

                                              // Floating Worksheet Shapes Layer
                                              for (final shape
                                                  in worksheet.shapes) ...[
                                                SheetShapeItemWidget(
                                                  key: ValueKey(shape.id),

                                                  state: widget.state,

                                                  shape: shape,

                                                  isSelected:
                                                      widget
                                                          .state
                                                          .selectedShapeId ==
                                                      shape.id,

                                                  scrollX: _scrollX,

                                                  scrollY: _scrollY,
                                                ),
                                              ],

                                              // Live Shape Drawing Preview Overlay
                                              if (_shapeDrawingStart != null &&
                                                  _shapeDrawingCurrent !=
                                                      null &&
                                                  widget
                                                          .state
                                                          .drawingShapeType !=
                                                      null) ...[
                                                _buildDrawingPreview(
                                                  _shapeDrawingStart!,

                                                  _shapeDrawingCurrent!,

                                                  widget
                                                      .state
                                                      .drawingShapeType!,
                                                ),
                                              ],

                                              // In-Grid Text Editing Overlay
                                              if (widget.state.isEditing &&
                                                  activeCellRect.right > 0 &&
                                                  activeCellRect.left <
                                                      logicalCanvasWidth &&
                                                  activeCellRect.bottom > 0 &&
                                                  activeCellRect.top <
                                                      logicalCanvasHeight)
                                                Positioned(
                                                  left: activeCellRect.left,

                                                  top: activeCellRect.top,

                                                  width: activeCellRect.width,

                                                  height: activeCellRect.height,

                                                  child: _InGridCellEditor(
                                                    controller:
                                                        _cellEditController,

                                                    focusNode:
                                                        _cellEditFocusNode,

                                                    style:
                                                        activeCell?.style ??
                                                        CellStyle.defaultStyle,

                                                    onChanged: (text) {
                                                      final offset =
                                                          _cellEditController
                                                                  .selection
                                                                  .baseOffset >=
                                                              0
                                                          ? _cellEditController
                                                                .selection
                                                                .baseOffset
                                                          : text.length;

                                                      widget.state
                                                          .updateEditingText(
                                                            text,
                                                            offset,
                                                          );
                                                    },

                                                    onCommit: () =>
                                                        _commitEditingCell(
                                                          advanceDown: true,
                                                        ),
                                                  ),
                                                ),

                                              // Formula AutoComplete Dropdown & Argument Assistance (Single instance, anchored to active editing cell)
                                              if (widget.state.isEditing &&
                                                  activeCellRect.right > 0 &&
                                                  activeCellRect.left <
                                                      logicalCanvasWidth &&
                                                  activeCellRect.bottom > 0 &&
                                                  activeCellRect.top <
                                                      logicalCanvasHeight) ...[
                                                () {
                                                  final autocomplete = widget
                                                      .state
                                                      .autocompleteController;

                                                  const double
                                                  dropdownMaxHeight = 260.0;

                                                  final double dropdownWidth =
                                                      math.min(
                                                        math.max(
                                                          340.0,
                                                          activeCellRect.width,
                                                        ),

                                                        logicalCanvasWidth -
                                                            8.0,
                                                      );

                                                  final double dropdownLeft =
                                                      activeCellRect.left.clamp(
                                                        4.0,

                                                        math.max(
                                                          4.0,
                                                          logicalCanvasWidth -
                                                              dropdownWidth -
                                                              4.0,
                                                        ),
                                                      );

                                                  final double spaceBelow =
                                                      logicalCanvasHeight -
                                                      activeCellRect.bottom;

                                                  final double spaceAbove =
                                                      activeCellRect.top;

                                                  final bool hasHints =
                                                      autocomplete
                                                          .hasArgumentContext;

                                                  final bool hasSugg =
                                                      autocomplete
                                                          .hasSuggestions;

                                                  final double estimatedHeight =
                                                      hasSugg
                                                      ? (hasHints
                                                            ? (dropdownMaxHeight +
                                                                  65.0)
                                                            : dropdownMaxHeight)
                                                      : 65.0;

                                                  final bool showAbove =
                                                      (spaceBelow <
                                                          estimatedHeight &&
                                                      spaceAbove > spaceBelow);

                                                  final double dropdownTop =
                                                      showAbove
                                                      ? math.max(
                                                          4.0,
                                                          activeCellRect.top -
                                                              estimatedHeight -
                                                              2.0,
                                                        )
                                                      : activeCellRect.bottom +
                                                            2.0;

                                                  return Positioned(
                                                    left: dropdownLeft,

                                                    top: dropdownTop,

                                                    width: dropdownWidth,

                                                    child: ListenableBuilder(
                                                      listenable: autocomplete,

                                                      builder: (context, _) {
                                                        if (!autocomplete
                                                            .isOpen) {
                                                          return const SizedBox.shrink();
                                                        }

                                                        return Column(
                                                          mainAxisSize:
                                                              MainAxisSize.min,

                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .stretch,

                                                          children: [
                                                            if (autocomplete
                                                                .hasArgumentContext)
                                                              FormulaArgumentHintCard(
                                                                contextData:
                                                                    autocomplete
                                                                        .argumentContext!,
                                                              ),

                                                            if (autocomplete
                                                                .hasSuggestions) ...[
                                                              if (autocomplete
                                                                  .hasArgumentContext)
                                                                const SizedBox(
                                                                  height: 2,
                                                                ),

                                                              ConstrainedBox(
                                                                constraints:
                                                                    const BoxConstraints(
                                                                      maxHeight:
                                                                          dropdownMaxHeight,
                                                                    ),

                                                                child: FormulaAutocompleteDropdown(
                                                                  suggestions:
                                                                      autocomplete
                                                                          .suggestions,

                                                                  selectedIndex:
                                                                      autocomplete
                                                                          .selectedIndex,

                                                                  maxHeight:
                                                                      dropdownMaxHeight,

                                                                  onSelect: (meta) {
                                                                    final text =
                                                                        _cellEditController
                                                                            .text
                                                                            .isNotEmpty
                                                                        ? _cellEditController
                                                                              .text
                                                                        : widget
                                                                              .state
                                                                              .editingText;

                                                                    final offset =
                                                                        _cellEditController.selection.baseOffset >=
                                                                            0
                                                                        ? _cellEditController
                                                                              .selection
                                                                              .baseOffset
                                                                        : (widget.state.cursorOffset ??
                                                                              text.length);

                                                                    final service =
                                                                        autocomplete
                                                                            .getService();

                                                                    final result =
                                                                        service.buildInsertionText(
                                                                          text,

                                                                          offset,

                                                                          meta.name,
                                                                        );

                                                                    _cellEditController
                                                                        .value = TextEditingValue(
                                                                      text: result
                                                                          .newText,

                                                                      selection: TextSelection.collapsed(
                                                                        offset:
                                                                            result.newCursorOffset,
                                                                      ),
                                                                    );

                                                                    widget.state
                                                                        .updateEditingText(
                                                                          result
                                                                              .newText,
                                                                        );

                                                                    widget.state
                                                                        .updateCursorOffset(
                                                                          result
                                                                              .newCursorOffset,
                                                                        );
                                                                  },
                                                                ),
                                                              ),
                                                            ],
                                                          ],
                                                        );
                                                      },
                                                    ),
                                                  );
                                                }(),
                                              ],

                                              // Floating Cell Hyperlink Preview Card
                                              if (!widget.state.isEditing &&
                                                  widget
                                                          .state
                                                          .selectedChartId ==
                                                      null &&
                                                  widget
                                                          .state
                                                          .selectedPictureId ==
                                                      null &&
                                                  widget
                                                          .state
                                                          .selectedShapeId ==
                                                      null &&
                                                  widget
                                                          .state
                                                          .drawingShapeType ==
                                                      null) ...[
                                                () {
                                                  final activeCoord = widget
                                                      .state
                                                      .selection
                                                      .primaryCell;

                                                  final activeLink = worksheet
                                                      .getHyperlink(
                                                        activeCoord,
                                                      );

                                                  if (activeLink != null &&
                                                      activeCellRect.right >
                                                          0 &&
                                                      activeCellRect.left <
                                                          logicalCanvasWidth &&
                                                      activeCellRect.bottom >
                                                          0 &&
                                                      activeCellRect.top <
                                                          logicalCanvasHeight) {
                                                    return CellHyperlinkPreviewCard(
                                                      state: widget.state,

                                                      hyperlink: activeLink,

                                                      cellRect: activeCellRect,
                                                    );
                                                  }

                                                  return const SizedBox.shrink();
                                                }(),

                                                // Floating Cell Note Preview Card
                                                () {
                                                  final activeCoord = widget
                                                      .state
                                                      .selection
                                                      .primaryCell;

                                                  final activeNote = worksheet
                                                      .getNote(activeCoord);

                                                  if (activeNote != null &&
                                                      widget.state
                                                          .isNoteVisible(
                                                            worksheet.id,

                                                            activeCoord,
                                                          ) &&
                                                      activeCellRect.right >
                                                          0 &&
                                                      activeCellRect.left <
                                                          logicalCanvasWidth &&
                                                      activeCellRect.bottom >
                                                          0 &&
                                                      activeCellRect.top <
                                                          logicalCanvasHeight) {
                                                    return CellNotePreviewCard(
                                                      state: widget.state,

                                                      note: activeNote,

                                                      cellRect: activeCellRect,
                                                    );
                                                  }

                                                  return const SizedBox.shrink();
                                                }(),

                                                () {
                                                  final activeCoord = widget
                                                      .state
                                                      .selection
                                                      .primaryCell;

                                                  final activeComment =
                                                      worksheet.getComment(
                                                        activeCoord,
                                                      );

                                                  final noteVisible =
                                                      worksheet.getNote(
                                                            activeCoord,
                                                          ) !=
                                                          null &&
                                                      widget.state
                                                          .isNoteVisible(
                                                            worksheet.id,

                                                            activeCoord,
                                                          );

                                                  if (activeComment != null &&
                                                      widget.state
                                                          .isCommentVisible(
                                                            worksheet.id,

                                                            activeCoord,
                                                          ) &&
                                                      activeCellRect.right >
                                                          0 &&
                                                      activeCellRect.left <
                                                          logicalCanvasWidth &&
                                                      activeCellRect.bottom >
                                                          0 &&
                                                      activeCellRect.top <
                                                          logicalCanvasHeight) {
                                                    return CellCommentPreviewCard(
                                                      state: widget.state,

                                                      comment: activeComment,

                                                      cellRect: activeCellRect,

                                                      topOffset: noteVisible
                                                          ? 210
                                                          : 0,
                                                    );
                                                  }

                                                  return const SizedBox.shrink();
                                                }(),

                                                // Data Validation Dropdown Overlay
                                                () {
                                                  final activeCoord = widget
                                                      .state
                                                      .selection
                                                      .primaryCell;

                                                  final valRule = worksheet
                                                      .getValidationRuleForCell(
                                                        activeCoord,
                                                      );

                                                  if (valRule != null &&
                                                      valRule.type ==
                                                          DataValidationType
                                                              .list &&
                                                      valRule
                                                          .listItems
                                                          .isNotEmpty &&
                                                      activeCellRect.right >
                                                          0 &&
                                                      activeCellRect.left <
                                                          logicalCanvasWidth &&
                                                      activeCellRect.bottom >
                                                          0 &&
                                                      activeCellRect.top <
                                                          logicalCanvasHeight) {
                                                    return CellDropdownButton(
                                                      state: widget.state,

                                                      rule: valRule,

                                                      cellRect: activeCellRect,
                                                    );
                                                  }

                                                  return const SizedBox.shrink();
                                                }(),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),

                          // 2. Interactive Vertical Scrollbar
                          Positioned(
                            top: 0,

                            right: 0,

                            width: kScrollbarSize,

                            height: canvasHeight,

                            child: Scrollbar(
                              controller: _verticalScrollController,

                              thumbVisibility: true,

                              trackVisibility: true,

                              child: SingleChildScrollView(
                                controller: _verticalScrollController,

                                scrollDirection: Axis.vertical,

                                physics: const ClampingScrollPhysics(),

                                child: SizedBox(
                                  height: totalHeight * zoomFactor,

                                  width: kScrollbarSize,
                                ),
                              ),
                            ),
                          ),

                          // 3. Interactive Horizontal Scrollbar
                          Positioned(
                            left: 0,

                            bottom: 0,

                            width: canvasWidth,

                            height: kScrollbarSize,

                            child: Scrollbar(
                              controller: _horizontalScrollController,

                              thumbVisibility: true,

                              trackVisibility: true,

                              child: SingleChildScrollView(
                                controller: _horizontalScrollController,

                                scrollDirection: Axis.horizontal,

                                physics: const ClampingScrollPhysics(),

                                child: SizedBox(
                                  width: totalWidth * zoomFactor,

                                  height: kScrollbarSize,
                                ),
                              ),
                            ),
                          ),

                          // 4. Bottom-Right Corner Box Spacer
                          Positioned(
                            right: 0,

                            bottom: 0,

                            width: kScrollbarSize,

                            height: kScrollbarSize,

                            child: Container(
                              decoration: const BoxDecoration(
                                color: AppColors.recessedChrome,

                                border: Border(
                                  top: BorderSide(
                                    color: AppColors.neutralBorder,

                                    width: 0.5,
                                  ),

                                  left: BorderSide(
                                    color: AppColors.neutralBorder,

                                    width: 0.5,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _InGridCellEditor extends StatelessWidget {
  const _InGridCellEditor({
    required this.controller,

    required this.focusNode,

    this.style = CellStyle.defaultStyle,

    this.onChanged,

    required this.onCommit,
  });

  final TextEditingController controller;

  final FocusNode focusNode;

  final CellStyle style;

  final ValueChanged<String>? onChanged;

  final VoidCallback onCommit;

  @override
  Widget build(BuildContext context) {
    TextAlign textAlign = TextAlign.left;

    if (style.horizontalAlignment == CellHorizontalAlignment.right) {
      textAlign = TextAlign.right;
    } else if (style.horizontalAlignment == CellHorizontalAlignment.center) {
      textAlign = TextAlign.center;
    }

    TextDecoration decoration = TextDecoration.none;

    if (style.isUnderline && style.isStrikethrough) {
      decoration = TextDecoration.combine([
        TextDecoration.underline,

        TextDecoration.lineThrough,
      ]);
    } else if (style.isUnderline) {
      decoration = TextDecoration.underline;
    } else if (style.isStrikethrough) {
      decoration = TextDecoration.lineThrough;
    }

    Alignment alignment = Alignment.centerLeft;

    if (style.horizontalAlignment == CellHorizontalAlignment.center) {
      if (style.verticalAlignment == CellVerticalAlignment.top) {
        alignment = Alignment.topCenter;
      } else if (style.verticalAlignment == CellVerticalAlignment.bottom) {
        alignment = Alignment.bottomCenter;
      } else {
        alignment = Alignment.center;
      }
    } else if (style.horizontalAlignment == CellHorizontalAlignment.right) {
      if (style.verticalAlignment == CellVerticalAlignment.top) {
        alignment = Alignment.topRight;
      } else if (style.verticalAlignment == CellVerticalAlignment.bottom) {
        alignment = Alignment.bottomRight;
      } else {
        alignment = Alignment.centerRight;
      }
    } else {
      if (style.verticalAlignment == CellVerticalAlignment.top) {
        alignment = Alignment.topLeft;
      } else if (style.verticalAlignment == CellVerticalAlignment.bottom) {
        alignment = Alignment.bottomLeft;
      } else {
        alignment = Alignment.centerLeft;
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: style.fillColor != null
            ? Color(style.fillColor!)
            : AppColors.canvasWhite,

        border: Border.all(color: AppColors.primaryContainer, width: 2),
      ),

      padding: const EdgeInsets.symmetric(horizontal: 4),

      alignment: alignment,

      child: Builder(
        builder: (context) {
          final family = AppTypography.resolveFontFamily(style.fontFamily);

          final fallbacks = AppTypography.getFallbacksForFamily(family);

          final isMono = AppTypography.isMonoFamily(family);

          return TextField(
            controller: controller,

            focusNode: focusNode,

            autofocus: true,

            textAlign: textAlign,

            style: TextStyle(
              fontFamily: family,

              fontFamilyFallback: fallbacks,

              fontSize: style.fontSize,

              fontWeight: style.isBold ? FontWeight.w700 : FontWeight.w400,

              fontStyle: style.isItalic ? FontStyle.italic : FontStyle.normal,

              decoration: decoration,

              color: Color(style.textColor),

              fontFeatures: isMono
                  ? const [FontFeature.tabularFigures()]
                  : null,
            ),

            textInputAction: TextInputAction.done,

            onChanged: onChanged,

            onSubmitted: (_) => onCommit(),

            decoration: const InputDecoration(
              isDense: true,

              contentPadding: EdgeInsets.zero,

              border: InputBorder.none,
            ),
          );
        },
      ),
    );
  }
}

class _SelectAllCornerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.textSecondary.withValues(alpha: 0.6)
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
