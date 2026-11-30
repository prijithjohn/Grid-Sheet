import 'dart:typed_data';

import 'web_file_saver_stub.dart'
    if (dart.library.html) 'web_file_saver_web.dart'
    as impl;

/// Cross-platform web file saving abstraction.
/// On Web: Uses File System Access API (showSaveFilePicker) when available,
/// with automatic cancellation detection and Blob download fallback.
/// On other platforms: Returns null (use native desktop FilePicker instead).
Future<String?> saveFileOnWeb({
  required Uint8List bytes,
  required String suggestedName,
  required String mimeType,
}) => impl.saveFileOnWeb(
  bytes: bytes,
  suggestedName: suggestedName,
  mimeType: mimeType,
);
