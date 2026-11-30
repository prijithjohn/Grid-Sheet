import 'dart:math' as math;

import '../cell/cell_coordinate.dart';
import '../cell/cell_range.dart';
import '../worksheet/worksheet_model.dart';

/// Page insets measured in logical pixels at 96 DPI.
class PageMargins {
  final double left;
  final double top;
  final double right;
  final double bottom;

  const PageMargins({
    this.left = 0,
    this.top = 0,
    this.right = 0,
    this.bottom = 0,
  });

  const PageMargins.all(double value)
    : left = value,
      top = value,
      right = value,
      bottom = value;

  const PageMargins.symmetric({double horizontal = 0, double vertical = 0})
    : left = horizontal,
      top = vertical,
      right = horizontal,
      bottom = vertical;

  Map<String, double> toJson() => {
    'left': left,
    'top': top,
    'right': right,
    'bottom': bottom,
  };

  factory PageMargins.fromJson(Map<String, dynamic> json) => PageMargins(
    left: (json['left'] as num?)?.toDouble() ?? 0,
    top: (json['top'] as num?)?.toDouble() ?? 0,
    right: (json['right'] as num?)?.toDouble() ?? 0,
    bottom: (json['bottom'] as num?)?.toDouble() ?? 0,
  );
}

/// Supported paper formats, with dimensions at 96 logical pixels per inch.
enum PaperSize {
  a3('A3 (297 x 420 mm)', 1122.52, 1587.40),
  a4('A4 (210 x 297 mm)', 793.70, 1122.52),
  a5('A5 (148 x 210 mm)', 559.37, 793.70),
  letter('Letter (8.5" x 11")', 816, 1056),
  legal('Legal (8.5" x 14")', 816, 1344),
  tabloid('Tabloid (11" x 17")', 1056, 1632);

  final String label;
  final double widthPx;
  final double heightPx;

  const PaperSize(this.label, this.widthPx, this.heightPx);
}

enum PageOrientation {
  portrait('Portrait'),
  landscape('Landscape');

  final String label;
  const PageOrientation(this.label);
}

enum PageMarginsPreset {
  normal('Normal', PageMargins.symmetric(horizontal: 67, vertical: 72)),
  wide('Wide', PageMargins.symmetric(horizontal: 96, vertical: 96)),
  narrow('Narrow', PageMargins.all(24)),
  custom('Custom', PageMargins.all(0));

  final String label;
  final PageMargins insets;

  const PageMarginsPreset(this.label, this.insets);
}

/// Legacy named presets retained for loading existing `.gsheet` files.
enum PageScalingMode {
  actualSize('100% Actual Size'),
  fitToPage('Fit Sheet on 1 Page'),
  fitToWidth('Fit All Columns on 1 Page'),
  fitToHeight('Fit All Rows on 1 Page');

  final String label;
  const PageScalingMode(this.label);
}

class PrintPageSlice {
  final int pageIndex;
  final int startRow;
  final int endRow;
  final int startCol;
  final int endCol;
  final double scale;

  const PrintPageSlice({
    required this.pageIndex,
    required this.startRow,
    required this.endRow,
    required this.startCol,
    required this.endCol,
    this.scale = 1.0,
  });

  CellRange get range => CellRange.fromBounds(
    topRow: startRow,
    bottomRow: endRow,
    leftCol: startCol,
    rightCol: endCol,
  );
}

/// Shared page coordinates for pagination, preview painting, and PDF output.
class PrintPageLayout {
  static const double headerHeight = 20;
  static const double footerHeight = 20;
  static const double defaultRowHeadingWidth = 36;
  static const double defaultColumnHeadingHeight = 20;

  final PageSetupModel setup;

  const PrintPageLayout(this.setup);

  double get contentLeft => setup.marginInsets.left;
  double get contentTop => setup.marginInsets.top + headerHeight;
  double get contentWidth => setup.printableWidth;
  double get contentHeight =>
      setup.printableHeight - headerHeight - footerHeight;
  double get rowHeadingWidth =>
      setup.showHeadings ? PrintPageLayout.defaultRowHeadingWidth : 0;
  double get columnHeadingHeight =>
      setup.showHeadings ? PrintPageLayout.defaultColumnHeadingHeight : 0;

  double dataWidthCapacity(double scale) =>
      contentWidth / scale - rowHeadingWidth;

  double dataHeightCapacity(double scale) =>
      contentHeight / scale - columnHeadingHeight;
}

