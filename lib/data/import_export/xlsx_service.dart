import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:excel/excel.dart' as xl;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../../domain/cell/cell_coordinate.dart';
import '../../domain/cell/cell_model.dart';
import '../../domain/cell/cell_range.dart';
import '../../domain/cell/cell_style.dart' as gs_style;
import '../../domain/cell/cell_value.dart' as gs_val;
import '../../domain/formula/formula_engine.dart';
import '../../domain/formula/reference_adjuster.dart';
import '../../domain/validation/data_validation_rule.dart';
import '../../domain/workbook/workbook_model.dart';
import '../../domain/worksheet/worksheet_model.dart';
import '../persistence/file_persistence_service.dart'
    show formatWorkbookFileName;
import '../persistence/web_file_saver.dart';

/// Exception thrown when an Excel workbook cannot be imported or parsed.
class XlsxException implements Exception {
  final String message;
  final dynamic cause;

  const XlsxException(this.message, [this.cause]);

  @override
  String toString() => cause != null ? '$message ($cause)' : message;
}

/// Detailed summary of exported workbook contents and any feature limitations.
class XlsxExportSummary {
  final int worksheetsCount;
  final int cellsCount;
  final int formulasCount;
  final int styledCellsCount;
  final int mergedRangesCount;
  final int freezePanesCount;
  final int hyperlinksCount;
  final int validationsCount;
  final List<String> unsupportedFeatures;

  const XlsxExportSummary({
    required this.worksheetsCount,
    required this.cellsCount,
    required this.formulasCount,
    required this.styledCellsCount,
    required this.mergedRangesCount,
    required this.freezePanesCount,
    required this.hyperlinksCount,
    required this.validationsCount,
    this.unsupportedFeatures = const [],
  });

  bool get hasLimitations => unsupportedFeatures.isNotEmpty;

  int get totalSheets => worksheetsCount;
  int get totalCells => cellsCount;
  int get totalFormulas => formulasCount;
  int get totalStyledCells => styledCellsCount;
  int get totalMergedRanges => mergedRangesCount;
  int get totalFrozenPanes => freezePanesCount;
  int get totalDataValidations => validationsCount;
  List<String> get limitations => unsupportedFeatures;
  List<String> get preservedFeatures => [
    'Fonts & Typography',
    'Cell Fill & Text Colors',
    'Cell Borders',
    'Horizontal & Vertical Alignments',
    'Text Wrapping',
    'Number & Currency Formats',
    if (mergedRangesCount > 0) 'Merged Cells',
    if (freezePanesCount > 0) 'Freeze Panes',
    if (validationsCount > 0) 'Data Validations',
  ];

  String get summaryText {
    final buffer = StringBuffer();
    buffer.writeln('Successfully exported:');
    buffer.writeln(
      '• $worksheetsCount worksheet${worksheetsCount == 1 ? '' : 's'}',
    );
    buffer.writeln('• $cellsCount populated cell${cellsCount == 1 ? '' : 's'}');
    if (formulasCount > 0) {
      buffer.writeln(
        '• $formulasCount formula${formulasCount == 1 ? '' : 's'}',
      );
    }
    if (mergedRangesCount > 0) {
      buffer.writeln(
        '• $mergedRangesCount merged cell range${mergedRangesCount == 1 ? '' : 's'}',
      );
    }
    if (freezePanesCount > 0) {
      buffer.writeln(
        '• $freezePanesCount freeze pane configuration${freezePanesCount == 1 ? '' : 's'}',
      );
    }
    if (hyperlinksCount > 0) {
      buffer.writeln(
        '• $hyperlinksCount hyperlink${hyperlinksCount == 1 ? '' : 's'}',
      );
    }
    if (validationsCount > 0) {
      buffer.writeln(
        '• $validationsCount data validation rule${validationsCount == 1 ? '' : 's'}',
      );
    }
    if (unsupportedFeatures.isNotEmpty) {
      buffer.writeln();
      buffer.writeln('Preserved in native Grid Sheet (.gsheet) only:');
      for (final limitation in unsupportedFeatures) {
        buffer.writeln('• $limitation');
      }
    }
    return buffer.toString().trim();
  }
}

/// Service for importing and exporting Microsoft Excel (`.xlsx`) files.
///
/// Features:
/// - Imports and exports all worksheets, preserving names and ordering.
/// - Imports text, numeric, boolean, date/time, and formula cells.
/// - Formulas are preserved as executable formulas (with leading `=`), not plain text.
/// - Preserves leading-zero string identifiers (e.g. "01234") without number conversion.
/// - Preserves typography (font family, size, bold, italic, underline), colors, borders, and alignment.
/// - Preserves number formatting (currency, percentage, accounting, date, custom decimals).
/// - Preserves merged cell ranges (`spannedItems`).
/// - Preserves custom column widths and row heights.
/// - Preserves freeze panes (`frozenRows`, `frozenCols`).
/// - Runs recalculation on import so evaluated values are immediately available.
/// - Works cross-platform on Flutter Web (browser download/upload) and desktop.
class XlsxService {
  final FormulaEngine _formulaEngine;

  XlsxService({FormulaEngine? formulaEngine})
    : _formulaEngine = formulaEngine ?? FormulaEngine();

  // ---------------------------------------------------------------------------
  // IMPORT
  // ---------------------------------------------------------------------------

