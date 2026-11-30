import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../data/persistence/web_file_saver.dart';
import '../../../domain/domain.dart';

/// Scope for PDF document generation.
enum PdfExportScope {
  activeSheet('Active Sheet'),
  entireWorkbook('Entire Workbook'),
  selectedRange('Selected Range');

  final String label;
  const PdfExportScope(this.label);
}

/// Comprehensive configuration options for PDF report generation.
class PdfExportOptions {
  const PdfExportOptions({
    this.scope = PdfExportScope.activeSheet,
    this.paperSize = PaperSize.a4,
    this.orientation = PageOrientation.portrait,
    this.marginsPreset = PageMarginsPreset.normal,
    this.scalingMode = PageScalingMode.actualSize,
    this.showGridlines = true,
    this.showHeadings = true,
    this.showPageNumbers = true,
    this.customHeader,
    this.customFooter,
    this.selectedRange,
  });

  final PdfExportScope scope;
  final PaperSize paperSize;
  final PageOrientation orientation;
  final PageMarginsPreset marginsPreset;
  final PageScalingMode scalingMode;
  final bool showGridlines;
  final bool showHeadings;
  final bool showPageNumbers;
  final String? customHeader;
  final String? customFooter;
  final CellRange? selectedRange;

  PdfExportOptions copyWith({
    PdfExportScope? scope,
    PaperSize? paperSize,
    PageOrientation? orientation,
    PageMarginsPreset? marginsPreset,
    PageScalingMode? scalingMode,
    bool? showGridlines,
    bool? showHeadings,
    bool? showPageNumbers,
    String? customHeader,
    String? customFooter,
    CellRange? selectedRange,
  }) {
    return PdfExportOptions(
      scope: scope ?? this.scope,
      paperSize: paperSize ?? this.paperSize,
      orientation: orientation ?? this.orientation,
      marginsPreset: marginsPreset ?? this.marginsPreset,
      scalingMode: scalingMode ?? this.scalingMode,
      showGridlines: showGridlines ?? this.showGridlines,
      showHeadings: showHeadings ?? this.showHeadings,
      showPageNumbers: showPageNumbers ?? this.showPageNumbers,
      customHeader: customHeader ?? this.customHeader,
      customFooter: customFooter ?? this.customFooter,
      selectedRange: selectedRange ?? this.selectedRange,
    );
  }
}

class _ExportFonts {
  final pw.Font regular;
  final pw.Font bold;

  const _ExportFonts({required this.regular, required this.bold});
}

/// Service that builds PDF documents according to [PdfExportOptions]
/// and saves or shares them across Windows, Web, and Mobile.
class PdfExportService {
  const PdfExportService._();

  static const double _pointsPerPixel = 72 / 96;

  static Future<_ExportFonts> _loadFonts() async => _ExportFonts(
    regular: pw.Font.ttf(
      await rootBundle.load('assets/fonts/Roboto-Regular.ttf'),
    ),
    bold: pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf')),
  );

  /// Generates a PDF byte buffer from [workbook] using [options].
  static Future<Uint8List> generatePdfBytes({
    required Workbook workbook,
    required PdfExportOptions options,
    int activeSheetIndex = 0,
  }) async {
    final fonts = await _loadFonts();
    final document = pw.Document();

    final sheetsToExport = <Worksheet>[];
    if (options.scope == PdfExportScope.entireWorkbook) {
      sheetsToExport.addAll(workbook.sheets);
    } else {
      final idx = activeSheetIndex.clamp(0, workbook.sheetCount - 1);
      sheetsToExport.add(workbook.sheets[idx]);
    }

    // Determine target sheets and ranges
    final setup = PageSetupModel(
      paperSize: options.paperSize,
      orientation: options.orientation,
      margins: options.marginsPreset,
      scalingMode: options.scalingMode,
      showGridlines: options.showGridlines,
      showHeadings: options.showHeadings,
      printArea: options.scope == PdfExportScope.selectedRange
          ? options.selectedRange
          : null,
    );

    final format = PdfPageFormat(
      setup.pageWidth * _pointsPerPixel,
      setup.pageHeight * _pointsPerPixel,
      marginAll: 0,
    );

    final timestamp = DateTime.now();
    final date =
        '${timestamp.year}-${timestamp.month.toString().padLeft(2, '0')}-${timestamp.day.toString().padLeft(2, '0')}';

    // Calculate total pages across all sheets for accurate total numbering
    var totalPages = 0;
    final sheetPages = <Worksheet, List<PrintPageSlice>>{};
    for (final sheet in sheetsToExport) {
      final pages = setup.calculatePages(sheet);
      sheetPages[sheet] = pages;
      totalPages += pages.length;
    }
    if (totalPages == 0) totalPages = 1;

    var globalPageIndex = 1;
    for (final sheet in sheetsToExport) {
      final pages = sheetPages[sheet] ?? const [];
      for (final slice in pages) {
        final pageNum = globalPageIndex++;
        document.addPage(
          pw.Page(
            pageFormat: format,
            margin: pw.EdgeInsets.zero,
            build: (_) => _buildPage(
              sheet,
              setup,
              slice,
              pageNum,
              totalPages,
              date,
              options,
              fonts,
            ),
          ),
        );
      }
    }

    return document.save();
  }

