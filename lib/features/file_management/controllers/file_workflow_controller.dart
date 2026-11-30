import 'dart:convert' show utf8;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../../app/state/workbook_state.dart';
import '../../../data/import_export/csv_engine.dart';
import '../../../data/import_export/csv_service.dart';
import '../../../data/import_export/xlsx_service.dart';
import '../../../data/persistence/file_persistence_service.dart';
import '../../../data/persistence/recent_files_service.dart';
import '../../../data/persistence/recovery_service.dart';
import '../../../domain/domain.dart';
import '../widgets/download_format_dialog.dart';
import '../widgets/export_summary_dialog.dart';
import '../widgets/recovery_prompt_dialog.dart';
import '../widgets/save_as_dialog.dart';
import '../widgets/unsaved_changes_dialog.dart';
import '../../print/dialogs/pdf_export_dialog.dart';
import '../../print/services/pdf_export_service.dart';

/// Coordinates file-level user workflows: Save, Save As, Open, New, Import, Export, and Crash Recovery.
class FileWorkflowController {
  final WorkbookState state;
  final FilePersistenceService persistenceService;
  final RecoveryService recoveryService;
  final RecentFilesService recentFilesService;
  final XlsxService xlsxService;
  final CsvService csvService;

  FileWorkflowController({
    required this.state,
    FilePersistenceService? persistenceService,
    RecoveryService? recoveryService,
    RecentFilesService? recentFilesService,
    XlsxService? xlsxService,
    CsvService? csvService,
    bool enableAutoSave = true,
  }) : persistenceService = persistenceService ?? FilePersistenceService(),
       recoveryService = recoveryService ?? RecoveryService(),
       recentFilesService = recentFilesService ?? RecentFilesService(),
       xlsxService = xlsxService ?? XlsxService(),
       csvService = csvService ?? const CsvService() {
    if (enableAutoSave) {
      this.recoveryService.startAutoSave(state);
    }
  }