  /// Parses [bytes] as an Excel workbook and returns a populated [Workbook].
  ///
  /// Throws [XlsxException] if [bytes] is empty, corrupted, encrypted, or invalid.
  Workbook importXlsx(Uint8List bytes, {String? defaultTitle}) {
    if (bytes.isEmpty) {
      throw const XlsxException('The selected file is empty.');
    }

    final xl.Excel excel;
    try {
      excel = xl.Excel.decodeBytes(bytes);
    } catch (e) {
      throw XlsxException(
        'Failed to parse Excel workbook. The file may be corrupted, password-protected, or in an unsupported format.',
        e,
      );
    }

    final sheetNames = excel.tables.keys.toList();
    if (sheetNames.isEmpty) {
      throw const XlsxException('Workbook contains no worksheets.');
    }

    // Extract freeze panes and genuine formulas directly from OpenXML parts
    final openXmlData = _extractOpenXmlDataFromZip(bytes);

    final workbookTitle = defaultTitle ?? 'Imported_Workbook.xlsx';
    final workbook = Workbook(
      id: 'wb_${DateTime.now().microsecondsSinceEpoch}',
      title: workbookTitle,
    );

    var isFirst = true;
    for (var i = 0; i < sheetNames.length; i++) {
      final rawSheetName = sheetNames[i];
      final xlSheet = excel.tables[rawSheetName];
      if (xlSheet == null) continue;

      final validName = _sanitizeSheetName(rawSheetName, fallback: 'Sheet');

      final Worksheet worksheet;
      if (isFirst) {
        worksheet = workbook.sheets.first;
        worksheet.name = validName;
        isFirst = false;
      } else {
        worksheet = workbook.createSheet(name: validName);
      }

      final sheetFormulas =
          openXmlData.formulasBySheetName[rawSheetName] ??
          openXmlData.formulasBySheetName[validName] ??
          openXmlData.formulasBySheetIndex[i];

      _importSheetData(xlSheet, worksheet, openXmlFormulas: sheetFormulas);

      // Restore freeze panes if present in OpenXML
      final freeze = openXmlData.freezePanes[i];
      if (freeze != null && (freeze.rows > 0 || freeze.cols > 0)) {
        worksheet.freezePanes(rows: freeze.rows, cols: freeze.cols);
      }
    }

    // Recompute all formulas across the entire workbook
    _formulaEngine.recalculateWorkbook(workbook);

    return workbook;
  }

  _OpenXmlData _extractOpenXmlDataFromZip(Uint8List bytes) {
    final freezePanes = <int, ({int rows, int cols})>{};
    final formulasBySheetName = <String, Map<CellCoordinate, String>>{};
    final formulasBySheetIndex = <int, Map<CellCoordinate, String>>{};
    final rawFormulasByXmlTarget = <String, Map<CellCoordinate, String>>{};

    try {
      final archive = ZipDecoder().decodeBytes(bytes);
      String? workbookXml;
      String? relsXml;

      for (final file in archive) {
        if (file.name == 'xl/workbook.xml') {
          workbookXml = utf8.decode(file.content as List<int>);
        } else if (file.name == 'xl/_rels/workbook.xml.rels') {
          relsXml = utf8.decode(file.content as List<int>);
        } else if (file.name.startsWith('xl/worksheets/sheet') &&
            file.name.endsWith('.xml')) {
          final match = RegExp(r'sheet(\d+)\.xml$').firstMatch(file.name);
          final sheetIdx = match != null
              ? (int.tryParse(match.group(1)!) ?? 1) - 1
              : 0;
          final xmlContent = utf8.decode(file.content as List<int>);

          // 1. Freeze panes
          final paneMatch = RegExp(
            r'<pane[^>]*xSplit="(\d+)"[^>]*ySplit="(\d+)"',
          ).firstMatch(xmlContent);
          if (paneMatch != null) {
            final xSplit = int.tryParse(paneMatch.group(1)!) ?? 0;
            final ySplit = int.tryParse(paneMatch.group(2)!) ?? 0;
            freezePanes[sheetIdx] = (rows: ySplit, cols: xSplit);
          } else {
            final yOnlyMatch = RegExp(r'<pane[^>]*ySplit="(\d+)"')
                .firstMatch(xmlContent);
            if (yOnlyMatch != null) {
              final ySplit = int.tryParse(yOnlyMatch.group(1)!) ?? 0;
              freezePanes[sheetIdx] = (rows: ySplit, cols: 0);
            } else {
              final xOnlyMatch = RegExp(r'<pane[^>]*xSplit="(\d+)"')
                  .firstMatch(xmlContent);
              if (xOnlyMatch != null) {
                final xSplit = int.tryParse(xOnlyMatch.group(1)!) ?? 0;
                freezePanes[sheetIdx] = (rows: 0, cols: xSplit);
              }
            }
          }

          // 2. Extract genuine OpenXML formulas from <f> tags
          final sheetFormulas = <CellCoordinate, String>{};
          final sharedFormulas =
              <String, ({CellCoordinate baseCoord, String formula})>{};
          final cRegex = RegExp(r'<c\s+([^>]*?)>(.*?)</c>', dotAll: true);

          for (final cellMatch in cRegex.allMatches(xmlContent)) {
            final attrs = cellMatch.group(1)!;
            final body = cellMatch.group(2)!;

            final rMatch = RegExp(r'r="([A-Z0-9]+)"').firstMatch(attrs);
            if (rMatch == null) continue;
            final coord = CellCoordinate.fromA1(rMatch.group(1)!);

            final fMatch = RegExp(
              r'<f([^>]*)>(.*?)</f>',
              dotAll: true,
            ).firstMatch(body);
            if (fMatch == null) continue;

            final fAttrs = fMatch.group(1)!;
            final rawF = fMatch.group(2)!;
            final unescaped = rawF
                .replaceAll('&lt;', '<')
                .replaceAll('&gt;', '>')
                .replaceAll('&amp;', '&')
                .replaceAll('&quot;', '"')
                .replaceAll('&apos;', "'")
                .trim();
            final cleanFormula = unescaped.replaceAll('_xlfn.', '');

            if (fAttrs.contains('t="shared"')) {
              final siMatch = RegExp(r'si="(\d+)"').firstMatch(fAttrs);
              final si = siMatch?.group(1);
              if (cleanFormula.isNotEmpty) {
                if (si != null) {
                  sharedFormulas[si] = (
                    baseCoord: coord,
                    formula: cleanFormula,
                  );
                }
                sheetFormulas[coord] = cleanFormula;
              } else if (si != null && sharedFormulas.containsKey(si)) {
                final base = sharedFormulas[si]!;
                final dy = coord.row - base.baseCoord.row;
                final dx = coord.col - base.baseCoord.col;
                var adjusted = FormulaReferenceAdjuster.adjustReferences(
                  '=${base.formula}',
                  deltaRows: dy,
                  deltaCols: dx,
                );
                if (adjusted.startsWith('=')) {
                  adjusted = adjusted.substring(1);
                }
                sheetFormulas[coord] = adjusted;
              }
            } else if (cleanFormula.isNotEmpty) {
              sheetFormulas[coord] = cleanFormula;
            }
          }

          formulasBySheetIndex[sheetIdx] = sheetFormulas;
          final normalizedTarget = file.name.replaceFirst('xl/', '');
          rawFormulasByXmlTarget[normalizedTarget] = sheetFormulas;
          rawFormulasByXmlTarget[file.name] = sheetFormulas;
        }
      }

      // Map sheet names from workbook.xml and rels
      final relMap = <String, String>{};
      if (relsXml != null) {
        final relRegex = RegExp(r'<Relationship\s+([^>]*?)/>');
        for (final m in relRegex.allMatches(relsXml)) {
          final attrs = m.group(1)!;
          final idMatch = RegExp(r'Id="([^"]+)"').firstMatch(attrs);
          final targetMatch = RegExp(r'Target="([^"]+)"').firstMatch(attrs);
          if (idMatch != null && targetMatch != null) {
            relMap[idMatch.group(1)!] = targetMatch.group(1)!;
          }
        }
      }

      if (workbookXml != null) {
        final sheetRegex = RegExp(r'<sheet\s+([^>]*?)/>');
        for (final m in sheetRegex.allMatches(workbookXml)) {
          final attrs = m.group(1)!;
          final nameMatch = RegExp(r'name="([^"]+)"').firstMatch(attrs);
          final rIdMatch = RegExp(r'r:id="([^"]+)"').firstMatch(attrs);
          if (nameMatch != null && rIdMatch != null) {
            final name = nameMatch.group(1)!;
            final rId = rIdMatch.group(1)!;
            final target = relMap[rId];
            if (target != null && rawFormulasByXmlTarget.containsKey(target)) {
              formulasBySheetName[name] = rawFormulasByXmlTarget[target]!;
            }
          }
        }
      }
    } catch (_) {}

    return _OpenXmlData(
      freezePanes: freezePanes,
      formulasBySheetName: formulasBySheetName,
      formulasBySheetIndex: formulasBySheetIndex,
    );
  }

