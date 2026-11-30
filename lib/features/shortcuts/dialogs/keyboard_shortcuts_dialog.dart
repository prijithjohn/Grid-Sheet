import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/keyboard/custom_shortcuts_manager.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';

/// Modal dialog allowing users to browse, search, customize, and detect conflicts
/// among spreadsheet keyboard shortcuts.
class KeyboardShortcutsDialog extends StatefulWidget {
  const KeyboardShortcutsDialog({super.key, this.manager});

  final CustomShortcutsManager? manager;

  static Future<void> show(
    BuildContext context, {
    CustomShortcutsManager? manager,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => KeyboardShortcutsDialog(manager: manager),
    );
  }

  @override
  State<KeyboardShortcutsDialog> createState() =>
      _KeyboardShortcutsDialogState();
}

class _KeyboardShortcutsDialogState extends State<KeyboardShortcutsDialog> {
  late CustomShortcutsManager _manager;
  final TextEditingController _searchController = TextEditingController();
  String _activeCategory = 'All';

  @override
  void initState() {
    super.initState();
    _manager = widget.manager ?? CustomShortcutsManager.instance;
    _manager.addListener(_onUpdate);
  }

  void _onUpdate() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _manager.removeListener(_onUpdate);
    _searchController.dispose();
    super.dispose();
  }

  void _openEditDialog(ShortcutCommandDefinition command) {
    showDialog<SingleActivator>(
      context: context,
      builder: (ctx) =>
          _EditShortcutDialog(command: command, manager: _manager),
    ).then((newActivator) {
      if (newActivator != null) {
        _manager.updateShortcut(command.id, newActivator, force: true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchController.text.trim().toLowerCase();
    final categories = [
      'All',
      'Clipboard',
      'Formatting',
      'Editing',
      'Data Tools',
      'File',
    ];

    final filtered = _manager.commands.where((cmd) {
      if (_activeCategory != 'All' && cmd.category != _activeCategory) {
        return false;
      }
      if (query.isNotEmpty) {
        return cmd.name.toLowerCase().contains(query) ||
            cmd.activeDisplay.toLowerCase().contains(query) ||
            cmd.category.toLowerCase().contains(query);
      }
      return true;
    }).toList();

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        width: 780,
        height: 600,
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.keyboard,
                    color: AppColors.primary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Keyboard Shortcuts',
                            style: TextStyle(
                              fontFamily: AppTypography.uiFontFamily,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${_manager.commands.length} commands',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Customize keybindings to match your personal productivity workflow.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: 'Close',
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Search Bar & Categories
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search command or key (e.g. "Bold", "Ctrl+V")',
                      prefixIcon: const Icon(Icons.search, size: 18),
                      suffixIcon: query.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 16),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                            )
                          : null,
                      border: const OutlineInputBorder(),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: () => _manager.resetAllToDefaults(),
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('Reset All'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Category Chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: categories.map((cat) {
                  final isSel = cat == _activeCategory;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(
                        cat,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: isSel
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                      selected: isSel,
                      onSelected: (_) => setState(() => _activeCategory = cat),
                      selectedColor: AppColors.primary.withValues(alpha: 0.15),
                    ),
                  );
                }).toList(),
              ),
            ),
            const Divider(height: 20),

            // Table Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: Text(
                      'COMMAND',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textSecondary,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      'CATEGORY',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textSecondary,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 4,
                    child: Text(
                      'KEYBINDING',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textSecondary,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 90,
                    child: Text(
                      'ACTIONS',
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textSecondary,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),

            // Commands List
            Expanded(
              child: filtered.isEmpty
                  ? const Center(
                      child: Text(
                        'No matching commands found.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    )
                  : ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final cmd = filtered[index];
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 4,
                                child: Text(
                                  cmd.name,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  cmd.category,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 4,
                                child: Row(
                                  children: [
                                    _buildKeyBadge(cmd.activeDisplay),
                                    if (cmd.isCustomized) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.blue.shade50,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                          border: Border.all(
                                            color: Colors.blue.shade200,
                                          ),
                                        ),
                                        child: Text(
                                          'Custom',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.blue.shade800,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              SizedBox(
                                width: 90,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    if (cmd.isCustomized)
                                      IconButton(
                                        icon: const Icon(Icons.undo, size: 16),
                                        tooltip:
                                            'Reset to default (${cmd.defaultDisplay})',
                                        onPressed: () =>
                                            _manager.resetToDefault(cmd.id),
                                      ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 16,
                                      ),
                                      tooltip: 'Customize keybinding',
                                      onPressed: () => _openEditDialog(cmd),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKeyBadge(String text) {
    final tokens = text.split(' + ');
    return Wrap(
      spacing: 4,
      children: tokens.map((token) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: Colors.grey.shade300),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                offset: const Offset(0, 1),
                blurRadius: 1,
              ),
            ],
          ),
          child: Text(
            token,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
              fontFamily: 'monospace',
            ),
          ),
        );
      }).toList(),
    );
  }
}

/// Modal allowing modifier checkboxes and key selection with live conflict reporting.
class _EditShortcutDialog extends StatefulWidget {
  const _EditShortcutDialog({required this.command, required this.manager});

  final ShortcutCommandDefinition command;
  final CustomShortcutsManager manager;

  @override
  State<_EditShortcutDialog> createState() => _EditShortcutDialogState();
}

class _EditShortcutDialogState extends State<_EditShortcutDialog> {
  late bool _ctrl;
  late bool _alt;
  late bool _shift;
  late bool _meta;
  late LogicalKeyboardKey _triggerKey;

  static final List<LogicalKeyboardKey> _availableKeys = [
    LogicalKeyboardKey.keyA,
    LogicalKeyboardKey.keyB,
    LogicalKeyboardKey.keyC,
    LogicalKeyboardKey.keyD,
    LogicalKeyboardKey.keyE,
    LogicalKeyboardKey.keyF,
    LogicalKeyboardKey.keyG,
    LogicalKeyboardKey.keyH,
    LogicalKeyboardKey.keyI,
    LogicalKeyboardKey.keyJ,
    LogicalKeyboardKey.keyK,
    LogicalKeyboardKey.keyL,
    LogicalKeyboardKey.keyM,
    LogicalKeyboardKey.keyN,
    LogicalKeyboardKey.keyO,
    LogicalKeyboardKey.keyP,
    LogicalKeyboardKey.keyQ,
    LogicalKeyboardKey.keyR,
    LogicalKeyboardKey.keyS,
    LogicalKeyboardKey.keyT,
    LogicalKeyboardKey.keyU,
    LogicalKeyboardKey.keyV,
    LogicalKeyboardKey.keyW,
    LogicalKeyboardKey.keyX,
    LogicalKeyboardKey.keyY,
    LogicalKeyboardKey.keyZ,
    LogicalKeyboardKey.f1,
    LogicalKeyboardKey.f2,
    LogicalKeyboardKey.f3,
    LogicalKeyboardKey.f4,
    LogicalKeyboardKey.f5,
    LogicalKeyboardKey.f6,
    LogicalKeyboardKey.f7,
    LogicalKeyboardKey.f8,
    LogicalKeyboardKey.f9,
    LogicalKeyboardKey.f10,
    LogicalKeyboardKey.f11,
    LogicalKeyboardKey.f12,
  ];

  @override
  void initState() {
    super.initState();
    final act = widget.command.activeActivator;
    _ctrl = act.control;
    _alt = act.alt;
    _shift = act.shift;
    _meta = act.meta;
    _triggerKey = act.trigger;
  }

  SingleActivator get _currentCandidate => SingleActivator(
    _triggerKey,
    control: _ctrl,
    alt: _alt,
    shift: _shift,
    meta: _meta,
  );

  @override
  Widget build(BuildContext context) {
    final candidate = _currentCandidate;
    final conflict = widget.manager.checkConflict(widget.command.id, candidate);

    return AlertDialog(
      title: Text('Edit Shortcut: ${widget.command.name}'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Select Modifiers:',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                FilterChip(
                  label: const Text('Ctrl'),
                  selected: _ctrl,
                  onSelected: (val) => setState(() => _ctrl = val),
                ),
                FilterChip(
                  label: const Text('Alt'),
                  selected: _alt,
                  onSelected: (val) => setState(() => _alt = val),
                ),
                FilterChip(
                  label: const Text('Shift'),
                  selected: _shift,
                  onSelected: (val) => setState(() => _shift = val),
                ),
                FilterChip(
                  label: const Text('Cmd'),
                  selected: _meta,
                  onSelected: (val) => setState(() => _meta = val),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Select Key:',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<LogicalKeyboardKey>(
              // ignore: deprecated_member_use
              value: _availableKeys.contains(_triggerKey)
                  ? _triggerKey
                  : _availableKeys.first,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
              items: _availableKeys.map((k) {
                final label = k.keyLabel.isNotEmpty
                    ? k.keyLabel.toUpperCase()
                    : k.debugName ?? 'KEY';
                return DropdownMenuItem(value: k, child: Text(label));
              }).toList(),
              onChanged: (k) {
                if (k != null) setState(() => _triggerKey = k);
              },
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Row(
                children: [
                  const Text(
                    'Preview: ',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                  Text(
                    ShortcutCommandDefinition.formatActivator(candidate),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
            if (conflict != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.orange.shade300),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: Colors.orange.shade800,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Conflicts with "${conflict.conflictingCommandName}"',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.orange.shade900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(candidate),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          child: const Text('Apply Shortcut'),
        ),
      ],
    );
  }
}
