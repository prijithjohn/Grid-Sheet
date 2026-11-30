import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

/// Service managing recent files list persisted to local application storage on Desktop
/// and memory/session registry on Web.
class RecentFilesService {
  final String? customStoragePath;
  final int maxEntries;

  static final List<String> _inMemoryRecents = [];
  static final Set<String> _inMemoryPinned = {};
  static final Map<String, String> _cachedContents = {};

  static final Map<String, Uint8List> _cachedBytes = {};

  /// Clears in-memory recent files, pinned files, and caches (for test isolation).
  static void clearForTesting() {
    _inMemoryRecents.clear();
    _inMemoryPinned.clear();
    _cachedContents.clear();
    _cachedBytes.clear();
  }

  RecentFilesService({this.customStoragePath, this.maxEntries = 10});

  File get _storageFile {
    if (kIsWeb) {
      return File('');
    }
    if (customStoragePath != null) {
      return File(customStoragePath!);
    }

    final String basePath;
    if (Platform.isWindows) {
      basePath =
          Platform.environment['LOCALAPPDATA'] ??
          Platform.environment['APPDATA'] ??
          Directory.systemTemp.path;
    } else if (Platform.isMacOS) {
      basePath = p.join(
        Platform.environment['HOME'] ?? Directory.systemTemp.path,
        'Library',
        'Application Support',
      );
    } else if (Platform.isLinux) {
      basePath =
          Platform.environment['XDG_CONFIG_HOME'] ??
          p.join(
            Platform.environment['HOME'] ?? Directory.systemTemp.path,
            '.config',
          );
    } else {
      basePath = Directory.systemTemp.path;
    }

    return File(p.join(basePath, 'GridSheet', 'recent_files.json'));
  }

  File get _pinnedStorageFile {
    if (kIsWeb) {
      return File('');
    }
    if (customStoragePath != null) {
      final dir = p.dirname(customStoragePath!);
      return File(p.join(dir, 'pinned_files.json'));
    }

    final String basePath;
    if (Platform.isWindows) {
      basePath =
          Platform.environment['LOCALAPPDATA'] ??
          Platform.environment['APPDATA'] ??
          Directory.systemTemp.path;
    } else if (Platform.isMacOS) {
      basePath = p.join(
        Platform.environment['HOME'] ?? Directory.systemTemp.path,
        'Library',
        'Application Support',
      );
    } else if (Platform.isLinux) {
      basePath =
          Platform.environment['XDG_CONFIG_HOME'] ??
          p.join(
            Platform.environment['HOME'] ?? Directory.systemTemp.path,
            '.config',
          );
    } else {
      basePath = Directory.systemTemp.path;
    }

    return File(p.join(basePath, 'GridSheet', 'pinned_files.json'));
  }

  /// Retrieves the list of pinned file paths or names.
  Future<Set<String>> getPinnedFiles() async {
    if (kIsWeb) {
      return Set<String>.unmodifiable(_inMemoryPinned);
    }
    try {
      final file = _pinnedStorageFile;
      if (!await file.exists()) {
        return Set<String>.unmodifiable(_inMemoryPinned);
      }

      final content = await file.readAsString(encoding: utf8);
      final dynamic decoded = jsonDecode(content);
      if (decoded is List) {
        final set = decoded.whereType<String>().toSet();
        set.addAll(_inMemoryPinned);
        return set;
      }
    } catch (_) {}
    return Set<String>.unmodifiable(_inMemoryPinned);
  }

  /// Toggles pinned state for [filePath].
  Future<void> togglePin(String filePath) async {
    if (_inMemoryPinned.contains(filePath)) {
      _inMemoryPinned.remove(filePath);
    } else {
      _inMemoryPinned.add(filePath);
    }

    if (kIsWeb) return;
    try {
      final file = _pinnedStorageFile;
      if (!await file.parent.exists()) {
        await file.parent.create(recursive: true);
      }
      await file.writeAsString(
        jsonEncode(_inMemoryPinned.toList()),
        encoding: utf8,
        flush: true,
      );
    } catch (_) {}
  }

  /// Checks if [filePath] is pinned.
  bool isPinned(String filePath) {
    return _inMemoryPinned.contains(filePath);
  }

  /// Retrieves the list of recent file paths or names.
  Future<List<String>> getRecentFiles() async {
    if (kIsWeb) {
      return List<String>.unmodifiable(_inMemoryRecents);
    }
    try {
      final file = _storageFile;
      if (!await file.exists()) {
        return List<String>.unmodifiable(_inMemoryRecents);
      }

      final content = await file.readAsString(encoding: utf8);
      final dynamic decoded = jsonDecode(content);
      if (decoded is List) {
        final list = decoded.whereType<String>().toList();
        for (final item in _inMemoryRecents) {
          if (!list.contains(item)) {
            list.insert(0, item);
          }
        }
        return list.take(maxEntries).toList();
      }
    } catch (_) {}
    return List<String>.unmodifiable(_inMemoryRecents);
  }

  /// Returns cached serialized content for [filePath] if available.
  String? getCachedContent(String filePath) {
    return _cachedContents[filePath];
  }

  /// Caches serialized content for [filePath].
  void setCachedContent(String filePath, String content) {
    _cachedContents[filePath] = content;
  }

  /// Returns cached binary bytes for [filePath] if available.
  Uint8List? getCachedBytes(String filePath) {
    return _cachedBytes[filePath];
  }

  /// Caches binary bytes for [filePath].
  void setCachedBytes(String filePath, Uint8List bytes) {
    _cachedBytes[filePath] = bytes;
  }

  /// Adds [filePath] to recent files, placing it at the top and deduplicating.
  /// Optionally stores serialized [content] or binary [bytes] for web or instant recovery.
  Future<void> addRecentFile(
    String filePath, {
    String? content,
    Uint8List? bytes,
  }) async {
    _inMemoryRecents.remove(filePath);
    _inMemoryRecents.insert(0, filePath);
    if (_inMemoryRecents.length > maxEntries) {
      _inMemoryRecents.removeRange(maxEntries, _inMemoryRecents.length);
    }

    if (content != null) {
      _cachedContents[filePath] = content;
    }
    if (bytes != null) {
      _cachedBytes[filePath] = bytes;
    }

    if (kIsWeb) return;
    try {
      final list = await getRecentFiles();
      final updated = [filePath, ...list.where((f) => f != filePath)];
      final trimmed = updated.take(maxEntries).toList();
      final file = _storageFile;
      if (!await file.parent.exists()) {
        await file.parent.create(recursive: true);
      }
      await file.writeAsString(
        jsonEncode(trimmed),
        encoding: utf8,
        flush: true,
      );
    } catch (_) {}
  }

  /// Removes [filePath] from recent files.
  Future<void> removeRecentFile(String filePath) async {
    _inMemoryRecents.remove(filePath);
    _cachedContents.remove(filePath);
    if (kIsWeb) return;
    try {
      final list = await getRecentFiles();
      final mutable = List<String>.from(list);
      if (mutable.remove(filePath)) {
        final file = _storageFile;
        await file.writeAsString(
          jsonEncode(mutable),
          encoding: utf8,
          flush: true,
        );
      }
    } catch (_) {}
  }

  /// Clears all recent files.
  Future<void> clearRecentFiles() async {
    _inMemoryRecents.clear();
    _cachedContents.clear();
    if (kIsWeb) return;
    try {
      final file = _storageFile;
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }
}