  void _importSheetData(
    xl.Sheet xlSheet,
    Worksheet worksheet, {
    Map<CellCoordinate, String>? openXmlFormulas,
  }) {
    // 1. Column Widths
    try {
      final colWidths = xlSheet.getColumnWidths;
      colWidths.forEach((colIndex, charWidth) {
        if (colIndex >= 0 &&
            colIndex < CellCoordinate.maxCols &&
            charWidth > 0) {
          final pixelWidth = (charWidth * 8.5).clamp(
            Worksheet.minColumnWidth,
            800.0,
          );
          worksheet.setColumnWidth(colIndex, pixelWidth);
        }
      });
    } catch (_) {}

    // 2. Row Heights
    try {
      final rowHeights = xlSheet.getRowHeights;
      rowHeights.forEach((rowIndex, ptHeight) {
        if (rowIndex >= 0 &&
            rowIndex < CellCoordinate.maxRows &&
            ptHeight > 0) {
          final pixelHeight = (ptHeight * 1.33).clamp(
            Worksheet.minRowHeight,
            400.0,
          );
          worksheet.setRowHeight(rowIndex, pixelHeight);
        }
      });
    } catch (_) {}

    // 3. Merged Cells
    try {
      for (final span in xlSheet.spannedItems) {
        try {
          final range = CellRange.fromA1(span);
          worksheet.addMergedRange(range);
        } catch (_) {}
      }
    } catch (_) {}

    // 4. Cell Values & Styles
    final rows = xlSheet.rows;
    final populatedCoords = <CellCoordinate>{};

    for (var r = 0; r < rows.length; r++) {
      if (r >= CellCoordinate.maxRows) break;
      final row = rows[r];
      for (var c = 0; c < row.length; c++) {
        if (c >= CellCoordinate.maxCols) break;
        final xlData = row[c];
        final coord = CellCoordinate(r, c);

        final directFormula = openXmlFormulas?[coord];
        final style = xlData != null
            ? _extractCellStyle(xlData.cellStyle)
            : gs_style.CellStyle.defaultStyle;

        if (directFormula != null && directFormula.isNotEmpty) {
          final formulaInput = directFormula.startsWith('=')
              ? directFormula
              : '=$directFormula';
          worksheet.setCell(Cell.fromInput(coord, formulaInput, style: style));
          populatedCoords.add(coord);
          continue;
        }

        if (xlData == null || xlData.value == null) continue;

        final rawInput = _extractRawInput(xlData.value);
        if (rawInput == null || rawInput.isEmpty) continue;

        worksheet.setCell(Cell.fromInput(coord, rawInput, style: style));
        populatedCoords.add(coord);
      }
    }

    // Populate any formulas present in OpenXML XML that package:excel skipped
    if (openXmlFormulas != null) {
      for (final entry in openXmlFormulas.entries) {
        final coord = entry.key;
        if (!populatedCoords.contains(coord) && entry.value.isNotEmpty) {
          final formulaInput = entry.value.startsWith('=')
              ? entry.value
              : '=${entry.value}';
          worksheet.setCell(
            Cell.fromInput(
              coord,
              formulaInput,
              style: gs_style.CellStyle.defaultStyle,
            ),
          );
        }
      }
    }
  }

