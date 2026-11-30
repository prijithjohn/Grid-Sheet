import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../domain/domain.dart';
import 'recent_function_storage.dart' as storage;

typedef RecentFunctionsRead = Future<String?> Function();
typedef RecentFunctionsWrite = Future<void> Function(String contents);

/// Stores the most recently inserted supported formula functions.
class RecentFunctionsService extends ChangeNotifier {
  RecentFunctionsService({
    this.storagePath,
    int maxEntries = 10,
    this.read,
    this.write,
  }) : maxEntries = maxEntries {
    if (maxEntries < 1) {
      throw ArgumentError.value(maxEntries, 'maxEntries', 'Must be positive.');
    }
  }

  static final RecentFunctionsService shared = RecentFunctionsService();

  final String? storagePath;
  final int maxEntries;
  final RecentFunctionsRead? read;
  final RecentFunctionsWrite? write;
  List<String> _functions = const [];
  bool _isLoaded = false;

  List<String> get recentFunctions => List.unmodifiable(_functions);

  Future<List<String>> load() async {
    final contents =
        await (read?.call() ?? storage.readRecentFunctions(storagePath));
    if (contents == null || contents.isEmpty) {
      _functions = const [];
    } else {
      final decoded = jsonDecode(contents);
      if (decoded is! List) {
        throw const FormatException('Recent functions must be a JSON list.');
      }
      final seen = <String>{};
      _functions = decoded
          .whereType<String>()
          .map((name) => name.toUpperCase())
          .where((name) => FunctionRegistry.hasFunction(name) && seen.add(name))
          .take(maxEntries)
          .toList(growable: false);
    }
    _isLoaded = true;
    notifyListeners();
    return recentFunctions;
  }

  Future<void> record(String functionName) async {
    final normalized = functionName.toUpperCase();
    if (!FunctionRegistry.hasFunction(normalized)) {
      throw ArgumentError.value(
        functionName,
        'functionName',
        'No formula evaluator is registered for this function.',
      );
    }
    if (!_isLoaded) await load();

    _functions = [
      normalized,
      ..._functions.where((name) => name != normalized),
    ].take(maxEntries).toList(growable: false);
    notifyListeners();
    await (write?.call(jsonEncode(_functions)) ??
        storage.writeRecentFunctions(storagePath, jsonEncode(_functions)));
  }

  Future<void> clear() async {
    _functions = const [];
    _isLoaded = true;
    notifyListeners();
    await (write?.call('[]') ??
        storage.writeRecentFunctions(storagePath, '[]'));
  }
}
