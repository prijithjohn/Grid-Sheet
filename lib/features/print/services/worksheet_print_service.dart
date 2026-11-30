import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../domain/domain.dart';

/// Builds print-ready PDF pages and invokes the host platform's print workflow.
class WorksheetPrintService {
  const WorksheetPrintService._();

  static const double _pointsPerPixel = 72 / 96;
  static final Future<_PrintFonts> _printFonts = _loadFonts();

  static Future<bool> printWorksheet(
    Worksheet worksheet,
    PageSetupModel setup,
  ) async {
    setup.validate();
    final format = _pageFormat(setup);
    return Printing.layoutPdf(
      name: '${worksheet.name}.pdf',
      format: format,
      onLayout: (_) => buildPdf(worksheet, setup),
    );
  }

  static Future<Uint8List> buildPdf(
    Worksheet worksheet,
    PageSetupModel setup,
  ) async {
    setup.validate();
    final fonts = await _printFonts;
    final document = pw.Document();
    final pages = setup.calculatePages(worksheet);
    final format = _pageFormat(setup);
    final timestamp = DateTime.now();
    final date =
        '${timestamp.year}-${timestamp.month.toString().padLeft(2, '0')}-${timestamp.day.toString().padLeft(2, '0')}';

    for (final slice in pages) {
      document.addPage(
        pw.Page(
          pageFormat: format,
          margin: pw.EdgeInsets.zero,
          build: (_) =>
              _buildPage(worksheet, setup, slice, pages.length, date, fonts),
        ),
      );
    }
    return document.save();
  }

  static PdfPageFormat _pageFormat(PageSetupModel setup) => PdfPageFormat(
    setup.pageWidth * _pointsPerPixel,
    setup.pageHeight * _pointsPerPixel,
    marginAll: 0,
  );

  static Future<_PrintFonts> _loadFonts() async => _PrintFonts(
    regular: pw.Font.ttf(
      await rootBundle.load('assets/fonts/Roboto-Regular.ttf'),
    ),
    bold: pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf')),
  );

  static pw.Widget _buildPage(
    Worksheet worksheet,
    PageSetupModel setup,
    PrintPageSlice slice,
    int totalPages,
    String date,
    _PrintFonts fonts,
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
                worksheet.getColumnWidth(col) * scale,
                headingHeight,
                isHeading: true,
                showGridlines: true,
                fonts: fonts,
              ),
          ],
        ),
      );
    }

    for (var row = slice.startRow; row <= slice.endRow; row++) {
      final rowHeight = worksheet.getRowHeight(row) * scale;
      rows.add(
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            if (setup.showHeadings)
              _cellBox(
                '${row + 1}',
                headingWidth,
                rowHeight,
                isHeading: true,
                showGridlines: true,
                fonts: fonts,
              ),
            for (var col = slice.startCol; col <= slice.endCol; col++)
              _dataCell(
                worksheet,
                CellCoordinate(row, col),
                worksheet.getColumnWidth(col) * scale,
                rowHeight,
                setup.showGridlines,
                fonts,
              ),
          ],
        ),
      );
    }

    return pw.Stack(
      children: [
        pw.Positioned(
          left: left,
          top: top,
          child: pw.Text(
            worksheet.name,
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
        pw.Positioned(
          left: left,
          top: bodyTop,
          child: pw.SizedBox(
            width: bodyWidth,
            height: bodyHeight,
            child: pw.ClipRect(child: pw.Column(children: rows)),
          ),
        ),
        pw.Positioned(
          left: left,
          right: right,
          top: footerTop,
          child: pw.Center(
            child: pw.Text(
              'Page ${slice.pageIndex + 1} of $totalPages',
              style: pw.TextStyle(font: fonts.bold, fontSize: 7),
            ),
          ),
        ),
      ],
    );
  }

  static pw.Widget _dataCell(
    Worksheet worksheet,
    CellCoordinate coordinate,
    double width,
    double height,
    bool showGridlines,
    _PrintFonts fonts,
  ) {
    final cell = worksheet.getCell(coordinate);
    final style = worksheet.getEffectiveStyle(coordinate);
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
    _PrintFonts? fonts,
  }) {
    final gridSide = showGridlines
        ? const pw.BorderSide(color: PdfColors.grey400, width: 0.35)
        : pw.BorderSide.none;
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
                top: gridSide,
                right: gridSide,
                bottom: gridSide,
                left: gridSide,
              )
            : pw.Border(
                top: _pdfBorder(borders.top, gridSide),
                right: _pdfBorder(borders.right, gridSide),
                bottom: _pdfBorder(borders.bottom, gridSide),
                left: _pdfBorder(borders.left, gridSide),
              ),
      ),
      child: text.isEmpty
          ? null
          : pw.FittedBox(
              fit: pw.BoxFit.scaleDown,
              alignment: alignment,
              child: pw.Text(
                text,
                maxLines: 1,
                style: pw.TextStyle(
                  font: bold || isHeading
                      ? fonts?.bold ?? pw.Font.helveticaBold()
                      : fonts?.regular ?? pw.Font.helvetica(),
                  fontStyle: italic ? pw.FontStyle.italic : pw.FontStyle.normal,
                  fontSize: fontSize.clamp(5, 14).toDouble(),
                  color: PdfColor.fromInt(textColor),
                ),
              ),
            ),
    );
  }

  static pw.BorderSide _pdfBorder(CellBorderSide border, pw.BorderSide grid) {
    if (border.style == CellBorderStyle.none) return grid;
    final width = switch (border.style) {
      CellBorderStyle.medium => 1.5,
      CellBorderStyle.thick || CellBorderStyle.doubleBorder => 2.25,
      _ => 0.75,
    };
    return pw.BorderSide(color: PdfColor.fromInt(border.color), width: width);
  }
}

class _PrintFonts {
  const _PrintFonts({required this.regular, required this.bold});

  final pw.Font regular;
  final pw.Font bold;
}
