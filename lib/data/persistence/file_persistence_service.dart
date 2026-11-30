import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../domain/domain.dart';
import '../import_export/csv_engine.dart';
import '../import_export/csv_service.dart';
import '../import_export/xlsx_service.dart';
import '../serialization/gsheet_format.dart';
import '../serialization/workbook_serializer.dart';
import 'recent_files_service.dart';
import 'sample_workbooks.dart';
import 'web_file_saver.dart';

/// Formats a workbook file name for download/export with the given [targetExtension].
///
/// Rules:
/// - Preserves the base name of [fileName].
/// - Replaces any existing spreadsheet extension (.gsheet, .xlsx, .xls, .csv, .tsv, .json)
///   with [targetExtension].
/// - Strips duplicate/stacked extensions (e.g. 'Expenses 2024.gsheet.xlsx' -> 'Expenses 2024.xlsx').
/// - Strips invalid file system characters: `\ / : * ? " < > |`
/// - Handles empty/whitespace strings by falling back to [fallbackName] ('Workbook').
/// - Preserves valid spaces, Unicode characters, and hyphens safely.
String formatWorkbookFileName(
  String? fileName, {
  String? targetExtension,
  String? targetFormat,
  String fallbackName = 'Workbook',
}) {
  final ext = targetExtension ?? targetFormat ?? 'xlsx';
  final cleanExt = ext.startsWith('.')
      ? ext.substring(1).toLowerCase()
      : ext.toLowerCase();

  var raw = (fileName ?? '').trim();
  if (raw.isEmpty) {
    return '$fallbackName.$cleanExt';
  }

  // If raw is an absolute filesystem path or starts with directory separators,
  // extract the basename first.
  if (RegExp(r'^[a-zA-Z]:[\\/]').hasMatch(raw) ||
      raw.startsWith('/') ||
      raw.startsWith(r'\') ||
      raw.startsWith('./') ||
      raw.startsWith(r'.\')) {
    raw = p.basename(raw);
  }

  final extPattern = RegExp(
    r'\.(xlsx|gsheet|xls|csv|tsv|json)$',
    caseSensitive: false,
  );
  while (extPattern.hasMatch(raw)) {
    raw = raw.replaceFirst(extPattern, '');
  }

  raw = raw.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();

  if (raw.isEmpty || raw == '.') {
    raw = fallbackName;
  }

  return '$raw.$cleanExt';
}

/// Ensures [filePath] has a valid workbook extension (`.xlsx` or `.gsheet`)
/// and prevents duplicate extensions like `.xlsx.xlsx` or `.gsheet.gsheet`.
String normalizeWorkbookExtension(
  String filePath, {
  String defaultExtension = 'xlsx',
}) {
  var path = filePath.trim();
  if (path.isEmpty) return path;

  // Clean trailing duplicate extensions (e.g., Book1.xlsx.xlsx or Book1.gsheet.xlsx.xlsx)
  final doubleExtPattern = RegExp(
    r'(\.(xlsx|gsheet|xls|csv|tsv))+$',
    caseSensitive: false,
  );
  final match = doubleExtPattern.firstMatch(path);
  if (match != null) {
    final matchedText = match.group(0)!;
    final parts = matchedText
        .split('.')
        .where((s) => s.isNotEmpty)
        .map((s) => s.toLowerCase())
        .toList();
    if (parts.isNotEmpty) {
      final base = path.substring(0, match.start);
      final lastExt = parts.last;
      return '$base.$lastExt';
    }
  }

  // If no recognized extension exists, append defaultExtension
  final lower = path.toLowerCase();
  if (!lower.endsWith('.xlsx') &&
      !lower.endsWith('.gsheet') &&
      !lower.endsWith('.xls') &&
      !lower.endsWith('.csv') &&
      !lower.endsWith('.tsv')) {
    final cleanExt = defaultExtension.startsWith('.')
        ? defaultExtension.substring(1)
        : defaultExtension;
    return '$path.$cleanExt';
  }

  return path;
}

/// Service responsible for file-level operations, atomic persistence,
/// and file dialog picker interactions for `.xlsx` (default) and `.gsheet` workbooks.
class FilePersistenceService {
  final WorkbookSerializer serializer;
  final XlsxService xlsxService;

  FilePersistenceService({
    WorkbookSerializer? serializer,
    XlsxService? xlsxService,
  }) : serializer = serializer ?? const WorkbookSerializer(),
       xlsxService = xlsxService ?? XlsxService();

  /// Saves [workbook] to [filePath] atomically using a write-to-temp and rename strategy.
  ///
  /// Automatically detects format from extension:
  /// - `.xlsx` / `.xls`: Genuine OpenXML Microsoft Excel binary workbook
  /// - `.csv`: Active sheet comma-separated values (UTF-8)
  /// - `.tsv`: Active sheet tab-separated values (UTF-8)
  /// - `.gsheet` / other: Grid Sheet UTF-8 JSON format
  Future<void> saveWorkbook(Workbook workbook, String filePath) async {
    final normalizedPath = p.normalize(filePath);
    final tmpPath = '$normalizedPath.tmp';
    final targetFile = File(normalizedPath);
    final tmpFile = File(tmpPath);

    // Ensure directory exists
    final parentDir = targetFile.parent;
    if (!await parentDir.exists()) {
      await parentDir.create(recursive: true);
    }

    final lower = normalizedPath.toLowerCase();
    final isXlsx = lower.endsWith('.xlsx') || lower.endsWith('.xls');
    final isCsv = lower.endsWith('.csv');
    final isTsv = lower.endsWith('.tsv');

    try {
      // 1. Write to temporary file with flush
      if (isXlsx) {
        final bytes = xlsxService.exportXlsx(workbook);
        await tmpFile.writeAsBytes(bytes, flush: true);
      } else if (isCsv) {
        final bytes = const CsvService().exportSheetBytes(
          workbook.activeSheet,
          delimiter: CsvDelimiter.comma,
        );
        await tmpFile.writeAsBytes(bytes, flush: true);
      } else if (isTsv) {
        final bytes = const CsvService().exportSheetBytes(
          workbook.activeSheet,
          delimiter: CsvDelimiter.tab,
        );
        await tmpFile.writeAsBytes(bytes, flush: true);
      } else {
        final jsonString = serializer.encode(workbook);
        await tmpFile.writeAsString(jsonString, encoding: utf8, flush: true);
      }

      // 2. Atomically rename/replace target file
      // On Windows File.rename can fail if destination exists, so delete target first
      if (!kIsWeb && Platform.isWindows && await targetFile.exists()) {
        await targetFile.delete();
      }
      await tmpFile.rename(normalizedPath);
    } catch (e) {
      // Clean up temp file on failure
      if (await tmpFile.exists()) {
        try {
          await tmpFile.delete();
        } catch (_) {}
      }
      rethrow;
    }
  }

  /// Saves raw [bytes] to [filePath] atomically using a write-to-temp and rename strategy.
  Future<void> saveRawBytes(Uint8List bytes, String filePath) async {
    final normalizedPath = p.normalize(filePath);
    final tmpPath = '$normalizedPath.tmp';
    final targetFile = File(normalizedPath);
    final tmpFile = File(tmpPath);

    final parentDir = targetFile.parent;
    if (!await parentDir.exists()) {
      await parentDir.create(recursive: true);
    }

    try {
      await tmpFile.writeAsBytes(bytes, flush: true);
      if (!kIsWeb && Platform.isWindows && await targetFile.exists()) {
        await targetFile.delete();
      }
      await tmpFile.rename(normalizedPath);
    } catch (e) {
      if (await tmpFile.exists()) {
        try {
          await tmpFile.delete();
        } catch (_) {}
      }
      rethrow;
    }
  }

  /// Saves or triggers a download for arbitrary [bytes] across Web and Desktop platforms.
  Future<bool> saveExportAsDownload({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    String? dialogTitle,
  }) async {
    try {
      if (kIsWeb) {
        final savedName = await saveFileOnWeb(
          bytes: bytes,
          suggestedName: fileName,
          mimeType: mimeType,
        );
        return savedName != null;
      }

      final dynamic uri = await FilePicker.saveFile(
        dialogTitle: dialogTitle ?? 'Save File',
        fileName: fileName,
        bytes: bytes,
        mimeType: mimeType,
      );
      return uri != null;
    } catch (_) {
      return false;
    }
  }

  /// Loads a [Workbook] from [filePath].
  /// Supports Microsoft Excel `.xlsx` (default), native `.gsheet`, sample templates, and cached files.
  ///
  /// Throws [FileSystemException] if file doesn't exist,
  /// or [WorkbookLoadException] / [XlsxException] if the file format or schema is invalid.
  Future<Workbook> loadWorkbook(String filePath) async {
    // 1. Check if this is a known sample workbook template
    if (SampleWorkbooks.isSample(filePath)) {
      final sample = SampleWorkbooks.getSample(filePath);
      if (sample != null) return sample;
    }

    // 2. Desktop / Local filesystem read
    if (!kIsWeb) {
      final file = File(filePath);
      if (await file.exists()) {
        final lower = filePath.toLowerCase();
        if (lower.endsWith('.xlsx') || lower.endsWith('.xls')) {
          final bytes = await file.readAsBytes();
          return xlsxService.importXlsx(
            bytes,
            defaultTitle: p.basename(filePath),
          );
        }

        final content = await file.readAsString(encoding: utf8);
        return serializer.decode(content);
      }
    }

    // 3. Check if binary bytes or content was cached in memory (e.g. on Web)
    final cachedBytes = RecentFilesService().getCachedBytes(filePath);
    if (cachedBytes != null) {
      return xlsxService.importXlsx(
        cachedBytes,
        defaultTitle: p.basename(filePath),
      );
    }

    final cached = RecentFilesService().getCachedContent(filePath);
    if (cached != null) {
      final lower = filePath.toLowerCase();
      if (lower.endsWith('.xlsx') || lower.endsWith('.xls')) {
        try {
          final decoded = base64Decode(cached);
          return xlsxService.importXlsx(
            decoded,
            defaultTitle: p.basename(filePath),
          );
        } catch (_) {}
      }
      return serializer.decode(cached);
    }

    throw FileSystemException('File not found', filePath);
  }

  /// Displays file picker and directly decodes a [Workbook] from picked file or bytes.
  /// Works across both Web and Desktop platforms, supporting both `.xlsx` and `.gsheet`.
  Future<({Workbook workbook, String name})?> pickAndLoadWorkbook({
    String? initialDirectory,
  }) async {
    try {
      final result = await FilePicker.pickFiles(
        dialogTitle: 'Open Excel or Grid Sheet Workbook',
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls', kGsheetExtension],
        initialDirectory: initialDirectory,
      );

      if (result.isNotEmpty) {
        final picked = result.first;
        final bytes = await picked.xFile.readAsBytes();
        if (bytes.isNotEmpty) {
          final isXlsx =
              picked.name.toLowerCase().endsWith('.xlsx') ||
              picked.name.toLowerCase().endsWith('.xls');
          if (isXlsx) {
            final wb = xlsxService.importXlsx(bytes, defaultTitle: picked.name);
            return (workbook: wb, name: picked.name);
          } else {
            final content = utf8.decode(bytes);
            final wb = serializer.decode(content);
            return (workbook: wb, name: picked.name);
          }
        }
      }
    } catch (_) {
      rethrow;
    }
    return null;
  }

  /// Downloads or saves [workbook] in browser/desktop environment.
  /// Supports both standard Microsoft Excel (`.xlsx`) and native Grid Sheet (`.gsheet`).
  Future<bool> saveWorkbookAsDownload(
    Workbook workbook, {
    String? suggestedName,
    String targetFormat = 'xlsx',
  }) async {
    try {
      final isGsheet =
          targetFormat.toLowerCase() == 'gsheet' ||
          (suggestedName != null &&
              suggestedName.toLowerCase().endsWith('.gsheet'));
      final targetExt = isGsheet ? 'gsheet' : 'xlsx';
      final baseTitle =
          suggestedName ??
          (workbook.title.isNotEmpty ? workbook.title : 'Workbook');
      final fileName = formatWorkbookFileName(
        baseTitle,
        targetExtension: targetExt,
      );

      final Uint8List bytes;
      final String mimeType;

      if (isGsheet) {
        final jsonString = serializer.encode(workbook);
        bytes = Uint8List.fromList(utf8.encode(jsonString));
        mimeType = 'application/json';
      } else {
        bytes = xlsxService.exportXlsx(workbook);
        mimeType =
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      }

      if (kIsWeb) {
        final savedName = await saveFileOnWeb(
          bytes: bytes,
          suggestedName: fileName,
          mimeType: mimeType,
        );
        return savedName != null;
      }

      final dynamic uri = await FilePicker.saveFile(
        dialogTitle: isGsheet
            ? 'Download Grid Sheet Workbook'
            : 'Download Excel Workbook',
        fileName: fileName,
        bytes: bytes,
        mimeType: mimeType,
      );
      return uri != null;
    } catch (_) {
      return false;
    }
  }

  /// Downloads [workbook] as native Grid Sheet (.gsheet) format.
  Future<bool> downloadGsheet(Workbook workbook, {String? suggestedName}) =>
      saveWorkbookAsDownload(
        workbook,
        suggestedName: suggestedName,
        targetFormat: 'gsheet',
      );

  /// Downloads [workbook] as standard Microsoft Excel (.xlsx) format.
  Future<bool> downloadXlsx(Workbook workbook, {String? suggestedName}) =>
      saveWorkbookAsDownload(
        workbook,
        suggestedName: suggestedName,
        targetFormat: 'xlsx',
      );

  /// Displays the native file picker to pick an `.xlsx` or `.gsheet` file to open.
  ///
  /// Returns the selected file path, or `null` if the user cancelled.
  Future<String?> pickOpenLocation({String? initialDirectory}) async {
    try {
      final result = await FilePicker.pickFiles(
        dialogTitle: 'Open Excel or Grid Sheet Workbook',
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls', kGsheetExtension],
        initialDirectory: initialDirectory,
      );

      if (result.isNotEmpty && result.first.path != null) {
        return result.first.path;
      }
    } catch (_) {
      // Return null if file picker cannot be displayed (e.g. headless test environment)
    }
    return null;
  }

  /// Displays the native Windows Save As dialog to select a location and filename.
  ///
  /// Defaults to `.xlsx` file format and handles folder navigation, filename input,
  /// file-type dropdown, and overwrite confirmation natively.
  /// Returns the target file path, or `null` if the user cancelled.
  Future<String?> pickSaveLocation({
    String? suggestedName,
    String? initialDirectory,
    Uint8List? bytes,
    List<String>? allowedExtensions,
  }) async {
    try {
      var fileName = suggestedName ?? 'Book1.xlsx';
      fileName = normalizeWorkbookExtension(fileName, defaultExtension: 'xlsx');

      final dynamic result = await FilePicker.saveFile(
        dialogTitle: 'Save As',
        fileName: fileName,
        bytes: bytes ?? Uint8List(0),
        initialDirectory: initialDirectory,
      );

      if (result != null) {
        String path;
        if (result is String) {
          if (result.startsWith('file://')) {
            try {
              path = Uri.parse(result).toFilePath();
            } catch (_) {
              path = result;
            }
          } else {
            path = result;
          }
        } else {
          try {
            final dynamic res = result;
            if (res.scheme == 'file') {
              path = res.toFilePath();
            } else {
              path = res.toString();
            }
          } catch (_) {
            path = result.toString();
          }
        }

        if (path.isNotEmpty) {
          return normalizeWorkbookExtension(path, defaultExtension: 'xlsx');
        }
      }
    } catch (_) {
      // Return null if file picker cannot be displayed (e.g. headless test environment)
    }
    return null;
  }
}
