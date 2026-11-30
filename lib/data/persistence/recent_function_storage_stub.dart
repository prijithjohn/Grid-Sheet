import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

String _storagePath(String? customStoragePath) {
  if (customStoragePath != null) return customStoragePath;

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

  return p.join(basePath, 'GridSheet', 'recent_functions.json');
}

Future<String?> readRecentFunctions(String? customStoragePath) async {
  final file = File(_storagePath(customStoragePath));
  if (!await file.exists()) return null;
  return file.readAsString(encoding: utf8);
}

Future<void> writeRecentFunctions(
  String? customStoragePath,
  String contents,
) async {
  final file = File(_storagePath(customStoragePath));
  await file.parent.create(recursive: true);
  await file.writeAsString(contents, encoding: utf8, flush: true);
}
