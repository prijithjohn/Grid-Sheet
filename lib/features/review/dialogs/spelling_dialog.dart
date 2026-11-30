import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/state/workbook_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../domain/cell/cell_coordinate.dart';

/// Modal dialog providing interactive spell checking across active worksheet cells.
class SpellingDialog extends StatefulWidget {
  const SpellingDialog({super.key, required this.state});

  final WorkbookState state;

  static Future<void> show(BuildContext context, WorkbookState state) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => SpellingDialog(state: state),
    );
  }

  @override
  State<SpellingDialog> createState() => _SpellingDialogState();
}

class _SpellingError {
  final CellCoordinate coordinate;
  final String originalCellText;
  final String word;
  final int startIndex;
  final int endIndex;

  const _SpellingError({
    required this.coordinate,
    required this.originalCellText,
    required this.word,
    required this.startIndex,
    required this.endIndex,
  });
}

class _SpellingDialogState extends State<SpellingDialog> {
  final List<_SpellingError> _errors = [];
  final Set<String> _ignoredWords = {};
  int _currentIndex = 0;
  bool _isComplete = false;
  late final TextEditingController _replacementController;
  List<String> _suggestions = [];

  static final Set<String> _dictionary = {
    // Standard spreadsheet & business terms
    'account',
    'accounting',
    'actual',
    'address',
    'amount',
    'analysis',
    'annual',
    'approval', 'approved', 'april', 'asset', 'assets', 'audit', 'august',
    'average', 'balance', 'bank', 'bill', 'billing', 'bonus', 'budget',
    'capital', 'cash', 'category', 'change', 'check', 'city', 'client',
    'clients', 'code', 'company', 'completed', 'cost', 'costs', 'count',
    'country', 'credit', 'currency', 'customer', 'daily', 'data', 'date',
    'debit', 'december', 'department', 'description', 'detail', 'details',
    'difference', 'discount', 'dividend', 'division', 'draft', 'due',
    'earnings', 'east', 'email', 'employee', 'end', 'entry', 'equity',
    'error', 'estimate', 'expense', 'expenses', 'fail', 'february', 'fee',
    'final', 'financial', 'fiscal', 'fixed', 'forecast', 'formula', 'friday',
    'fund', 'funds', 'gain', 'general', 'global', 'gross', 'growth',
    'header', 'high', 'income', 'index', 'interest', 'inventory', 'invoice',
    'item', 'items', 'january', 'july', 'june', 'ledger', 'liability',
    'liabilities', 'limit', 'line', 'list', 'loss', 'losses', 'low',
    'manager', 'margin', 'market', 'march', 'maximum', 'may', 'median',
    'medium', 'minimum', 'mode', 'monday', 'month', 'monthly', 'name',
    'net', 'no', 'north', 'note', 'notes', 'november', 'number', 'october',
    'office', 'order', 'orders', 'output', 'pass', 'payable', 'payee',
    'payment', 'payments', 'payout', 'payroll', 'pending', 'percent',
    'percentage', 'period', 'phone', 'plan', 'price', 'pricing', 'priority',
    'product', 'products', 'profit', 'profits', 'project', 'purchase',
    'purchases', 'quantity', 'quarter', 'quarterly', 'rate', 'rates',
    'ratio', 'receipt', 'receivable', 'reconciliation', 'record', 'records',
    'refund', 'region', 'report', 'reports', 'result', 'results', 'revenue',
    'revenues', 'salary', 'sale', 'sales', 'saturday', 'schedule', 'score',
    'section', 'september', 'sheet', 'source', 'south', 'standard', 'start',
    'status', 'stock', 'subtotal', 'summary', 'sunday', 'table', 'target',
    'targets', 'tax', 'taxes', 'term', 'terms', 'thursday', 'total',
    'totals', 'transaction', 'true', 'tuesday', 'unit', 'units', 'value',
    'values', 'variance', 'vendor', 'vendors', 'volume', 'voucher', 'wages',
    'wednesday', 'week', 'weekly', 'west', 'year', 'yearly', 'yes', 'yield',
    // Common words
    'about', 'above', 'across', 'action', 'active', 'add', 'after', 'again',
    'all', 'also', 'and', 'any', 'are', 'area', 'as', 'at', 'back', 'base',
    'be', 'been', 'before', 'being', 'between', 'both', 'but', 'by', 'call',
    'can', 'case', 'center', 'clear', 'close', 'comment', 'copy', 'create',
    'current', 'cut', 'day', 'default', 'delete', 'direct', 'do', 'down',
    'each', 'edit', 'even', 'export', 'file', 'find', 'first', 'for', 'format',
    'from', 'get', 'go', 'good', 'group', 'has', 'have', 'help', 'here',
    'home', 'hour', 'hours', 'id', 'if', 'import', 'in', 'info', 'insert',
    'into', 'is', 'it', 'just', 'key', 'large', 'last', 'left',
    'level', 'like', 'link', 'load', 'make', 'many', 'mark', 'mean', 'merge',
    'more', 'move', 'must', 'new', 'next', 'not', 'now', 'of', 'off', 'on',
    'one', 'only', 'open', 'option', 'or', 'other', 'our', 'out', 'over',
    'page', 'paste', 'per', 'print', 'range', 'redo', 'remove', 'review',
    'right', 'row', 'save', 'search', 'see', 'select', 'set', 'share',
    'show', 'small', 'some', 'sort', 'split', 'sum', 'system', 'than',
    'that', 'the', 'their', 'them', 'then', 'there', 'these', 'they', 'this',
    'time', 'title', 'to', 'top', 'type', 'undo', 'up', 'use', 'user',
    'valid', 'version', 'view', 'was', 'we', 'well', 'were', 'what', 'when',
    'which', 'while', 'white', 'will', 'with', 'work', 'workbook', 'worksheet',
    'write', 'zero',
  };