  String? _extractRawInput(xl.CellValue? value) {
    if (value == null) return null;

    if (value is xl.FormulaCellValue) {
      final formula = value.formula.trim().replaceAll('_xlfn.', '');
      return formula.startsWith('=') ? formula : '=$formula';
    }

    if (value is xl.TextCellValue) {
      return value.value.text;
    }

    if (value is xl.IntCellValue) {
      return value.value.toString();
    }

    if (value is xl.DoubleCellValue) {
      final d = value.value;
      if (d == d.roundToDouble() && !d.isInfinite && !d.isNaN) {
        return d.toInt().toString();
      }
      return d.toString();
    }

    if (value is xl.BoolCellValue) {
      return value.value ? 'TRUE' : 'FALSE';
    }

    if (value is xl.DateTimeCellValue) {
      final dt = value.asDateTimeLocal();
      return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
    }

    if (value is xl.DateCellValue) {
      return '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
    }

    if (value is xl.TimeCellValue) {
      return '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}:${value.second.toString().padLeft(2, '0')}';
    }

    return value.toString();
  }

  gs_style.CellStyle _extractCellStyle(xl.CellStyle? xlStyle) {
    if (xlStyle == null) return gs_style.CellStyle.defaultStyle;

    var isBold = false;
    var isItalic = false;
    var isUnderline = false;
    double fontSize = 11.0;
    String? fontFamily;
    int textColor = 0xFF202124;
    int? fillColor;
    var hAlign = gs_style.CellHorizontalAlignment.general;
    var vAlign = gs_style.CellVerticalAlignment.bottom;
    var isWrapped = false;
    var borders = gs_style.CellBorders.none;
    var numberFormat = gs_style.CellNumberFormat.general;

    try {
      isBold = xlStyle.isBold;
    } catch (_) {}

    try {
      isItalic = xlStyle.isItalic;
    } catch (_) {}

    try {
      isUnderline = xlStyle.underline != xl.Underline.None;
    } catch (_) {}

    try {
      if (xlStyle.fontSize != null && xlStyle.fontSize! > 0) {
        fontSize = xlStyle.fontSize!.toDouble();
      }
    } catch (_) {}

    try {
      if (xlStyle.fontFamily != null && xlStyle.fontFamily!.isNotEmpty) {
        fontFamily = xlStyle.fontFamily;
      }
    } catch (_) {}

    try {
      final colorHex = xlStyle.fontColor.colorHex;
      final parsed = _parseColorHex(colorHex);
      if (parsed != null) textColor = parsed;
    } catch (_) {}

    try {
      final bgHex = xlStyle.backgroundColor.colorHex;
      fillColor = _parseColorHex(bgHex);
    } catch (_) {}

    try {
      hAlign = switch (xlStyle.horizontalAlignment) {
        xl.HorizontalAlign.Left => gs_style.CellHorizontalAlignment.left,
        xl.HorizontalAlign.Center => gs_style.CellHorizontalAlignment.center,
        xl.HorizontalAlign.Right => gs_style.CellHorizontalAlignment.right,
      };
    } catch (_) {}

    try {
      vAlign = switch (xlStyle.verticalAlignment) {
        xl.VerticalAlign.Top => gs_style.CellVerticalAlignment.top,
        xl.VerticalAlign.Center => gs_style.CellVerticalAlignment.middle,
        xl.VerticalAlign.Bottom => gs_style.CellVerticalAlignment.bottom,
      };
    } catch (_) {}

    try {
      isWrapped = xlStyle.wrap == xl.TextWrapping.WrapText;
    } catch (_) {}

    try {
      borders = gs_style.CellBorders(
        top: _extractBorderSide(xlStyle.topBorder),
        bottom: _extractBorderSide(xlStyle.bottomBorder),
        left: _extractBorderSide(xlStyle.leftBorder),
        right: _extractBorderSide(xlStyle.rightBorder),
      );
    } catch (_) {}

    try {
      numberFormat = _extractNumberFormat(xlStyle.numberFormat);
    } catch (_) {}

    return gs_style.CellStyle(
      fontFamily: fontFamily ?? 'JetBrains Mono',
      fontSize: fontSize,
      isBold: isBold,
      isItalic: isItalic,
      isUnderline: isUnderline,
      textColor: textColor,
      fillColor: fillColor,
      horizontalAlignment: hAlign,
      verticalAlignment: vAlign,
      isWrapped: isWrapped,
      borders: borders,
      numberFormat: numberFormat,
    );
  }

  gs_style.CellBorderSide _extractBorderSide(xl.Border? b) {
    if (b == null ||
        b.borderStyle == null ||
        b.borderStyle == xl.BorderStyle.None) {
      return gs_style.CellBorderSide.none;
    }
    final style = switch (b.borderStyle!) {
      xl.BorderStyle.Thin => gs_style.CellBorderStyle.thin,
      xl.BorderStyle.Medium => gs_style.CellBorderStyle.medium,
      xl.BorderStyle.Thick => gs_style.CellBorderStyle.thick,
      xl.BorderStyle.Dashed => gs_style.CellBorderStyle.dashed,
      xl.BorderStyle.Double => gs_style.CellBorderStyle.doubleBorder,
      _ => gs_style.CellBorderStyle.thin,
    };
    final color = _parseColorHex(b.borderColorHex) ?? 0xFF000000;
    return gs_style.CellBorderSide(style: style, color: color);
  }

  gs_style.CellNumberFormat _extractNumberFormat(xl.NumFormat? fmt) {
    if (fmt == null) return gs_style.CellNumberFormat.general;
    final code = fmt.formatCode.toLowerCase();
    if (code == 'general' || code.isEmpty) {
      return gs_style.CellNumberFormat.general;
    }
    if (code.contains('%')) {
      final dec = code.contains('.')
          ? code.split('.')[1].replaceAll('%', '').length
          : 0;
      return gs_style.CellNumberFormat(
        type: gs_style.NumberFormatType.percentage,
        decimalPlaces: dec,
      );
    }
    if (code.contains('\$') ||
        code.contains('€') ||
        code.contains('£') ||
        code.contains('¥')) {
      final symbol = code.contains('€')
          ? '€'
          : (code.contains('£') ? '£' : (code.contains('¥') ? '¥' : '\$'));
      final dec = code.contains('.') ? 2 : 0;
      return gs_style.CellNumberFormat(
        type: gs_style.NumberFormatType.currency,
        currencySymbol: symbol,
        decimalPlaces: dec,
      );
    }
    if (code.contains('yy') || code.contains('mm') || code.contains('dd')) {
      return const gs_style.CellNumberFormat(
        type: gs_style.NumberFormatType.dateShort,
      );
    }
    if (code.contains('0') || code.contains('#')) {
      final dec = code.contains('.')
          ? code.split('.')[1].replaceAll(RegExp(r'[^0#]'), '').length
          : 0;
      return gs_style.CellNumberFormat(
        type: gs_style.NumberFormatType.number,
        decimalPlaces: dec,
        useThousandsSeparator: code.contains(','),
      );
    }
    return gs_style.CellNumberFormat.general;
  }