  static pw.Widget _buildPage(
    Worksheet sheet,
    PageSetupModel setup,
    PrintPageSlice slice,
    int currentPage,
    int totalPages,
    String date,
    PdfExportOptions options,
    _ExportFonts fonts,
  ) {
    final layout = PrintPageLayout(setup);
    final margins = setup.marginInsets;
    final left = margins.left * _pointsPerPixel;
    final top = margins.top * _pointsPerPixel;
    final right = margins.right * _pointsPerPixel;
    final bottom = margins.bottom * _pointsPerPixel;
    final scale = slice.scale * _pointsPerPixel;

    final footerTop =
        setup.pageHeight * _pointsPerPixel -
        bottom -
        PrintPageLayout.footerHeight * _pointsPerPixel;
    final bodyTop = layout.contentTop * _pointsPerPixel;
    final bodyWidth = layout.contentWidth * _pointsPerPixel;
    final bodyHeight = layout.contentHeight * _pointsPerPixel;
    final headingWidth = layout.rowHeadingWidth * scale;
    final headingHeight = layout.columnHeadingHeight * scale;

    final rows = <pw.Widget>[];

    // Column Headings (A, B, C...)
    if (setup.showHeadings) {
      rows.add(
        pw.Row(
          children: [
            _cellBox(
              '',
              headingWidth,
              headingHeight,
              isHeading: true,
              showGridlines: true,
              fonts: fonts,
            ),
            for (var col = slice.startCol; col <= slice.endCol; col++)
              _cellBox(
                CellCoordinate.columnToLetters(col),
                sheet.getColumnWidth(col) * scale,
                headingHeight,
                isHeading: true,
                showGridlines: true,
                fonts: fonts,
              ),
          ],
        ),
      );
    }

    // Grid data rows
    for (var r = slice.startRow; r <= slice.endRow; r++) {
      final rowHeight = sheet.getRowHeight(r) * scale;
      rows.add(
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            if (setup.showHeadings)
              _cellBox(
                '${r + 1}',
                headingWidth,
                rowHeight,
                isHeading: true,
                showGridlines: true,
                fonts: fonts,
              ),
            for (var c = slice.startCol; c <= slice.endCol; c++)
              _dataCell(
                sheet,
                CellCoordinate(r, c),
                sheet.getColumnWidth(c) * scale,
                rowHeight,
                setup.showGridlines,
                fonts,
              ),
          ],
        ),
      );
    }

    final headerText = options.customHeader ?? sheet.name;
    final footerPageText = options.showPageNumbers
        ? 'Page $currentPage of $totalPages'
        : (options.customFooter ?? '');

    return pw.Stack(
      children: [
        // Header
        pw.Positioned(
          left: left,
          top: top,
          child: pw.Text(
            headerText,
            style: pw.TextStyle(font: fonts.bold, fontSize: 8),
          ),
        ),
        pw.Positioned(
          right: right,
          top: top,
          child: pw.Text(
            date,
            style: pw.TextStyle(font: fonts.regular, fontSize: 7),
          ),
        ),
        // Content
        pw.Positioned(
          left: left,
          top: bodyTop,
          child: pw.SizedBox(
            width: bodyWidth,
            height: bodyHeight,
            child: pw.ClipRect(child: pw.Column(children: rows)),
          ),
        ),
        // Footer
        pw.Positioned(
          left: left,
          right: right,
          top: footerTop,
          child: pw.Center(
            child: pw.Text(
              footerPageText,
              style: pw.TextStyle(font: fonts.bold, fontSize: 7),
            ),
          ),
        ),
      ],
    );
  }

  static pw.Widget _dataCell(
    Worksheet sheet,
    CellCoordinate coord,
    double width,
    double height,
    bool showGridlines,
    _ExportFonts fonts,
  ) {
    final cell = sheet.getCell(coord);
    final style = sheet.getEffectiveStyle(coord);
    return _cellBox(
      cell?.formattedText ?? '',
      width,
      height,
      fillColor: style.fillColor,
      textColor: style.textColor,
      fontSize: style.fontSize * _pointsPerPixel,
      bold: style.isBold,
      italic: style.isItalic,
      alignment: switch (style.horizontalAlignment) {
        CellHorizontalAlignment.center => pw.Alignment.center,
        CellHorizontalAlignment.right => pw.Alignment.centerRight,
        _ => pw.Alignment.centerLeft,
      },
      showGridlines: showGridlines,
      borders: style.borders,
      fonts: fonts,
    );
  }

  static pw.Widget _cellBox(
    String text,
    double width,
    double height, {
    bool isHeading = false,
    bool showGridlines = false,
    int? fillColor,
    int textColor = 0xFF24292F,
    double fontSize = 8,
    bool bold = false,
    bool italic = false,
    pw.Alignment alignment = pw.Alignment.centerLeft,
    CellBorders? borders,
    _ExportFonts? fonts,
  }) {
    return pw.Container(
      width: width,
      height: height,
      padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 1),
      alignment: alignment,
      decoration: pw.BoxDecoration(
        color: isHeading
            ? PdfColors.grey200
            : fillColor == null
            ? null
            : PdfColor.fromInt(fillColor),
        border: borders == null
            ? pw.Border(
                right: showGridlines
                    ? const pw.BorderSide(color: PdfColors.grey400, width: 0.35)
                    : pw.BorderSide.none,
                bottom: showGridlines
                    ? const pw.BorderSide(color: PdfColors.grey400, width: 0.35)
                    : pw.BorderSide.none,
              )
            : pw.Border(
                top: _toPdfBorderSide(borders.top, showGridlines),
                bottom: _toPdfBorderSide(borders.bottom, showGridlines),
                left: _toPdfBorderSide(borders.left, showGridlines),
                right: _toPdfBorderSide(borders.right, showGridlines),
              ),
      ),
      child: pw.Text(
        text,
        maxLines: 1,
        overflow: pw.TextOverflow.clip,
        style: pw.TextStyle(
          font: bold ? fonts?.bold : fonts?.regular,
          fontSize: fontSize,
          color: PdfColor.fromInt(textColor),
          fontStyle: italic ? pw.FontStyle.italic : pw.FontStyle.normal,
        ),
      ),
    );
  }

  static pw.BorderSide _toPdfBorderSide(
    CellBorderSide side,
    bool fallbackGridline,
  ) {
    if (side.style == CellBorderStyle.none) {
      return fallbackGridline
          ? const pw.BorderSide(color: PdfColors.grey400, width: 0.35)
          : pw.BorderSide.none;
    }
    final width = switch (side.style) {
      CellBorderStyle.medium => 1.0,
      CellBorderStyle.thick => 1.5,
      _ => 0.5,
    };
    return pw.BorderSide(color: PdfColor.fromInt(side.color), width: width);
  }

  /// Saves or downloads the generated PDF according to the active platform.
  static Future<bool> saveOrDownloadPdf({
    required Uint8List bytes,
    required String filename,
  }) async {
    final cleanFilename = filename.toLowerCase().endsWith('.pdf')
        ? filename
        : '$filename.pdf';

    // 1. Web Platform
    if (kIsWeb) {
      final saved = await saveFileOnWeb(
        bytes: bytes,
        suggestedName: cleanFilename,
        mimeType: 'application/pdf',
      );
      return saved != null;
    }

    // 2. Desktop Platforms (Windows, macOS, Linux)
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.macOS ||
            defaultTargetPlatform == TargetPlatform.linux)) {
      final result = await FilePicker.saveFile(
        dialogTitle: 'Save PDF Report',
        fileName: cleanFilename,
        bytes: bytes,
        mimeType: 'application/pdf',
      );
      return result != null;
    }

    // 3. Mobile Platforms (Android, iOS)
    return Printing.sharePdf(bytes: bytes, filename: cleanFilename);
  }
}