  @override
  void initState() {
    super.initState();
    _replacementController = TextEditingController();
    _scanSheet();
  }

  @override
  void dispose() {
    _replacementController.dispose();
    super.dispose();
  }

  void _scanSheet() {
    _errors.clear();
    final sheet = widget.state.activeWorksheet;

    for (final cell in sheet.populatedCells) {
      if (cell.rawInput.startsWith('=')) continue; // Skip formula definitions

      final text = cell.formattedText;
      if (text.isEmpty) continue;
      // Skip pure numeric / date / currency entries
      if (double.tryParse(text.replaceAll(RegExp(r'[\$,% ]'), '')) != null) {
        continue;
      }

      // Tokenize words
      final wordRegex = RegExp(r'\b[A-Za-z]{2,}\b');
      for (final match in wordRegex.allMatches(text)) {
        final word = match.group(0)!;
        final lower = word.toLowerCase();

        if (!_dictionary.contains(lower) && !_ignoredWords.contains(lower)) {
          _errors.add(
            _SpellingError(
              coordinate: cell.coordinate,
              originalCellText: text,
              word: word,
              startIndex: match.start,
              endIndex: match.end,
            ),
          );
        }
      }
    }

    if (_errors.isEmpty) {
      _isComplete = true;
    } else {
      _currentIndex = 0;
      _loadCurrentError();
    }
  }

  void _loadCurrentError() {
    if (_currentIndex >= _errors.length) {
      setState(() {
        _isComplete = true;
      });
      return;
    }

    final err = _errors[_currentIndex];
    widget.state.selectCell(err.coordinate);
    _suggestions = _generateSuggestions(err.word);
    _replacementController.text = _suggestions.isNotEmpty
        ? _suggestions.first
        : err.word;
    setState(() {});
  }

  List<String> _generateSuggestions(String word) {
    final lower = word.toLowerCase();
    final candidates = <String>[];

    for (final dictWord in _dictionary) {
      final dist = _levenshtein(lower, dictWord);
      if (dist <= 2) {
        // Preserve original capitalization if titlecased
        if (word.length > 1 && word[0] == word[0].toUpperCase()) {
          candidates.add(dictWord[0].toUpperCase() + dictWord.substring(1));
        } else {
          candidates.add(dictWord);
        }
      }
    }

    candidates.sort((a, b) {
      final da = _levenshtein(lower, a.toLowerCase());
      final db = _levenshtein(lower, b.toLowerCase());
      return da.compareTo(db);
    });

    return candidates.take(5).toList();
  }

  int _levenshtein(String s1, String s2) {
    if (s1 == s2) return 0;
    if (s1.isEmpty) return s2.length;
    if (s2.isEmpty) return s1.length;

    List<int> v0 = List<int>.generate(s2.length + 1, (i) => i);
    List<int> v1 = List<int>.filled(s2.length + 1, 0);

    for (int i = 0; i < s1.length; i++) {
      v1[0] = i + 1;
      for (int j = 0; j < s2.length; j++) {
        final cost = s1[i] == s2[j] ? 0 : 1;
        v1[j + 1] = math.min(v1[j] + 1, math.min(v0[j + 1] + 1, v0[j] + cost));
      }
      for (int j = 0; j <= s2.length; j++) {
        v0[j] = v1[j];
      }
    }
    return v1[s2.length];
  }