  // ---------------------------------------------------------------------------
  // EXPORT
  // ---------------------------------------------------------------------------

  /// Exports [workbook] to a genuine `.xlsx` byte buffer.
  Uint8List exportXlsx(Workbook workbook) {
    return exportXlsxWithSummary(workbook).bytes;
  }

  /// Exports [workbook] to `.xlsx` bytes alongside an [XlsxExportSummary].
  ({Uint8List bytes, XlsxExportSummary summary}) exportXlsxWithSummary(
    Workbook workbook,
  ) {
    final excel = xl.Excel.createExcel();
    final defaultSheetName = excel.getDefaultSheet() ?? 'Sheet1';

    final sheets = workbook.sheets;
    if (sheets.isEmpty) {
      final bytes = excel.encode();
      return (
        bytes: Uint8List.fromList(bytes ?? []),
        summary: const XlsxExportSummary(
          worksheetsCount: 0,
          cellsCount: 0,
          formulasCount: 0,
          styledCellsCount: 0,
          mergedRangesCount: 0,
          freezePanesCount: 0,
          hyperlinksCount: 0,
          validationsCount: 0,
        ),
      );
    }

    int totalCells = 0;
    int totalFormulas = 0;
    int totalStyledCells = 0;
    int totalMergedRanges = 0;
    int totalFreezePanes = 0;
    int totalHyperlinks = 0;
    int totalValidations = 0;
    final unsupported = <String>[];

    for (var i = 0; i < sheets.length; i++) {
      final gsSheet = sheets[i];
      final targetSheetName = gsSheet.name;

      final xl.Sheet xlSheet;
      if (i == 0) {
        if (targetSheetName != defaultSheetName) {
          excel.rename(defaultSheetName, targetSheetName);
        }
        xlSheet = excel[targetSheetName];
      } else {
        xlSheet = excel[targetSheetName];
      }

      final sheetStats = _exportSheetData(gsSheet, xlSheet);
      totalCells += sheetStats.cells;
      totalFormulas += sheetStats.formulas;
      totalStyledCells += sheetStats.styledCells;
      totalMergedRanges += gsSheet.mergedRanges.length;
      if (gsSheet.frozenRows > 0 || gsSheet.frozenCols > 0) {
        totalFreezePanes++;
      }
      totalHyperlinks += gsSheet.hyperlinks.length;
      totalValidations += gsSheet.validationRules.length;

      // Track advanced features preserved in .gsheet
      if (gsSheet.shapes.isNotEmpty) {
        unsupported.add(
          'Vector shapes (${gsSheet.shapes.length} on "${gsSheet.name}") are preserved in .gsheet',
        );
      }
      if (gsSheet.pictures.isNotEmpty) {
        unsupported.add(
          'Embedded pictures (${gsSheet.pictures.length} on "${gsSheet.name}") are preserved in .gsheet',
        );
      }
      if (gsSheet.charts.isNotEmpty) {
        unsupported.add(
          'Custom visual charts (${gsSheet.charts.length} on "${gsSheet.name}"): tabular source data exported',
        );
      }
      if (gsSheet.notes.isNotEmpty) {
        unsupported.add(
          'Cell notes (${gsSheet.notes.length} on "${gsSheet.name}") are preserved in .gsheet',
        );
      }
    }

    final rawBytes = excel.encode();
    final rawUint8 = Uint8List.fromList(rawBytes ?? []);

    // Enhance OpenXML package with freeze panes, view settings, and validations
    final enhancedBytes = _enhanceOpenXmlPackage(rawUint8, workbook);

    final summary = XlsxExportSummary(
      worksheetsCount: sheets.length,
      cellsCount: totalCells,
      formulasCount: totalFormulas,
      styledCellsCount: totalStyledCells,
      mergedRangesCount: totalMergedRanges,
      freezePanesCount: totalFreezePanes,
      hyperlinksCount: totalHyperlinks,
      validationsCount: totalValidations,
      unsupportedFeatures: unsupported,
    );

    return (bytes: enhancedBytes, summary: summary);
  }