/// Per-worksheet page configuration and print preferences.
class PageSetupModel {
  PaperSize paperSize;
  PageOrientation orientation;
  PageMarginsPreset margins;
  PageMargins customMargins;
  bool showGridlines;
  bool showHeadings;
  CellRange? printArea;
  int fitToWidthPages;
  int fitToHeightPages;
  int scalePercent;
  bool manualScale;

  PageSetupModel({
    this.paperSize = PaperSize.letter,
    this.orientation = PageOrientation.portrait,
    this.margins = PageMarginsPreset.normal,
    this.customMargins = const PageMargins.all(48),
    this.showGridlines = true,
    this.showHeadings = true,
    this.printArea,
    this.fitToWidthPages = 0,
    this.fitToHeightPages = 0,
    this.scalePercent = 100,
    this.manualScale = false,
    PageScalingMode scalingMode = PageScalingMode.actualSize,
  }) {
    switch (scalingMode) {
      case PageScalingMode.actualSize:
        break;
      case PageScalingMode.fitToPage:
        fitToWidthPages = 1;
        fitToHeightPages = 1;
        manualScale = false;
      case PageScalingMode.fitToWidth:
        fitToWidthPages = 1;
        manualScale = false;
      case PageScalingMode.fitToHeight:
        fitToHeightPages = 1;
        manualScale = false;
    }
    validateScale();
  }

  PageMargins get marginInsets =>
      margins == PageMarginsPreset.custom ? customMargins : margins.insets;

  PageScalingMode get scalingMode {
    if (manualScale) return PageScalingMode.actualSize;
    if (fitToWidthPages == 1 && fitToHeightPages == 1) {
      return PageScalingMode.fitToPage;
    }
    if (fitToWidthPages == 1 && fitToHeightPages == 0) {
      return PageScalingMode.fitToWidth;
    }
    if (fitToHeightPages == 1 && fitToWidthPages == 0) {
      return PageScalingMode.fitToHeight;
    }
    return PageScalingMode.actualSize;
  }

  set scalingMode(PageScalingMode value) {
    manualScale = false;
    fitToWidthPages = 0;
    fitToHeightPages = 0;
    switch (value) {
      case PageScalingMode.actualSize:
        break;
      case PageScalingMode.fitToPage:
        fitToWidthPages = 1;
        fitToHeightPages = 1;
      case PageScalingMode.fitToWidth:
        fitToWidthPages = 1;
      case PageScalingMode.fitToHeight:
        fitToHeightPages = 1;
    }
  }

  double get pageWidth => orientation == PageOrientation.portrait
      ? paperSize.widthPx
      : paperSize.heightPx;

  double get pageHeight => orientation == PageOrientation.portrait
      ? paperSize.heightPx
      : paperSize.widthPx;

  double get printableWidth =>
      pageWidth - marginInsets.left - marginInsets.right;

  double get printableHeight =>
      pageHeight - marginInsets.top - marginInsets.bottom;

  void setManualScale(int percent) {
    if (percent < 10 || percent > 400) {
      throw RangeError.range(percent, 10, 400, 'percent');
    }
    scalePercent = percent;
    manualScale = true;
    fitToWidthPages = 0;
    fitToHeightPages = 0;
  }

  void setFitToWidth(int pages) {
    _validateFitPages(pages, 'width');
    fitToWidthPages = pages;
    manualScale = false;
  }

  void setFitToHeight(int pages) {
    _validateFitPages(pages, 'height');
    fitToHeightPages = pages;
    manualScale = false;
  }

  void setCustomMargins(PageMargins value) {
    _validateMargins(value);
    customMargins = value;
    margins = PageMarginsPreset.custom;
  }

  void validate() {
    _validateMargins(marginInsets);
    validateScale();
  }

  void validateScale() {
    _validateFitPages(fitToWidthPages, 'width');
    _validateFitPages(fitToHeightPages, 'height');
    if (scalePercent < 10 || scalePercent > 400) {
      throw RangeError.range(scalePercent, 10, 400, 'scalePercent');
    }
  }

  void _validateMargins(PageMargins value) {
    final dimensions = [value.left, value.top, value.right, value.bottom];
    if (dimensions.any((v) => !v.isFinite || v < 0)) {
      throw ArgumentError.value(value, 'margins', 'Must be finite and >= 0');
    }
    if (value.left + value.right >= pageWidth ||
        value.top + value.bottom >= pageHeight) {
      throw ArgumentError.value(
        value,
        'margins',
        'Margins must leave a positive printable area',
      );
    }
  }

