import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../domain/formula/function_metadata.dart';
import 'formula_autocomplete_service.dart';

/// Excel-style formula autocomplete dropdown widget.
class FormulaAutocompleteDropdown extends StatefulWidget {
  const FormulaAutocompleteDropdown({
    super.key,
    required this.suggestions,
    required this.selectedIndex,
    required this.onSelect,
    this.maxHeight = 240,
  });

  final List<FormulaFunctionMetadata> suggestions;
  final int selectedIndex;
  final void Function(FormulaFunctionMetadata) onSelect;
  final double maxHeight;

  @override
  State<FormulaAutocompleteDropdown> createState() =>
      _FormulaAutocompleteDropdownState();
}

class _FormulaAutocompleteDropdownState
    extends State<FormulaAutocompleteDropdown> {
  late final ScrollController _scrollController;

  static const double _itemHeight = 32.0;
  static const double _infoPanelHeight = 86.0;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void didUpdateWidget(covariant FormulaAutocompleteDropdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      _scrollToSelected();
    }
  }

  void _scrollToSelected() {
    if (!_scrollController.hasClients) return;
    final targetOffset = widget.selectedIndex * _itemHeight;
    final viewStart = _scrollController.offset;
    final listHeight = widget.maxHeight - _infoPanelHeight;
    final viewEnd = viewStart + listHeight;

    if (targetOffset < viewStart) {
      _scrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
      );
    } else if (targetOffset + _itemHeight > viewEnd) {
      _scrollController.animateTo(
        targetOffset + _itemHeight - listHeight,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  IconData _categoryIcon(FormulaFunctionCategory category) {
    switch (category) {
      case FormulaFunctionCategory.mathAndTrig:
        return Icons.functions;
      case FormulaFunctionCategory.logical:
        return Icons.code;
      case FormulaFunctionCategory.text:
        return Icons.text_fields;
      case FormulaFunctionCategory.statistical:
        return Icons.bar_chart;
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.suggestions.isNotEmpty
        ? widget.suggestions[widget.selectedIndex]
        : null;

    // Account for info panel (80px), divider (1px), and outer borders (2px).
    final nonListHeight =
        (selected != null ? _infoPanelHeight + 1.0 : 0.0) + 2.0;
    final maxListHeight = (widget.maxHeight - nonListHeight).clamp(
      0.0,
      widget.maxHeight,
    );
    final listHeight = (widget.suggestions.length * _itemHeight).clamp(
      0.0,
      maxListHeight,
    );

    return Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.canvasWhite,
          border: Border.all(color: AppColors.neutralBorder, width: 1),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Suggestion list
            SizedBox(
              height: listHeight,
              child: ListView.builder(
                controller: _scrollController,
                padding: EdgeInsets.zero,
                itemCount: widget.suggestions.length,
                itemExtent: _itemHeight,
                itemBuilder: (context, index) {
                  final meta = widget.suggestions[index];
                  final isSelected = index == widget.selectedIndex;

                  return GestureDetector(
                    onTap: () => widget.onSelect(meta),
                    child: Container(
                      height: _itemHeight,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.selectionFill
                            : AppColors.canvasWhite,
                        border: Border(
                          left: BorderSide(
                            color: isSelected
                                ? AppColors.primaryContainer
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(
                        children: [
                          Icon(
                            _categoryIcon(meta.category),
                            size: 14,
                            color: isSelected
                                ? AppColors.primaryContainer
                                : AppColors.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            meta.name,
                            style: const TextStyle(
                              fontFamily: AppTypography.monoFontFamily,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              meta.syntax,
                              style: const TextStyle(
                                fontFamily: AppTypography.uiFontFamily,
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            // Divider
            if (selected != null)
              Container(height: 1, color: AppColors.neutralBorder),

            // Info panel
            if (selected != null)
              Container(
                height: _infoPanelHeight,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: const BoxDecoration(
                  color: AppColors.recessedChrome,
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(4),
                    bottomRight: Radius.circular(4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      selected.name,
                      style: const TextStyle(
                        fontFamily: AppTypography.uiFontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      selected.syntax,
                      style: const TextStyle(
                        fontFamily: AppTypography.monoFontFamily,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryContainer,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Expanded(
                      child: Text(
                        selected.description.startsWith('Description:')
                            ? selected.description
                            : 'Description: ${selected.description}',
                        style: const TextStyle(
                          fontFamily: AppTypography.uiFontFamily,
                          fontSize: 10.5,
                          color: AppColors.textSecondary,
                          height: 1.25,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 3,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Lightweight Excel-style argument assistance card shown when typing arguments.
class FormulaArgumentHintCard extends StatelessWidget {
  const FormulaArgumentHintCard({super.key, required this.contextData});

  final FormulaArgumentContext contextData;

  @override
  Widget build(BuildContext context) {
    final meta = contextData.metadata;
    final args = meta.arguments;
    final activeIndex = contextData.activeArgumentIndex;

    FormulaFunctionArgument? activeArg;
    if (args.isNotEmpty) {
      if (activeIndex < args.length) {
        activeArg = args[activeIndex];
      } else if (args.last.isVariadic) {
        activeArg = args.last;
      }
    }

    return Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.canvasWhite,
          border: Border.all(color: AppColors.neutralBorder, width: 1),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Syntax line with active argument highlighted in subtle green
            RichText(
              text: TextSpan(
                style: const TextStyle(
                  fontFamily: AppTypography.monoFontFamily,
                  fontSize: 11,
                  color: AppColors.textPrimary,
                ),
                children: [
                  TextSpan(
                    text: '${meta.name}(',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (args.isEmpty)
                    const TextSpan(
                      text: ')',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    )
                  else ...[
                    for (int i = 0; i < args.length; i++) ...[
                      () {
                        final arg = args[i];
                        final isHighlighted =
                            (i == activeIndex) ||
                            (i == args.length - 1 &&
                                arg.isVariadic &&
                                activeIndex >= i);
                        final name = arg.isOptional
                            ? '[${arg.name}]'
                            : arg.name;
                        final label = arg.isVariadic ? '$name, ...' : name;

                        return TextSpan(
                          text: label,
                          style: TextStyle(
                            fontWeight: isHighlighted
                                ? FontWeight.w800
                                : FontWeight.w500,
                            color: isHighlighted
                                ? AppColors.deepGreen
                                : AppColors.textSecondary,
                            backgroundColor: isHighlighted
                                ? AppColors.selectionFill
                                : null,
                          ),
                        );
                      }(),
                      if (i < args.length - 1)
                        const TextSpan(
                          text: ', ',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                    ],
                    const TextSpan(
                      text: ')',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (activeArg != null && activeArg.description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                '${activeArg.name}: ${activeArg.description}',
                style: const TextStyle(
                  fontFamily: AppTypography.uiFontFamily,
                  fontSize: 10.5,
                  color: AppColors.textSecondary,
                  fontStyle: FontStyle.italic,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ] else if (meta.description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                meta.description,
                style: const TextStyle(
                  fontFamily: AppTypography.uiFontFamily,
                  fontSize: 10.5,
                  color: AppColors.textSecondary,
                  fontStyle: FontStyle.italic,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