  /// Saves the current workbook. If untitled, redirects to [saveAs].
  Future<bool> save({BuildContext? context}) async {
    if (kIsWeb || state.filePath == null || state.filePath!.isEmpty) {
      return saveAs(context: context);
    }

    try {
      final path = state.filePath!;
      await persistenceService.saveWorkbook(state.workbook, path);
      state.markClean(savedFilePath: path);
      await recoveryService.deleteJournal(state.workbook.id);

      final isXlsx =
          path.toLowerCase().endsWith('.xlsx') ||
          path.toLowerCase().endsWith('.xls');
      if (isXlsx) {
        await recentFilesService.addRecentFile(
          path,
          bytes: xlsxService.exportXlsx(state.workbook),
        );
      } else {
        await recentFilesService.addRecentFile(
          path,
          content: persistenceService.serializer.encode(state.workbook),
        );
      }

      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Workbook saved: ${p.basename(path)}'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return true;
    } catch (e) {
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save workbook: $e'),
            backgroundColor: const Color(0xFFC62828),
          ),
        );
      }
      return false;
    }
  }

  /// Prompts the user for a save location and saves the workbook.
  /// Displays the in-app Excel-style Save As dialog with format dropdown (GSHEET, XLSX, CSV, TSV).
  /// Cancel leaves current workbook and dirty flag unchanged.
  Future<bool> saveAs({BuildContext? context}) async {
    final String suggested;
    if (state.filePath != null && state.filePath!.isNotEmpty) {
      suggested = p.basename(state.filePath!);
    } else if (state.title.isNotEmpty && state.title != 'Untitled') {
      suggested = state.title;
    } else {
      suggested = 'Book1.xlsx';
    }

    SaveAsResult? dialogResult;
    if (context != null && context.mounted) {
      dialogResult = await SaveAsDialog.show(
        context,
        initialFileName: suggested,
        activeSheetName: state.activeWorksheet.name,
      );
      if (dialogResult == null) {
        // User cancelled in Save As dialog — leave workbook completely unchanged
        return false;
      }
    }

    final String selectedFileName;
    final SaveAsFormat selectedFormat;
    if (dialogResult != null) {
      selectedFileName = dialogResult.fileName;
      selectedFormat = dialogResult.format;
    } else {
      selectedFileName = normalizeWorkbookExtension(
        suggested,
        defaultExtension: 'xlsx',
      );
      selectedFormat =
          SaveAsFormat.fromExtension(p.extension(selectedFileName)) ??
          SaveAsFormat.xlsx;
    }

    final Uint8List bytes;
    switch (selectedFormat) {
      case SaveAsFormat.xlsx:
        bytes = xlsxService.exportXlsx(state.workbook);
        break;
      case SaveAsFormat.gsheet:
        final jsonString = persistenceService.serializer.encode(state.workbook);
        bytes = Uint8List.fromList(utf8.encode(jsonString));
        break;
      case SaveAsFormat.csv:
        bytes = csvService.exportSheetBytes(
          state.activeWorksheet,
          delimiter: CsvDelimiter.comma,
        );
        break;
      case SaveAsFormat.tsv:
        bytes = csvService.exportSheetBytes(
          state.activeWorksheet,
          delimiter: CsvDelimiter.tab,
        );
        break;
      case SaveAsFormat.pdf:
        bytes = await PdfExportService.generatePdfBytes(
          workbook: state.workbook,
          options: const PdfExportOptions(),
          activeSheetIndex: state.workbook.activeSheetIndex,
        );
        break;
    }

    if (kIsWeb) {
      try {
        final ok = await persistenceService.saveExportAsDownload(
          bytes: bytes,
          fileName: selectedFileName,
          mimeType: selectedFormat.mimeType,
          dialogTitle: 'Save As',
        );
        if (!ok) return false;

        if (selectedFormat == SaveAsFormat.xlsx ||
            selectedFormat == SaveAsFormat.gsheet) {
          state.markClean(savedFilePath: selectedFileName);
          state.workbook.title = selectedFileName;
          if (selectedFormat == SaveAsFormat.xlsx) {
            await recentFilesService.addRecentFile(
              selectedFileName,
              bytes: bytes,
            );
          } else {
            await recentFilesService.addRecentFile(
              selectedFileName,
              content: persistenceService.serializer.encode(state.workbook),
            );
          }
          if (context != null && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Workbook saved as: $selectedFileName'),
                duration: const Duration(seconds: 2),
              ),
            );
          }
        } else {
          if (context != null && context.mounted) {
            final formatName = selectedFormat == SaveAsFormat.csv
                ? 'CSV'
                : 'TSV';
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Exported active sheet "${state.activeWorksheet.name}" as $formatName: $selectedFileName',
                ),
                duration: const Duration(seconds: 2),
              ),
            );
          }
        }
        return true;
      } catch (e) {
        if (context != null && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to save workbook: $e'),
              backgroundColor: const Color(0xFFC62828),
            ),
          );
        }
        return false;
      }
    }

    try {
      final path = await persistenceService.pickSaveLocation(
        suggestedName: selectedFileName,
        allowedExtensions: [selectedFormat.extension],
        bytes: bytes,
      );

      if (path == null) {
        return false; // User cancelled OS picker — leave workbook unchanged
      }

      final savedFileName = p.basename(path);

      if (selectedFormat == SaveAsFormat.xlsx ||
          selectedFormat == SaveAsFormat.gsheet) {
        await persistenceService.saveWorkbook(state.workbook, path);
        state.markClean(savedFilePath: path);
        state.workbook.title = savedFileName;
        await recoveryService.deleteJournal(state.workbook.id);

        if (selectedFormat == SaveAsFormat.xlsx) {
          await recentFilesService.addRecentFile(path, bytes: bytes);
        } else {
          await recentFilesService.addRecentFile(
            path,
            content: persistenceService.serializer.encode(state.workbook),
          );
        }

        if (context != null && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Workbook saved as: $savedFileName'),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } else {
        await persistenceService.saveRawBytes(bytes, path);

        if (context != null && context.mounted) {
          final formatName = selectedFormat == SaveAsFormat.csv ? 'CSV' : 'TSV';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Exported active sheet "${state.activeWorksheet.name}" as $formatName: $savedFileName',
              ),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
      return true;
    } catch (e) {
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save workbook: $e'),
            backgroundColor: const Color(0xFFC62828),
          ),
        );
      }
      return false;
    }
  }

  /// Opens an existing workbook using the file picker.
  ///
  /// Prompts to save unsaved changes first if the current workbook is dirty.
  Future<bool> open({BuildContext? context}) async {
    if (state.isDirty && context != null && context.mounted) {
      final action = await UnsavedChangesDialog.show(
        context,
        fileName: state.filePath != null
            ? p.basename(state.filePath!)
            : state.title,
      );

      if (action == null || action == UnsavedChangesAction.cancel) {
        return false;
      }

      if (action == UnsavedChangesAction.save) {
        if (!context.mounted) return false;
        final saved = await save(context: context);
        if (!saved) return false;
      }
    }

    try {
      if (kIsWeb) {
        final loaded = await persistenceService.pickAndLoadWorkbook();
        if (loaded == null) return false;
        state.loadWorkbook(loaded.workbook, filePath: loaded.name);
        await recentFilesService.addRecentFile(
          loaded.name,
          content: persistenceService.serializer.encode(loaded.workbook),
        );
        if (context != null && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Loaded ${loaded.name}'),
              duration: const Duration(seconds: 2),
            ),
          );
        }
        return true;
      }

      final path = await persistenceService.pickOpenLocation();
      if (path == null) return false;

      if (context != null && !context.mounted) return false;
      return await openFromPath(path, context: context);
    } catch (e) {
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to open file: $e'),
            backgroundColor: const Color(0xFFC62828),
          ),
        );
      }
      return false;
    }
  }

  /// Imports an external Excel .xlsx workbook.
  /// Confirms unsaved changes first if the current workbook is dirty.
  Future<bool> importXlsx({BuildContext? context}) async {
    if (state.isDirty && context != null && context.mounted) {
      final action = await UnsavedChangesDialog.show(
        context,
        fileName: state.filePath != null
            ? p.basename(state.filePath!)
            : state.title,
      );

      if (action == null || action == UnsavedChangesAction.cancel) {
        return false;
      }

      if (action == UnsavedChangesAction.save) {
        if (!context.mounted) return false;
        final saved = await save(context: context);
        if (!saved) return false;
      }
    }

    try {
      final imported = await xlsxService.pickAndImportWorkbook();
      if (imported == null) return false; // user cancelled

      state.loadWorkbook(imported.workbook, filePath: imported.name);
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Imported Excel workbook: ${imported.name}'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return true;
    } catch (e) {
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to import Excel workbook: $e'),
            backgroundColor: const Color(0xFFC62828),
          ),
        );
      }
      return false;
    }
  }

  /// Downloads the current workbook as a native Grid Sheet (.gsheet) file.
  Future<bool> downloadGsheet({BuildContext? context}) async {
    try {
      final baseTitle = state.title.isNotEmpty ? state.title : 'Workbook';
      final fileName = formatWorkbookFileName(
        baseTitle,
        targetFormat: 'gsheet',
      );
      final ok = await persistenceService.downloadGsheet(
        state.workbook,
        suggestedName: fileName,
      );
      if (ok && context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Downloaded Grid Sheet workbook: $fileName'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
      return ok;
    } catch (e) {
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to download Grid Sheet workbook: $e'),
            backgroundColor: const Color(0xFFC62828),
          ),
        );
      }
      return false;
    }
  }

  /// Downloads the current workbook as a genuine Microsoft Excel (.xlsx) file,
  /// reporting summary statistics and preserved features.
  Future<bool> downloadXlsx({
    BuildContext? context,
    bool showSummary = true,
  }) async {
    try {
      final baseTitle = state.title.isNotEmpty ? state.title : 'Workbook';
      final fileName = formatWorkbookFileName(baseTitle, targetFormat: 'xlsx');
      final result = await xlsxService.exportAndDownloadWithSummary(
        state.workbook,
        suggestedName: fileName,
      );
      if (result.success && context != null && context.mounted) {
        if (showSummary) {
          await ExportSummaryDialog.show(
            context,
            summary: result.summary,
            fileName: result.fileName,
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Downloaded Excel workbook: ${result.fileName}'),
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
      return result.success;
    } catch (e) {
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to export Excel workbook: $e'),
            backgroundColor: const Color(0xFFC62828),
          ),
        );
      }
      return false;
    }
  }

  /// Displays the download format selection dialog, letting the user choose
  /// between native Grid Sheet (.gsheet) and Microsoft Excel (.xlsx).
  Future<void> showDownloadDialog(BuildContext context) async {
    final format = await DownloadFormatDialog.show(context, state: state);
    if (format == null || !context.mounted) return;

    if (format == DownloadFormat.gsheet) {
      await downloadGsheet(context: context);
    } else if (format == DownloadFormat.xlsx) {
      await downloadXlsx(context: context);
    }
  }

  /// Exports the entire workbook as a genuine Microsoft Excel .xlsx file.
  Future<bool> exportXlsx({BuildContext? context}) async {
    return downloadXlsx(context: context, showSummary: true);
  }

  /// Exports the active worksheet as a CSV file.
  Future<bool> exportCsv({BuildContext? context}) async {
    try {
      final res = await csvService.exportActiveSheet(
        state,
        delimiter: CsvDelimiter.comma,
      );
      if (res.success && context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Exported ${state.activeWorksheet.name} to CSV (${res.rowsAffected} rows)',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
        return true;
      }
      return false;
    } catch (e) {
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to export CSV: $e'),
            backgroundColor: const Color(0xFFC62828),
          ),
        );
      }
      return false;
    }
  }

  /// Exports the active worksheet as a TSV file.
  Future<bool> exportTsv({BuildContext? context}) async {
    try {
      final res = await csvService.exportActiveSheet(
        state,
        delimiter: CsvDelimiter.tab,
      );
      if (res.success && context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Exported ${state.activeWorksheet.name} to TSV (${res.rowsAffected} rows)',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
        return true;
      }
      return false;
    } catch (e) {
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to export TSV: $e'),
            backgroundColor: const Color(0xFFC62828),
          ),
        );
      }
      return false;
    }
  }

  /// Displays the Direct PDF Export & Report Designer dialog.
  Future<void> exportPdf({required BuildContext context}) async {
    await PdfExportDialog.show(context, state: state);
  }

  /// Loads and opens a workbook directly from [filePath].
  Future<bool> openFromPath(String filePath, {BuildContext? context}) async {
    if (state.isDirty && context != null && context.mounted) {
      final action = await UnsavedChangesDialog.show(
        context,
        fileName: state.filePath != null
            ? p.basename(state.filePath!)
            : state.title,
      );

      if (action == null || action == UnsavedChangesAction.cancel) {
        return false;
      }

      if (action == UnsavedChangesAction.save) {
        if (!context.mounted) return false;
        final saved = await save(context: context);
        if (!saved) return false;
      }
    }

    try {
      final workbook = await persistenceService.loadWorkbook(filePath);
      state.loadWorkbook(workbook, filePath: filePath);
      final isXlsx =
          filePath.toLowerCase().endsWith('.xlsx') ||
          filePath.toLowerCase().endsWith('.xls');
      if (isXlsx) {
        await recentFilesService.addRecentFile(
          filePath,
          bytes: xlsxService.exportXlsx(workbook),
        );
      } else {
        await recentFilesService.addRecentFile(
          filePath,
          content: persistenceService.serializer.encode(workbook),
        );
      }

      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Loaded ${p.basename(filePath)}'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return true;
    } catch (e) {
      if (context != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load workbook: $e'),
            backgroundColor: const Color(0xFFC62828),
          ),
        );
      }
      return false;
    }
  }

  /// Creates a new default blank workbook, confirming unsaved changes first.
  Future<bool> newWorkbook({BuildContext? context}) async {
    if (state.isDirty && context != null && context.mounted) {
      final action = await UnsavedChangesDialog.show(
        context,
        fileName: state.filePath != null
            ? p.basename(state.filePath!)
            : state.title,
      );

      if (action == null || action == UnsavedChangesAction.cancel) {
        return false;
      }

      if (action == UnsavedChangesAction.save) {
        if (!context.mounted) return false;
        final saved = await save(context: context);
        if (!saved) return false;
      }
    }

    final newWb = Workbook.createDefault();
    state.loadWorkbook(newWb, filePath: null);
    return true;
  }

  /// Checks for any orphaned crash recovery journals on startup and prompts the user.
  Future<void> checkRecoveryOnStartup(BuildContext context) async {
    if (kIsWeb) return;
    final journals = await recoveryService.scanOrphanedJournals();
    if (journals.isEmpty || !context.mounted) return;

    // Prompt for the most recent recovery journal
    final mostRecent = journals.reduce(
      (a, b) => a.savedAt.isAfter(b.savedAt) ? a : b,
    );

    final action = await RecoveryPromptDialog.show(context, info: mostRecent);
    if (action == RecoveryAction.restore) {
      try {
        final recoveredWb = await recoveryService.recoverWorkbook(
          mostRecent.journalPath,
        );
        state.loadWorkbook(recoveredWb, filePath: mostRecent.originalFilePath);
        // Note: mark as dirty because it contains recovered unsaved edits
        // State is refreshed with recovered contents
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to restore recovered workbook: $e'),
              backgroundColor: const Color(0xFFC62828),
            ),
          );
        }
      }
    } else {
      // Discard
      await recoveryService.deleteJournalByPath(mostRecent.journalPath);
    }
  }

  /// Disposes background timers and services.
  void dispose() {
    recoveryService.dispose();
  }
}