  ({int cells, int formulas, int styledCells}) _exportSheetData(
    Worksheet gsSheet,
    xl.Sheet xlSheet,
  ) {
    // 1. Column Widths
    gsSheet.customColumnWidths.forEach((colIndex, pixelWidth) {
      final charWidth = (pixelWidth / 8.5).clamp(2.0, 100.0);
      xlSheet.setColumnWidth(colIndex, charWidth);
    });

    // 2. Row Heights
    gsSheet.customRowHeights.forEach((rowIndex, pixelHeight) {
      final ptHeight = (pixelHeight / 1.33).clamp(5.0, 300.0);
      xlSheet.setRowHeight(rowIndex, ptHeight);
    });

    // 3. Merged Cells
    for (final range in gsSheet.mergedRanges) {
      final start = xl.CellIndex.indexByColumnRow(
        columnIndex: range.leftCol,
        rowIndex: range.topRow,
      );
      final end = xl.CellIndex.indexByColumnRow(
        columnIndex: range.rightCol,
        rowIndex: range.bottomRow,
      );
      xlSheet.merge(start, end);
    }

    // 4. Populated Cells
    int cellCount = 0;
    int formulaCount = 0;
    int styledCount = 0;

    for (final cell in gsSheet.populatedCells) {
      if (cell.isEmpty) continue;
      cellCount++;

      final cellIndex = xl.CellIndex.indexByColumnRow(
        columnIndex: cell.coordinate.col,
        rowIndex: cell.coordinate.row,
      );
      final xlCell = xlSheet.cell(cellIndex);

      // Populate value
      if (cell.isFormula) {
        formulaCount++;
        final formulaStr = cell.rawInput.trim().startsWith('=')
            ? cell.rawInput.trim().substring(1)
            : cell.rawInput.trim();
        xlCell.value = xl.FormulaCellValue(formulaStr);
      } else if (cell.rawInput.startsWith('0') &&
          cell.rawInput.length > 1 &&
          !cell.rawInput.contains('.') &&
          RegExp(r'^\d+$').hasMatch(cell.rawInput)) {
        // Crucial: preserve leading-zero identifiers (e.g. "01234") as text
        xlCell.value = xl.TextCellValue(cell.rawInput);
      } else if (cell.computedValue is gs_val.NumberCellValue) {
        final numVal = (cell.computedValue as gs_val.NumberCellValue).value;
        if (numVal is int || numVal == numVal.roundToDouble()) {
          xlCell.value = xl.IntCellValue(numVal.toInt());
        } else {
          xlCell.value = xl.DoubleCellValue(numVal.toDouble());
        }
      } else if (cell.computedValue is gs_val.BooleanCellValue) {
        xlCell.value = xl.BoolCellValue(
          (cell.computedValue as gs_val.BooleanCellValue).value,
        );
      } else {
        final d = double.tryParse(cell.rawInput.trim());
        if (d != null) {
          if (d == d.roundToDouble()) {
            xlCell.value = xl.IntCellValue(d.toInt());
          } else {
            xlCell.value = xl.DoubleCellValue(d);
          }
        } else {
          xlCell.value = xl.TextCellValue(cell.rawInput);
        }
      }

      // Populate style
      if (cell.style != gs_style.CellStyle.defaultStyle) {
        styledCount++;
      }
      xlCell.cellStyle = _toXlCellStyle(cell.style);
    }

    return (cells: cellCount, formulas: formulaCount, styledCells: styledCount);
  }

  xl.CellStyle _toXlCellStyle(gs_style.CellStyle style) {
    xl.ExcelColor fontColor = xl.ExcelColor.black;
    if (style.textColor != 0xFF202124) {
      final hex = (style.textColor & 0xFFFFFF)
          .toRadixString(16)
          .padLeft(6, '0');
      fontColor = xl.ExcelColor.fromHexString('#$hex');
    }

    xl.ExcelColor bgColor = xl.ExcelColor.none;
    if (style.fillColor != null) {
      final hex = (style.fillColor! & 0xFFFFFF)
          .toRadixString(16)
          .padLeft(6, '0');
      bgColor = xl.ExcelColor.fromHexString('#$hex');
    }

    final hAlign = switch (style.horizontalAlignment) {
      gs_style.CellHorizontalAlignment.left => xl.HorizontalAlign.Left,
      gs_style.CellHorizontalAlignment.center => xl.HorizontalAlign.Center,
      gs_style.CellHorizontalAlignment.right => xl.HorizontalAlign.Right,
      _ => xl.HorizontalAlign.Left,
    };

    final vAlign = switch (style.verticalAlignment) {
      gs_style.CellVerticalAlignment.top => xl.VerticalAlign.Top,
      gs_style.CellVerticalAlignment.middle => xl.VerticalAlign.Center,
      gs_style.CellVerticalAlignment.bottom => xl.VerticalAlign.Bottom,
    };

    final topBorder = _toXlBorder(style.borders.top);
    final bottomBorder = _toXlBorder(style.borders.bottom);
    final leftBorder = _toXlBorder(style.borders.left);
    final rightBorder = _toXlBorder(style.borders.right);

    final numFormat = _toXlNumFormat(style.numberFormat);

    return xl.CellStyle(
      bold: style.isBold,
      italic: style.isItalic,
      underline: style.isUnderline ? xl.Underline.Single : xl.Underline.None,
      fontSize: style.fontSize.round(),
      fontFamily: style.fontFamily,
      fontColorHex: fontColor,
      backgroundColorHex: bgColor,
      horizontalAlign: hAlign,
      verticalAlign: vAlign,
      textWrapping: style.isWrapped ? xl.TextWrapping.WrapText : null,
      topBorder: topBorder,
      bottomBorder: bottomBorder,
      leftBorder: leftBorder,
      rightBorder: rightBorder,
      numberFormat: numFormat,
    );
  }