  void _handleIgnoreOnce() {
    _currentIndex++;
    _loadCurrentError();
  }

  void _handleIgnoreAll() {
    if (_currentIndex < _errors.length) {
      _ignoredWords.add(_errors[_currentIndex].word.toLowerCase());
    }
    _currentIndex++;
    _loadCurrentError();
  }

  void _handleChange() {
    if (_currentIndex >= _errors.length) return;
    final err = _errors[_currentIndex];
    final replacement = _replacementController.text.trim();
    if (replacement.isEmpty) return;

    final cell = widget.state.activeWorksheet.getCell(err.coordinate);
    final original = cell?.formattedText ?? err.originalCellText;
    final updated = original.replaceRange(
      err.startIndex,
      err.endIndex,
      replacement,
    );

    widget.state.editCellAt(err.coordinate, updated);

    _currentIndex++;
    _loadCurrentError();
  }

  void _handleChangeAll() {
    if (_currentIndex >= _errors.length) return;
    final targetWord = _errors[_currentIndex].word;
    final replacement = _replacementController.text.trim();
    if (replacement.isEmpty) return;

    final sheet = widget.state.activeWorksheet;
    for (final cell in sheet.populatedCells) {
      if (cell.rawInput.startsWith('=')) continue;
      final text = cell.formattedText;
      if (text.contains(targetWord)) {
        final updated = text.replaceAll(targetWord, replacement);
        widget.state.editCellAt(cell.coordinate, updated);
      }
    }

    _ignoredWords.add(replacement.toLowerCase());
    _scanSheet();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      backgroundColor: AppColors.canvasWhite,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: _isComplete ? _buildCompleteView() : _buildSpellCheckView(),
        ),
      ),
    );
  }

  Widget _buildCompleteView() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.check_circle_outline,
          color: AppColors.excelGreen,
          size: 48,
        ),
        const SizedBox(height: 16),
        const Text(
          "Spell check complete. You're good to go!",
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        const Text(
          'All text cells on the active sheet were verified.',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 24),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryContainer,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('OK'),
        ),
      ],
    );
  }

  Widget _buildSpellCheckView() {
    final err = _errors[_currentIndex];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Title
        Row(
          children: [
            const Icon(
              Icons.spellcheck,
              color: AppColors.primaryContainer,
              size: 22,
            ),
            const SizedBox(width: 10),
            Text(
              'Spelling: ${err.coordinate.a1}',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const Spacer(),
            Text(
              '${_currentIndex + 1} of ${_errors.length}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Word not in dictionary
        const Text(
          'Not in Dictionary:',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.red.shade50,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: Colors.red.shade200),
          ),
          child: Text(
            err.word,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: Colors.red,
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Suggestions
        const Text(
          'Change to:',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        TextField(
          controller: _replacementController,
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 8,
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(4)),
          ),
        ),
        const SizedBox(height: 8),

        if (_suggestions.isNotEmpty) ...[
          const Text(
            'Suggestions:',
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 4),
          Container(
            height: 100,
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.neutralBorder),
              borderRadius: BorderRadius.circular(4),
            ),
            child: ListView.builder(
              itemCount: _suggestions.length,
              itemBuilder: (ctx, i) {
                final s = _suggestions[i];
                return ListTile(
                  dense: true,
                  title: Text(s, style: const TextStyle(fontSize: 12)),
                  onTap: () {
                    setState(() {
                      _replacementController.text = s;
                    });
                  },
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 20),

        // Actions
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.end,
          children: [
            OutlinedButton(
              onPressed: _handleIgnoreOnce,
              child: const Text('Ignore Once'),
            ),
            OutlinedButton(
              onPressed: _handleIgnoreAll,
              child: const Text('Ignore All'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryContainer,
                foregroundColor: Colors.white,
              ),
              onPressed: _handleChange,
              child: const Text('Change'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryContainer,
                foregroundColor: Colors.white,
              ),
              onPressed: _handleChangeAll,
              child: const Text('Change All'),
            ),
          ],
        ),
      ],
    );
  }
}