  static void _validateFitPages(int pages, String dimension) {
    if (pages < 0 || pages > 5) {
      throw RangeError.range(pages, 0, 5, 'fitTo${dimension}Pages');
    }
  }

  PageSetupModel copy() => PageSetupModel(
    paperSize: paperSize,
    orientation: orientation,
    margins: margins,
    customMargins: customMargins,
    showGridlines: showGridlines,
    showHeadings: showHeadings,
    printArea: printArea,
    fitToWidthPages: fitToWidthPages,
    fitToHeightPages: fitToHeightPages,
    scalePercent: scalePercent,
    manualScale: manualScale,
  );

  /// Calculates print pages using the configured paper, margins, scaling and range.
  List<PrintPageSlice> calculatePages(Worksheet worksheet) {
    validate();
    final layout = PrintPageLayout(this);
    int topRow = printArea?.topRow ?? 0;
    int bottomRow = printArea?.bottomRow ?? 0;
    int leftCol = printArea?.leftCol ?? 0;
    int rightCol = printArea?.rightCol ?? 0;

    if (printArea == null) {
      final populated = worksheet.populatedCells;
      if (populated.isNotEmpty) {
        bottomRow = populated.map((c) => c.coordinate.row).reduce(math.max);
        rightCol = populated.map((c) => c.coordinate.col).reduce(math.max);
      } else {
        bottomRow = 15;
        rightCol = 7;
      }
    }

    bottomRow = bottomRow.clamp(topRow, CellCoordinate.maxRows - 1);
    rightCol = rightCol.clamp(leftCol, CellCoordinate.maxCols - 1);
    final columns = [
      for (var c = leftCol; c <= rightCol; c++) worksheet.getColumnWidth(c),
    ];
    final rows = [
      for (var r = topRow; r <= bottomRow; r++) worksheet.getRowHeight(r),
    ];
    if (layout.contentWidth <= 0 ||
        layout.contentHeight <= 0 ||
        layout.dataWidthCapacity(1) <= 0 ||
        layout.dataHeightCapacity(1) <= 0) {
      throw ArgumentError('Margins leave no room for printable worksheet data');
    }

    double scale = manualScale ? scalePercent / 100 : 1;
    if (!manualScale) {
      final fitScales = <double>[];
      if (fitToWidthPages > 0) {
        fitScales.add(
          _fitScale(
            columns,
            layout.contentWidth,
            layout.rowHeadingWidth,
            fitToWidthPages,
          ),
        );
      }
      if (fitToHeightPages > 0) {
        fitScales.add(
          _fitScale(
            rows,
            layout.contentHeight,
            layout.columnHeadingHeight,
            fitToHeightPages,
          ),
        );
      }
      if (fitScales.isNotEmpty) {
        scale = fitScales.reduce(math.min);
      }
    }

    final availableWidth = layout.dataWidthCapacity(scale);
    final availableHeight = layout.dataHeightCapacity(scale);
    if (availableWidth <= 0 || availableHeight <= 0) {
      throw ArgumentError(
        'The selected scale leaves no room for printable worksheet data',
      );
    }

    final colSlices = _sliceDimension(leftCol, columns, availableWidth);
    final rowSlices = _sliceDimension(topRow, rows, availableHeight);

    final pages = <PrintPageSlice>[];
    for (final colRange in colSlices) {
      for (final rowRange in rowSlices) {
        pages.add(
          PrintPageSlice(
            pageIndex: pages.length,
            startRow: rowRange[0],
            endRow: rowRange[1],
            startCol: colRange[0],
            endCol: colRange[1],
            scale: scale,
          ),
        );
      }
    }
    return pages;
  }

  double _fitScale(
    List<double> dimensions,
    double available,
    double repeatedHeading,
    int maxPages,
  ) {
    final total = dimensions.fold<double>(0, (sum, value) => sum + value);
    if (maxPages == 1) {
      return math.min(4, available / (total + repeatedHeading));
    }

    if (_sliceDimension(0, dimensions, available - repeatedHeading).length <=
        maxPages) {
      return 1;
    }

    var low = 0.000001;
    var high = 1.0;
    for (var i = 0; i < 32; i++) {
      final mid = (low + high) / 2;
      final slices = _sliceDimension(
        0,
        dimensions,
        available / mid - repeatedHeading,
      );
      if (slices.length <= maxPages) {
        low = mid;
      } else {
        high = mid;
      }
    }
    return low;
  }

