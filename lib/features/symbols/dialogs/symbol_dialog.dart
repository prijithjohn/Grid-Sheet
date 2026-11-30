import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/cell/cell_coordinate.dart';
import '../../../domain/symbol/spreadsheet_symbol.dart';
import '../../../domain/symbol/symbol_catalog.dart';

/// Interactive modal dialog allowing users to browse, search, and insert
/// Unicode symbols into spreadsheet cells.
class SymbolDialog extends StatefulWidget {
  const SymbolDialog({
    super.key,
    required this.state,
    required this.targetCoordinate,
    this.cursorOffset,
  });

  final WorkbookState state;
  final CellCoordinate targetCoordinate;
  final int? cursorOffset;

  /// Opens the [SymbolDialog], capturing the active cell and cursor offset.
  static Future<void> show(BuildContext context, WorkbookState state) {
    final targetCoord = state.selection.primaryCell;
    final cursor = state.cursorOffset;
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => SymbolDialog(
        state: state,
        targetCoordinate: targetCoord,
        cursorOffset: cursor,
      ),
    );
  }

  @override
  State<SymbolDialog> createState() => _SymbolDialogState();
}

class _SymbolDialogState extends State<SymbolDialog> {
  late final TextEditingController _searchController;
  String _selectedCategory = SymbolCatalog.categoryAll;
  SpreadsheetSymbol? _selectedSymbol;
  late List<SpreadsheetSymbol> _filteredSymbols;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _filteredSymbols = SymbolCatalog.filter(
      category: _selectedCategory,
      query: '',
    );
    if (_filteredSymbols.isNotEmpty) {
      _selectedSymbol = _filteredSymbols.first;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onCategoryChanged(String category) {
    setState(() {
      _selectedCategory = category;
      _updateFilteredSymbols();
    });
  }

  void _onSearchChanged(String query) {
    setState(() {
      _updateFilteredSymbols();
    });
  }

  void _updateFilteredSymbols() {
    _filteredSymbols = SymbolCatalog.filter(
      category: _selectedCategory,
      query: _searchController.text,
    );
    if (_selectedSymbol != null &&
        !_filteredSymbols.contains(_selectedSymbol)) {
      _selectedSymbol = _filteredSymbols.isNotEmpty
          ? _filteredSymbols.first
          : null;
    } else if (_selectedSymbol == null && _filteredSymbols.isNotEmpty) {
      _selectedSymbol = _filteredSymbols.first;
    }
  }

  void _handleInsert() {
    if (_selectedSymbol == null) return;
    widget.state.insertSymbol(
      _selectedSymbol!.char,
      targetCoordinate: widget.targetCoordinate,
      cursorOffset: widget.cursorOffset,
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      backgroundColor: AppColors.canvasWhite,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 560),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // -----------------------------------------------------------------
            // Header
            // -----------------------------------------------------------------
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: AppColors.neutralBorder, width: 1),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.emoji_symbols,
                    color: AppColors.primaryContainer,
                    size: 24,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Insert Symbol',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppTypography.uiFontFamily,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.recessedChrome,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: AppColors.neutralBorder),
                    ),
                    child: Text(
                      'Cell: ${widget.targetCoordinate.a1}',
                      style: const TextStyle(
                        fontFamily: AppTypography.monoFontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    splashRadius: 18,
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Cancel',
                  ),
                ],
              ),
            ),

            // -----------------------------------------------------------------
            // Filter Bar: Category Selector & Search
            // -----------------------------------------------------------------
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              child: Row(
                children: [
                  // Category Dropdown
                  Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: AppColors.canvasWhite,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: AppColors.neutralBorder),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedCategory,
                        icon: const Icon(
                          Icons.arrow_drop_down,
                          color: AppColors.textSecondary,
                          size: 20,
                        ),
                        style: const TextStyle(
                          fontFamily: AppTypography.uiFontFamily,
                          fontSize: 13,
                          color: AppColors.textPrimary,
                        ),
                        items: SymbolCatalog.categories.map((cat) {
                          return DropdownMenuItem<String>(
                            value: cat,
                            child: Text(cat),
                          );
                        }).toList(),
                        onChanged: (cat) {
                          if (cat != null) _onCategoryChanged(cat);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Search Field
                  Expanded(
                    child: SizedBox(
                      height: 36,
                      child: TextField(
                        controller: _searchController,
                        onChanged: _onSearchChanged,
                        style: const TextStyle(
                          fontFamily: AppTypography.uiFontFamily,
                          fontSize: 13,
                          color: AppColors.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Search by symbol, name, or code...',
                          hintStyle: const TextStyle(
                            fontFamily: AppTypography.uiFontFamily,
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                          prefixIcon: const Icon(
                            Icons.search,
                            size: 18,
                            color: AppColors.textSecondary,
                          ),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 16),
                                  splashRadius: 14,
                                  onPressed: () {
                                    _searchController.clear();
                                    _onSearchChanged('');
                                  },
                                )
                              : null,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          filled: true,
                          fillColor: AppColors.recessedChrome,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(4),
                            borderSide: const BorderSide(
                              color: AppColors.neutralBorder,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(4),
                            borderSide: const BorderSide(
                              color: AppColors.neutralBorder,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(4),
                            borderSide: const BorderSide(
                              color: AppColors.primaryContainer,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // -----------------------------------------------------------------
            // Symbol Grid
            // -----------------------------------------------------------------
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                decoration: BoxDecoration(
                  color: AppColors.canvasWhite,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: AppColors.neutralBorder),
                ),
                child: _filteredSymbols.isEmpty
                    ? Center(
                        child: Text(
                          'No symbols match "${_searchController.text}"',
                          style: const TextStyle(
                            fontFamily: AppTypography.uiFontFamily,
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.all(8),
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 52,
                              mainAxisExtent: 52,
                              crossAxisSpacing: 6,
                              mainAxisSpacing: 6,
                            ),
                        itemCount: _filteredSymbols.length,
                        itemBuilder: (context, index) {
                          final sym = _filteredSymbols[index];
                          final isSelected = _selectedSymbol == sym;
                          return InkWell(
                            onTap: () {
                              setState(() {
                                _selectedSymbol = sym;
                              });
                            },
                            onDoubleTap: () {
                              setState(() {
                                _selectedSymbol = sym;
                              });
                              _handleInsert();
                            },
                            borderRadius: BorderRadius.circular(4),
                            child: Container(
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.selectionFill
                                    : AppColors.canvasWhite,
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.primaryContainer
                                      : AppColors.gridline,
                                  width: isSelected ? 2 : 1,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                sym.char,
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: isSelected
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: isSelected
                                      ? AppColors.primaryContainer
                                      : AppColors.textPrimary,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),

            // -----------------------------------------------------------------
            // Preview & Metadata Footer
            // -----------------------------------------------------------------
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              decoration: const BoxDecoration(
                color: AppColors.recessedChrome,
                border: Border(
                  top: BorderSide(color: AppColors.neutralBorder, width: 1),
                ),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isNarrow = constraints.maxWidth < 460;
                  final previewAndDesc = Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.canvasWhite,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: AppColors.neutralBorder),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          _selectedSymbol?.char ?? '',
                          style: const TextStyle(
                            fontSize: 26,
                            color: AppColors.primaryContainer,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _selectedSymbol != null
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _selectedSymbol!.name,
                                    style: const TextStyle(
                                      fontFamily: AppTypography.uiFontFamily,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${_selectedSymbol!.category} • ${_selectedSymbol!.unicodeHex}',
                                    style: const TextStyle(
                                      fontFamily: AppTypography.monoFontFamily,
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              )
                            : const Text(
                                'Select a symbol to insert',
                                style: TextStyle(
                                  fontFamily: AppTypography.uiFontFamily,
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                      ),
                    ],
                  );

                  final buttons = Row(
                    mainAxisSize: isNarrow
                        ? MainAxisSize.max
                        : MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.textPrimary,
                          side: const BorderSide(
                            color: AppColors.neutralBorder,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: _selectedSymbol != null
                            ? _handleInsert
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryContainer,
                          foregroundColor: AppColors.canvasWhite,
                          disabledBackgroundColor: AppColors.neutralBorder,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        child: const Text('Insert'),
                      ),
                    ],
                  );

                  if (isNarrow) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        previewAndDesc,
                        const SizedBox(height: 8),
                        buttons,
                      ],
                    );
                  }

                  return Row(
                    children: [
                      Expanded(child: previewAndDesc),
                      const SizedBox(width: 12),
                      buttons,
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