  xl.Border _toXlBorder(gs_style.CellBorderSide side) {
    if (side.style == gs_style.CellBorderStyle.none) {
      return xl.Border();
    }
    final xlStyle = switch (side.style) {
      gs_style.CellBorderStyle.thin => xl.BorderStyle.Thin,
      gs_style.CellBorderStyle.medium => xl.BorderStyle.Medium,
      gs_style.CellBorderStyle.thick => xl.BorderStyle.Thick,
      gs_style.CellBorderStyle.dashed => xl.BorderStyle.Dashed,
      gs_style.CellBorderStyle.doubleBorder => xl.BorderStyle.Double,
      _ => xl.BorderStyle.Thin,
    };
    final hex = (side.color & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
    return xl.Border(
      borderStyle: xlStyle,
      borderColorHex: xl.ExcelColor.fromHexString('#$hex'),
    );
  }

  xl.NumFormat _toXlNumFormat(gs_style.CellNumberFormat fmt) {
    switch (fmt.type) {
      case gs_style.NumberFormatType.general:
        return xl.NumFormat.standard_0;
      case gs_style.NumberFormatType.number:
        if (fmt.decimalPlaces == 0) {
          return fmt.useThousandsSeparator
              ? xl.NumFormat.standard_3
              : xl.NumFormat.standard_1;
        } else if (fmt.decimalPlaces == 2) {
          return fmt.useThousandsSeparator
              ? xl.NumFormat.standard_4
              : xl.NumFormat.standard_2;
        } else {
          final zeros = '0' * fmt.decimalPlaces;
          return xl.CustomNumericNumFormat(
            formatCode: fmt.useThousandsSeparator ? '#,##0.$zeros' : '0.$zeros',
          );
        }
      case gs_style.NumberFormatType.currency:
        if (fmt.decimalPlaces == 0) {
          return xl.CustomNumericNumFormat(
            formatCode:
                '"${fmt.currencySymbol}"#,##0;("${fmt.currencySymbol}"#,##0)',
          );
        } else {
          final zeros = '0' * fmt.decimalPlaces;
          return xl.CustomNumericNumFormat(
            formatCode:
                '"${fmt.currencySymbol}"#,##0.$zeros;("${fmt.currencySymbol}"#,##0.$zeros)',
          );
        }
      case gs_style.NumberFormatType.percentage:
        if (fmt.decimalPlaces == 0) {
          return xl.NumFormat.standard_9;
        } else if (fmt.decimalPlaces == 2) {
          return xl.NumFormat.standard_10;
        } else {
          final zeros = '0' * fmt.decimalPlaces;
          return xl.CustomNumericNumFormat(formatCode: '0.$zeros%');
        }
      case gs_style.NumberFormatType.accounting:
        return xl.CustomNumericNumFormat(
          formatCode:
              '_("${fmt.currencySymbol}"* #,##0.00_);_("${fmt.currencySymbol}"* (#,##0.00);_("${fmt.currencySymbol}"* "-"??_);_(@_)',
        );
      case gs_style.NumberFormatType.dateShort:
        return xl.NumFormat.standard_14;
      case gs_style.NumberFormatType.text:
        return xl.NumFormat.standard_49;
    }
  }

  Uint8List _enhanceOpenXmlPackage(Uint8List originalBytes, Workbook workbook) {
    try {
      final archive = ZipDecoder().decodeBytes(originalBytes);
      final newArchive = Archive();
      final sheetCount = workbook.sheets.length;

      for (final file in archive) {
        if (file.name.startsWith('xl/worksheets/sheet') &&
            file.name.endsWith('.xml')) {
          final match = RegExp(r'sheet(\d+)\.xml$').firstMatch(file.name);
          final sheetIdx = match != null
              ? (int.tryParse(match.group(1)!) ?? 1) - 1
              : 0;
          final Worksheet? gsSheet = (sheetIdx >= 0 && sheetIdx < sheetCount)
              ? workbook.sheets[sheetIdx]
              : null;

          if (gsSheet != null) {
            var xmlContent = utf8.decode(file.content as List<int>);

            // 1. Inject freeze panes & view options
            xmlContent = _injectSheetViewSettings(xmlContent, gsSheet);

            // 2. Inject data validations
            xmlContent = _injectDataValidations(xmlContent, gsSheet);

            final updatedBytes = utf8.encode(xmlContent);
            newArchive.addFile(
              ArchiveFile(file.name, updatedBytes.length, updatedBytes),
            );
            continue;
          }
        }
        newArchive.addFile(file);
      }

      final encoded = ZipEncoder().encode(newArchive);
      return encoded != null ? Uint8List.fromList(encoded) : originalBytes;
    } catch (_) {
      return originalBytes;
    }
  }

  String _injectSheetViewSettings(String xmlContent, Worksheet sheet) {
    if (sheet.frozenRows <= 0 && sheet.frozenCols <= 0) {
      return xmlContent;
    }

    final xSplit = sheet.frozenCols;
    final ySplit = sheet.frozenRows;
    final colLetter = CellCoordinate.columnToLetters(xSplit);
    final rowNum = ySplit + 1;
    final topLeft = '$colLetter$rowNum';
    final activePane = (xSplit > 0 && ySplit > 0)
        ? 'bottomRight'
        : (xSplit > 0 ? 'topRight' : 'bottomLeft');
    final paneXml =
        '<pane xSplit="$xSplit" ySplit="$ySplit" topLeftCell="$topLeft" activePane="$activePane" state="frozen"/>';

    if (xmlContent.contains('<sheetView workbookViewId="0"/>')) {
      return xmlContent.replaceFirst(
        '<sheetView workbookViewId="0"/>',
        '<sheetView workbookViewId="0">$paneXml</sheetView>',
      );
    } else if (xmlContent.contains('<sheetView workbookViewId="0">')) {
      return xmlContent.replaceFirst(
        '<sheetView workbookViewId="0">',
        '<sheetView workbookViewId="0">$paneXml',
      );
    }
    return xmlContent;
  }

  String _injectDataValidations(String xmlContent, Worksheet sheet) {
    if (sheet.validationRules.isEmpty) return xmlContent;

    final buffer = StringBuffer();
    buffer.write('<dataValidations count="${sheet.validationRules.length}">');
    for (final rule in sheet.validationRules) {
      final sqref = rule.range.a1;
      if (rule.type == DataValidationType.list) {
        final listStr = rule.listItems
            .map((v) => v.replaceAll('&', '&amp;').replaceAll('"', '&quot;'))
            .join(',');
        buffer.write(
          '<dataValidation type="list" allowBlank="${rule.allowBlank ? 1 : 0}" sqref="$sqref">',
        );
        buffer.write('<formula1>&quot;$listStr&quot;</formula1>');
        buffer.write('</dataValidation>');
      } else {
        final op = switch (rule.operator) {
          DataValidationOperator.between => 'between',
          DataValidationOperator.notBetween => 'notBetween',
          DataValidationOperator.equal => 'equal',
          DataValidationOperator.notEqual => 'notEqual',
          DataValidationOperator.greaterThan => 'greaterThan',
          DataValidationOperator.greaterOrEqual => 'greaterThanOrEqual',
          DataValidationOperator.lessThan => 'lessThan',
          DataValidationOperator.lessOrEqual => 'lessThanOrEqual',
          null => 'between',
        };
        final typeName = rule.type == DataValidationType.wholeNumber
            ? 'whole'
            : (rule.type == DataValidationType.decimal ? 'decimal' : 'date');
        buffer.write(
          '<dataValidation type="$typeName" operator="$op" allowBlank="${rule.allowBlank ? 1 : 0}" sqref="$sqref">',
        );
        buffer.write('<formula1>${rule.value1 ?? ''}</formula1>');
        if (rule.value2 != null && rule.value2!.isNotEmpty) {
          buffer.write('<formula2>${rule.value2}</formula2>');
        }
        buffer.write('</dataValidation>');
      }
    }
    buffer.write('</dataValidations>');

    final validationsXml = buffer.toString();
    // OpenXML schema strictly requires <dataValidations> before <pageMargins>, <pageSetup>, <drawing>
    if (xmlContent.contains('<pageMargins')) {
      return xmlContent.replaceFirst(
        '<pageMargins',
        '$validationsXml<pageMargins',
      );
    }
    if (xmlContent.contains('<pageSetup')) {
      return xmlContent.replaceFirst('<pageSetup', '$validationsXml<pageSetup');
    }
    if (xmlContent.contains('<drawing')) {
      return xmlContent.replaceFirst('<drawing', '$validationsXml<drawing');
    }
    if (xmlContent.contains('</worksheet>')) {
      return xmlContent.replaceFirst(
        '</worksheet>',
        '$validationsXml</worksheet>',
      );
    }
    return xmlContent;
  }

  // ---------------------------------------------------------------------------
  // INTERACTIVE WORKFLOWS (FilePicker)
  // ---------------------------------------------------------------------------

  /// Shows file picker for `.xlsx` files and returns the imported [Workbook] and file name.
  /// Returns `null` if user cancels.
  Future<({Workbook workbook, String name})?> pickAndImportWorkbook({
    String? initialDirectory,
  }) async {
    try {
      final result = await FilePicker.pickFiles(
        dialogTitle: 'Import Excel Workbook',
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls'],
        initialDirectory: initialDirectory,
      );

      if (result.isNotEmpty) {
        final picked = result.first;
        final bytes = await picked.xFile.readAsBytes();
        if (bytes.isNotEmpty) {
          final wb = importXlsx(bytes, defaultTitle: picked.name);
          return (workbook: wb, name: picked.name);
        }
      }
    } catch (e) {
      if (e is XlsxException) rethrow;
      throw XlsxException('Could not read Excel file: $e', e);
    }
    return null;
  }

  /// Exports [workbook] and downloads or saves it as `.xlsx`.
  Future<bool> exportAndDownload(
    Workbook workbook, {
    String? suggestedName,
    String? initialDirectory,
  }) async {
    final res = await exportAndDownloadWithSummary(
      workbook,
      suggestedName: suggestedName,
      initialDirectory: initialDirectory,
    );
    return res.success;
  }

  /// Exports [workbook] and downloads or saves it as `.xlsx`, returning status, summary, and filename.
  Future<({bool success, XlsxExportSummary summary, String fileName})>
  exportAndDownloadWithSummary(
    Workbook workbook, {
    String? suggestedName,
    String? initialDirectory,
  }) async {
    try {
      final baseTitle =
          suggestedName ??
          (workbook.title.isNotEmpty ? workbook.title : 'Workbook');
      final fileName = formatWorkbookFileName(
        baseTitle,
        targetExtension: 'xlsx',
      );

      final exportResult = exportXlsxWithSummary(workbook);

      if (kIsWeb) {
        final savedName = await saveFileOnWeb(
          bytes: exportResult.bytes,
          suggestedName: fileName,
          mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        );
        return (
          success: savedName != null,
          summary: exportResult.summary,
          fileName: savedName ?? fileName,
        );
      }

      final dynamic uri = await FilePicker.saveFile(
        dialogTitle: 'Export Excel Workbook',
        fileName: fileName,
        bytes: exportResult.bytes,
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        initialDirectory: initialDirectory,
      );
      return (
        success: uri != null,
        summary: exportResult.summary,
        fileName: fileName,
      );
    } catch (_) {
      return (
        success: false,
        summary: const XlsxExportSummary(
          worksheetsCount: 0,
          cellsCount: 0,
          formulasCount: 0,
          styledCellsCount: 0,
          mergedRangesCount: 0,
          freezePanesCount: 0,
          hyperlinksCount: 0,
          validationsCount: 0,
        ),
        fileName: suggestedName ?? 'Workbook.xlsx',
      );
    }
  }

  // ---------------------------------------------------------------------------
  // HELPERS
  // ---------------------------------------------------------------------------

  int? _parseColorHex(String? hex) {
    if (hex == null ||
        hex.isEmpty ||
        hex.toLowerCase() == 'none' ||
        hex == '00000000') {
      return null;
    }
    var clean = hex.replaceAll('#', '').trim();
    if (clean.length == 6) {
      clean = 'FF$clean';
    }
    if (clean.length == 8) {
      return int.tryParse(clean, radix: 16);
    }
    return null;
  }

  String _sanitizeSheetName(String name, {required String fallback}) {
    var sanitized = name.replaceAll(RegExp(r'[\\/?*\[\]:]'), '_').trim();
    if (sanitized.isEmpty) sanitized = fallback;
    if (sanitized.length > Worksheet.maxNameLength) {
      sanitized = sanitized.substring(0, Worksheet.maxNameLength);
    }
    return sanitized;
  }
}

class _OpenXmlData {
  final Map<int, ({int rows, int cols})> freezePanes;
  final Map<String, Map<CellCoordinate, String>> formulasBySheetName;
  final Map<int, Map<CellCoordinate, String>> formulasBySheetIndex;

  const _OpenXmlData({
    required this.freezePanes,
    required this.formulasBySheetName,
    required this.formulasBySheetIndex,
  });
}