  List<List<int>> _sliceDimension(
    int start,
    List<double> dimensions,
    double capacity,
  ) {
    final slices = <List<int>>[];
    var first = start;
    var accumulated = 0.0;
    for (var i = 0; i < dimensions.length; i++) {
      final dimension = dimensions[i];
      if (accumulated + dimension > capacity && start + i > first) {
        slices.add([first, start + i - 1]);
        first = start + i;
        accumulated = dimension;
      } else {
        accumulated += dimension;
      }
    }
    if (dimensions.isNotEmpty) {
      slices.add([first, start + dimensions.length - 1]);
    }
    return slices;
  }

  Map<String, dynamic> toJson() => {
    'paperSize': paperSize.name,
    'orientation': orientation.name,
    'margins': margins.name,
    'customMargins': customMargins.toJson(),
    'showGridlines': showGridlines,
    'showHeadings': showHeadings,
    'fitToWidthPages': fitToWidthPages,
    'fitToHeightPages': fitToHeightPages,
    'scalePercent': scalePercent,
    'manualScale': manualScale,
    if (printArea != null)
      'printArea': {
        'topRow': printArea!.topRow,
        'bottomRow': printArea!.bottomRow,
        'leftCol': printArea!.leftCol,
        'rightCol': printArea!.rightCol,
      },
  };

  factory PageSetupModel.fromJson(Map<String, dynamic> json) {
    final printAreaJson = json['printArea'];
    CellRange? printArea;
    if (printAreaJson is Map<String, dynamic>) {
      final top = (printAreaJson['topRow'] as num?)?.toInt() ?? 0;
      final bottom = (printAreaJson['bottomRow'] as num?)?.toInt() ?? top;
      final left = (printAreaJson['leftCol'] as num?)?.toInt() ?? 0;
      final right = (printAreaJson['rightCol'] as num?)?.toInt() ?? left;
      if (top >= 0 &&
          left >= 0 &&
          bottom >= top &&
          right >= left &&
          bottom < CellCoordinate.maxRows &&
          right < CellCoordinate.maxCols) {
        printArea = CellRange.fromBounds(
          topRow: top,
          bottomRow: bottom,
          leftCol: left,
          rightCol: right,
        );
      }
    }

    final customMarginsJson = json['customMargins'];
    final legacyScalingName = json['scalingMode'] as String?;
    final legacyScaling = PageScalingMode.values.firstWhere(
      (mode) => mode.name == legacyScalingName,
      orElse: () => PageScalingMode.actualSize,
    );
    final setup = PageSetupModel(
      paperSize: PaperSize.values.firstWhere(
        (size) => size.name == json['paperSize'],
        orElse: () => PaperSize.letter,
      ),
      orientation: PageOrientation.values.firstWhere(
        (value) => value.name == json['orientation'],
        orElse: () => PageOrientation.portrait,
      ),
      margins: PageMarginsPreset.values.firstWhere(
        (value) => value.name == json['margins'],
        orElse: () => PageMarginsPreset.normal,
      ),
      customMargins: customMarginsJson is Map<String, dynamic>
          ? PageMargins.fromJson(customMarginsJson)
          : const PageMargins.all(48),
      showGridlines: json['showGridlines'] as bool? ?? true,
      showHeadings: json['showHeadings'] as bool? ?? true,
      printArea: printArea,
      fitToWidthPages: (json['fitToWidthPages'] as num?)?.toInt() ?? 0,
      fitToHeightPages: (json['fitToHeightPages'] as num?)?.toInt() ?? 0,
      scalePercent: (json['scalePercent'] as num?)?.toInt() ?? 100,
      manualScale: json['manualScale'] as bool? ?? false,
      scalingMode: legacyScaling,
    );
    if (setup.fitToWidthPages < 0 || setup.fitToWidthPages > 5) {
      setup.fitToWidthPages = 0;
    }
    if (setup.fitToHeightPages < 0 || setup.fitToHeightPages > 5) {
      setup.fitToHeightPages = 0;
    }
    if (setup.scalePercent < 10 || setup.scalePercent > 400) {
      setup.scalePercent = 100;
      setup.manualScale = false;
    }
    try {
      setup.validate();
    } on ArgumentError {
      setup.margins = PageMarginsPreset.normal;
      setup.customMargins = const PageMargins.all(48);
    }
    return setup;
  }
}
