import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/persistence/recent_functions_service.dart';
import '../../../domain/domain.dart';

class FunctionInsertRequest {
  const FunctionInsertRequest({
    required this.functionName,
    required this.arguments,
  });

  final String functionName;
  final String arguments;
}

class FunctionAssistantDialog extends StatefulWidget {
  const FunctionAssistantDialog({
    super.key,
    required this.state,
    required this.recentFunctions,
    this.initialFunction,
  });

  final WorkbookState state;
  final List<String> recentFunctions;
  final String? initialFunction;

  static Future<FunctionInsertRequest?> show(
    BuildContext context, {
    required WorkbookState state,
    required List<String> recentFunctions,
    String? initialFunction,
  }) {
    return showDialog<FunctionInsertRequest>(
      context: context,
      builder: (context) => FunctionAssistantDialog(
        state: state,
        recentFunctions: recentFunctions,
        initialFunction: initialFunction,
      ),
    );
  }

  @override
  State<FunctionAssistantDialog> createState() =>
      _FunctionAssistantDialogState();
}

class FunctionLibraryWorkflow {
  const FunctionLibraryWorkflow._();

  static Future<void> showAndInsert(
    BuildContext context, {
    required WorkbookState state,
    required RecentFunctionsService recentFunctions,
    String? initialFunction,
  }) async {
    final request = await FunctionAssistantDialog.show(
      context,
      state: state,
      recentFunctions: recentFunctions.recentFunctions,
      initialFunction: initialFunction,
    );
    if (request == null || !context.mounted) return;

    state.insertFormulaFunction(
      request.functionName,
      arguments: request.arguments,
    );
    try {
      await recentFunctions.record(request.functionName);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              'Function inserted, but recent-function history could not be '
              'saved: $error',
            ),
          ),
        );
      }
    }
  }
}

class _FunctionAssistantDialogState extends State<FunctionAssistantDialog> {
  late final TextEditingController _searchController;
  late final TextEditingController _argumentsController;
  late final List<FormulaFunctionMetadata> _functions;
  late final List<String> _categories;
  late String _selectedCategory;
  String? _selectedName;

  @override
  void initState() {
    super.initState();
    _functions = FunctionRegistry.supportedMetadata;
    final categories = <String>[];
    if (widget.recentFunctions.any(FunctionRegistry.hasFunction)) {
      categories.add('Recently Used');
    }
    categories.addAll(
      FormulaFunctionCategory.values
          .map((category) => category.label)
          .where(
            (label) =>
                _functions.any((metadata) => metadata.category.label == label),
          ),
    );
    categories.add('More Functions');
    _categories = categories;

    final initialMetadata = widget.initialFunction == null
        ? null
        : FormulaFunctionCatalog.byName(widget.initialFunction!);
    _selectedCategory = initialMetadata?.category.label ?? 'More Functions';
    _searchController = TextEditingController();
    final initialList = _functionsForSelection();
    _selectedName =
        initialMetadata?.name ??
        (initialList.isEmpty ? null : initialList.first.name);
    _argumentsController = TextEditingController();
  }

  FormulaFunctionMetadata? get _metadataForSelected {
    for (final metadata in _functions) {
      if (metadata.name == _selectedName) return metadata;
    }
    return null;
  }

  List<FormulaFunctionMetadata> _functionsForSelection() {
    List<FormulaFunctionMetadata> categoryFunctions;
    if (_selectedCategory == 'Recently Used') {
      categoryFunctions = [
        for (final name in widget.recentFunctions)
          for (final metadata in _functions)
            if (metadata.name == name.toUpperCase()) metadata,
      ];
    } else if (_selectedCategory == 'More Functions') {
      categoryFunctions = _functions;
    } else {
      categoryFunctions = _functions
          .where((metadata) => metadata.category.label == _selectedCategory)
          .toList(growable: false);
    }

    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return categoryFunctions;
    return categoryFunctions
        .where((metadata) => metadata.searchableText.contains(query))
        .toList(growable: false);
  }

  void _selectCategory(String? category) {
    if (category == null) return;
    setState(() {
      _selectedCategory = category;
      final visible = _functionsForSelection();
      _setSelectedFunction(visible.isEmpty ? null : visible.first.name);
    });
  }

  void _selectFunction(String name) {
    setState(() => _setSelectedFunction(name));
  }

  void _setSelectedFunction(String? name) {
    _selectedName = name;
    _argumentsController.clear();
  }

  void _searchFunctions(String query) {
    setState(() {
      final visible = _functionsForSelection();
      if (!visible.any((metadata) => metadata.name == _selectedName)) {
        _setSelectedFunction(visible.isEmpty ? null : visible.first.name);
      }
    });
  }

  void _useExample() {
    final metadata = _metadataForSelected;
    if (metadata == null) return;
    setState(() {
      _argumentsController.text = metadata.exampleArguments;
    });
  }

