import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../domain/domain.dart';

class DefinedNamesDialog extends StatefulWidget {
  const DefinedNamesDialog({
    super.key,
    required this.state,
    this.openNewName = false,
  });

  final WorkbookState state;
  final bool openNewName;

  static Future<void> show(
    BuildContext context, {
    required WorkbookState state,
    bool openNewName = false,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) =>
          DefinedNamesDialog(state: state, openNewName: openNewName),
    );
  }

  @override
  State<DefinedNamesDialog> createState() => _DefinedNamesDialogState();
}

class _DefinedNamesDialogState extends State<DefinedNamesDialog> {
  String _query = '';
  bool _didOpenNewName = false;

  List<DefinedName> get _visibleNames {
    final query = _query.trim().toLowerCase();
    final names = widget.state.workbook.definedNames;
    if (query.isEmpty) return names;
    return names
        .where(
          (definedName) =>
              definedName.name.toLowerCase().contains(query) ||
              definedName.range.a1.toLowerCase().contains(query) ||
              definedName.description.toLowerCase().contains(query),
        )
        .toList(growable: false);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.openNewName && !_didOpenNewName) {
      _didOpenNewName = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _editName();
      });
    }
  }

  Future<void> _editName({DefinedName? existing}) async {
    final result = await showDialog<_DefinedNameFormValue>(
      context: context,
      builder: (context) => _DefinedNameFormDialog(
        workbook: widget.state.workbook,
        existing: existing,
        activeSheetId: widget.state.activeWorksheet.id,
        initialRange: widget.state.selection.activeRange,
      ),
    );
    if (result == null || !mounted) return;

    widget.state.defineName(
      name: result.name,
      range: result.range,
      scopeSheetId: result.scopeSheetId,
      targetSheetId: result.targetSheetId,
      description: result.description,
      replaceExisting: result.replacingSameName,
    );
    if (existing != null &&
        (existing.name.toLowerCase() != result.name.toLowerCase() ||
            existing.scopeSheetId != result.scopeSheetId)) {
      widget.state.removeDefinedName(
        existing.name,
        scopeSheetId: existing.scopeSheetId,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.canvasWhite,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: SizedBox(
        width: 640,
        height: 500,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: AnimatedBuilder(
            animation: widget.state,
            builder: (context, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.bookmarks_outlined, size: 20),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Name Manager',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const Divider(),
                TextField(
                  key: const Key('defined_name_search'),
                  onChanged: (value) => setState(() => _query = value),
                  decoration: const InputDecoration(
                    labelText: 'Search names',
                    prefixIcon: Icon(Icons.search),
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: _visibleNames.isEmpty
                      ? Center(
                          child: Text(
                            _query.isEmpty
                                ? 'No defined names yet.'
                                : 'No names match "$_query".',
                          ),
                        )
                      : ListView.separated(
                          key: const Key('defined_names_list'),
                          itemCount: _visibleNames.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final definedName = _visibleNames[index];
                            final targetSheet =
                                definedName.targetSheetId == null
                                ? widget.state.activeWorksheet
                                : widget.state.workbook.getSheetById(
                                    definedName.targetSheetId!,
                                  );
                            final value = targetSheet
                                ?.getCell(definedName.range.start)
                                ?.computedValue
                                .displayString;
                            final scopeSheet = definedName.scopeSheetId == null
                                ? null
                                : widget.state.workbook.getSheetById(
                                    definedName.scopeSheetId!,
                                  );
                            return ListTile(
                              dense: true,
                              title: Text(
                                definedName.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                '${scopeSheet?.name ?? 'Workbook'} · '
                                '${targetSheet?.name ?? '#REF!'}!'
                                '${definedName.range.a1}'
                                '${value == null ? '' : ' · Value: $value'}'
                                '${definedName.description.isEmpty ? '' : ' · ${definedName.description}'}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: Wrap(
                                spacing: 0,
                                children: [
                                  IconButton(
                                    tooltip: 'Use in Formula',
                                    onPressed: () {
                                      widget.state.insertDefinedName(
                                        definedName.name,
                                      );
                                      Navigator.of(context).pop();
                                    },
                                    icon: const Icon(
                                      Icons.input,
                                      color: AppColors.primaryContainer,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Edit name',
                                    onPressed: () =>
                                        _editName(existing: definedName),
                                    icon: const Icon(Icons.edit_outlined),
                                  ),
                                  IconButton(
                                    tooltip: 'Delete name',
                                    onPressed: () =>
                                        widget.state.removeDefinedName(
                                          definedName.name,
                                          scopeSheetId:
                                              definedName.scopeSheetId,
                                        ),
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      color: AppColors.alertAmber,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => _editName(),
                      child: const Text('New Name'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Done'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DefinedNameFormValue {
  const _DefinedNameFormValue({
    required this.name,
    required this.range,
    required this.scopeSheetId,
    required this.targetSheetId,
    required this.description,
    required this.replacingSameName,
  });

  final String name;
  final CellRange range;
  final String? scopeSheetId;
  final String targetSheetId;
  final String description;
  final bool replacingSameName;
}

class _DefinedNameFormDialog extends StatefulWidget {
  const _DefinedNameFormDialog({
    required this.workbook,
    required this.existing,
    required this.activeSheetId,
    required this.initialRange,
  });

  final Workbook workbook;
  final DefinedName? existing;
  final String activeSheetId;
  final CellRange initialRange;

  @override
  State<_DefinedNameFormDialog> createState() => _DefinedNameFormDialogState();
}

class _DefinedNameFormDialogState extends State<_DefinedNameFormDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _referenceController;
  late final TextEditingController _descriptionController;
  late String? _scopeSheetId;
  late String _targetSheetId;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _referenceController = TextEditingController(
      text: existing?.range.a1 ?? widget.initialRange.a1,
    );
    _descriptionController = TextEditingController(
      text: existing?.description ?? '',
    );
    _scopeSheetId = existing?.scopeSheetId;
    _targetSheetId = existing?.targetSheetId ?? widget.activeSheetId;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _referenceController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _save() {
    final String name;
    final CellRange? range;
    try {
      name = Workbook.validateDefinedName(_nameController.text);
      range = CellRange.tryParse(_referenceController.text);
    } on ArgumentError catch (error) {
      setState(() => _error = error.message.toString());
      return;
    }
    if (range == null) {
      setState(() => _error = 'Enter a valid cell or range such as A1:B5.');
      return;
    }
    final existing = widget.existing;
    final conflict = widget.workbook.definedNames.any(
      (candidate) =>
          candidate.name.toLowerCase() == name.toLowerCase() &&
          candidate.scopeSheetId == _scopeSheetId &&
          !(candidate.name.toLowerCase() == existing?.name.toLowerCase() &&
              candidate.scopeSheetId == existing?.scopeSheetId),
    );
    if (conflict) {
      setState(() => _error = 'A name with this scope already exists.');
      return;
    }
    Navigator.of(context).pop(
      _DefinedNameFormValue(
        name: name,
        range: range,
        scopeSheetId: _scopeSheetId,
        targetSheetId: _targetSheetId,
        description: _descriptionController.text.trim(),
        replacingSameName:
            existing != null &&
            existing.name.toLowerCase() == name.toLowerCase() &&
            existing.scopeSheetId == _scopeSheetId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Define Name' : 'Edit Name'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const Key('defined_name_name_input'),
                controller: _nameController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('defined_name_reference_input'),
                controller: _referenceController,
                decoration: const InputDecoration(
                  labelText: 'Refers to',
                  prefixText: '=',
                  hintText: 'A1:B5',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                initialValue: _scopeSheetId,
                decoration: const InputDecoration(
                  labelText: 'Scope',
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Workbook'),
                  ),
                  for (final sheet in widget.workbook.sheets)
                    DropdownMenuItem<String?>(
                      value: sheet.id,
                      child: Text(sheet.name),
                    ),
                ],
                onChanged: (value) => setState(() => _scopeSheetId = value),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _targetSheetId,
                decoration: const InputDecoration(
                  labelText: 'Reference sheet',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final sheet in widget.workbook.sheets)
                    DropdownMenuItem(value: sheet.id, child: Text(sheet.name)),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _targetSheetId = value);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