  void _insert() {
    final metadata = _metadataForSelected;
    if (metadata == null) return;
    Navigator.of(context).pop(
      FunctionInsertRequest(
        functionName: metadata.name,
        arguments: _argumentsController.text.trim(),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _argumentsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isCompact = size.width < 640;
    final inset = isCompact ? 12.0 : 24.0;
    final dialogWidth = math.min(820.0, math.max(0.0, size.width - inset * 2));
    final dialogHeight = math.min(
      600.0,
      math.max(0.0, size.height - inset * 2),
    );
    final visibleFunctions = _functionsForSelection();
    final selected = _metadataForSelected;

    return Dialog(
      insetPadding: EdgeInsets.all(inset),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      backgroundColor: AppColors.canvasWhite,
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: dialogWidth,
        height: dialogHeight,
        child: Padding(
          padding: EdgeInsets.all(isCompact ? 12 : 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(),
              const Divider(height: 18, color: AppColors.neutralBorder),
              Expanded(
                child: isCompact
                    ? _buildCompactContent(visibleFunctions, selected)
                    : _buildDesktopContent(visibleFunctions, selected),
              ),
              const Divider(height: 18, color: AppColors.neutralBorder),
              _buildFooter(selected != null),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.selectionFill,
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Icon(
              Icons.functions,
              size: 18,
              color: AppColors.primaryContainer,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Insert Function',
              style: TextStyle(
                fontFamily: AppTypography.uiFontFamily,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Close',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close, size: 18),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            splashRadius: 18,
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopContent(
    List<FormulaFunctionMetadata> visibleFunctions,
    FormulaFunctionMetadata? selected,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(width: 236, child: _buildSelectorPane(visibleFunctions)),
        const VerticalDivider(
          width: 24,
          thickness: 1,
          indent: 4,
          endIndent: 4,
          color: AppColors.neutralBorder,
        ),
        Expanded(
          child: selected == null
              ? _buildEmptyDetails()
              : SingleChildScrollView(
                  padding: const EdgeInsets.only(right: 4, bottom: 4),
                  child: _buildFunctionDetails(selected),
                ),
        ),
      ],
    );
  }

  Widget _buildCompactContent(
    List<FormulaFunctionMetadata> visibleFunctions,
    FormulaFunctionMetadata? selected,
  ) {
    return SingleChildScrollView(
      key: const Key('compact_function_content'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSearchField(),
          const SizedBox(height: 8),
          _buildCategoryField(),
          const SizedBox(height: 8),
          SizedBox(height: 128, child: _buildFunctionList(visibleFunctions)),
          const Divider(height: 20, color: AppColors.neutralBorder),
          if (selected == null)
            _buildEmptyDetails()
          else
            _buildFunctionDetails(selected),
        ],
      ),
    );
  }

  Widget _buildSelectorPane(List<FormulaFunctionMetadata> visibleFunctions) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSearchField(),
        const SizedBox(height: 8),
        _buildCategoryField(),
        const SizedBox(height: 6),
        Expanded(child: _buildFunctionList(visibleFunctions)),
      ],
    );
  }

  Widget _buildSearchField() {
    return TextField(
      key: const Key('function_search'),
      controller: _searchController,
      onChanged: _searchFunctions,
      style: const TextStyle(
        fontFamily: AppTypography.uiFontFamily,
        fontSize: 12,
        color: AppColors.textPrimary,
      ),
      decoration: _inputDecoration(
        labelText: 'Search functions',
        prefixIcon: Icons.search,
      ),
    );
  }

  Widget _buildCategoryField() {
    return DropdownButtonFormField<String>(
      key: const Key('function_category'),
      initialValue: _selectedCategory,
      isExpanded: true,
      menuMaxHeight: 280,
      style: const TextStyle(
        fontFamily: AppTypography.uiFontFamily,
        fontSize: 12,
        color: AppColors.textPrimary,
      ),
      decoration: _inputDecoration(
        labelText: 'Category',
        prefixIcon: Icons.category_outlined,
      ),
      items: _categories
          .map(
            (category) => DropdownMenuItem(
              value: category,
              child: Text(
                category,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          )
          .toList(growable: false),
      onChanged: _selectCategory,
    );
  }

  InputDecoration _inputDecoration({
    required String labelText,
    required IconData prefixIcon,
  }) {
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(5),
      borderSide: const BorderSide(color: AppColors.neutralBorder),
    );
    return InputDecoration(
      labelText: labelText,
      prefixIcon: Icon(prefixIcon, size: 18, color: AppColors.textSecondary),
      prefixIconConstraints: const BoxConstraints(minWidth: 38),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      filled: true,
      fillColor: AppColors.canvasWhite,
      border: outline,
      enabledBorder: outline,
      focusedBorder: outline.copyWith(
        borderSide: const BorderSide(color: AppColors.primaryContainer),
      ),
    );
  }

  Widget _buildFunctionList(List<FormulaFunctionMetadata> visibleFunctions) {
    if (visibleFunctions.isEmpty) {
      return const Center(
        child: Text(
          'No matching functions.',
          style: TextStyle(
            fontFamily: AppTypography.uiFontFamily,
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
      );
    }

    return ListView.builder(
      key: const Key('function_results'),
      itemExtent: 54,
      padding: const EdgeInsets.symmetric(vertical: 2),
      itemCount: visibleFunctions.length,
      itemBuilder: (context, index) {
        final metadata = visibleFunctions[index];
        final isSelected = metadata.name == _selectedName;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(5),
              hoverColor: AppColors.paleGreenTint,
              onTap: () => _selectFunction(metadata.name),
              child: Ink(
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.selectionFill
                      : AppColors.canvasWhite,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.primaryContainer.withValues(alpha: 0.35)
                        : AppColors.neutralBorder.withValues(alpha: 0.55),
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            metadata.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: AppTypography.uiFontFamily,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            metadata.category.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: AppTypography.uiFontFamily,
                              fontSize: 10,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isSelected) ...[
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.check,
                        size: 15,
                        color: AppColors.primaryContainer,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyDetails() {
    return const Center(
      child: Text(
        'Select a supported function.',
        style: TextStyle(
          fontFamily: AppTypography.uiFontFamily,
          fontSize: 13,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }

  Widget _buildFooter(bool canInsert) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              side: const BorderSide(color: AppColors.neutralBorder),
              minimumSize: const Size(76, 36),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(5),
              ),
            ),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 8),
          FilledButton(
            key: const Key('insert_function_button'),
            onPressed: canInsert ? _insert : null,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryContainer,
              foregroundColor: AppColors.canvasWhite,
              disabledBackgroundColor: AppColors.neutralBorder,
              minimumSize: const Size(84, 36),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(5),
              ),
            ),
            child: const Text('Insert'),
          ),
        ],
      ),
    );
  }

  Widget _buildFunctionDetails(FormulaFunctionMetadata metadata) {
    final arguments = _argumentsController.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          metadata.name,
          style: const TextStyle(
            fontFamily: AppTypography.uiFontFamily,
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          metadata.description,
          style: const TextStyle(
            fontFamily: AppTypography.uiFontFamily,
            fontSize: 12,
            height: 1.35,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 14),
        _buildSectionHeading('Syntax'),
        const SizedBox(height: 5),
        SelectableText(
          metadata.syntax,
          key: const Key('function_syntax'),
          style: const TextStyle(
            fontFamily: AppTypography.monoFontFamily,
            fontSize: 12,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 14),
        _buildSectionHeading('Arguments'),
        const SizedBox(height: 5),
        for (var index = 0; index < metadata.arguments.length; index++)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text:
                        '${metadata.arguments[index].name}'
                        '${metadata.arguments[index].isOptional ? ' (optional)' : ''}: ',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextSpan(text: metadata.arguments[index].description),
                ],
              ),
              style: const TextStyle(
                fontFamily: AppTypography.uiFontFamily,
                fontSize: 11,
                height: 1.3,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        const SizedBox(height: 6),
        TextField(
          key: const Key('function_arguments'),
          controller: _argumentsController,
          minLines: 1,
          maxLines: 3,
          onChanged: (_) => setState(() {}),
          style: const TextStyle(
            fontFamily: AppTypography.monoFontFamily,
            fontSize: 12,
            color: AppColors.textPrimary,
          ),
          decoration: InputDecoration(
            labelText: 'Formula arguments',
            hintText: metadata.exampleArguments,
            helperText: 'Separate multiple arguments with commas.',
            helperMaxLines: 1,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            filled: true,
            fillColor: AppColors.canvasWhite,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(5),
              borderSide: const BorderSide(color: AppColors.neutralBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(5),
              borderSide: const BorderSide(color: AppColors.neutralBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(5),
              borderSide: const BorderSide(
                color: AppColors.primaryContainer,
                width: 1.2,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _buildSectionHeading('Example'),
            const Spacer(),
            TextButton.icon(
              onPressed: _useExample,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primaryContainer,
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              ),
              icon: const Icon(Icons.auto_fix_high, size: 15),
              label: const Text('Use example'),
            ),
          ],
        ),
        SelectableText(
          metadata.example,
          style: const TextStyle(
            fontFamily: AppTypography.monoFontFamily,
            fontSize: 11,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 12),
        _buildSectionHeading('Formula preview'),
        const SizedBox(height: 5),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.paleGreenTint,
            border: Border.all(color: AppColors.neutralBorder),
            borderRadius: BorderRadius.circular(5),
          ),
          child: SelectableText(
            'Preview: =${metadata.name}($arguments)',
            key: const Key('function_preview'),
            style: const TextStyle(
              fontFamily: AppTypography.monoFontFamily,
              fontSize: 12,
              color: AppColors.deepGreen,
            ),
          ),
        ),
        if (!widget.state.isEditing &&
            widget.state.activeCellInput.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E8),
              border: Border.all(
                color: AppColors.alertAmber.withValues(alpha: 0.3),
              ),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline,
                  size: 16,
                  color: AppColors.alertAmber,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Inserting starts a formula edit for '
                    '${widget.state.activeCellAddress}. Committing it will '
                    'replace the current cell contents.',
                    style: const TextStyle(
                      fontFamily: AppTypography.uiFontFamily,
                      fontSize: 11,
                      height: 1.3,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSectionHeading(String label) {
    return Text(
      label,
      style: const TextStyle(
        fontFamily: AppTypography.uiFontFamily,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: AppColors.textSecondary,
      ),
    );
  }
}
