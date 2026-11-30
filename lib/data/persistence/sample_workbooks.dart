import '../../domain/domain.dart';

extension _WorksheetHelper on Worksheet {
  void setCellValue(
    CellCoordinate coord,
    CellValue value, {
    String? rawInput,
    bool isFormula = false,
    CellStyle style = CellStyle.defaultStyle,
  }) {
    setCell(
      Cell(
        coordinate: coord,
        rawInput: rawInput ?? value.displayString,
        computedValue: value,
        style: style,
      ),
    );
  }
}

/// Provides pre-configured, valid spreadsheet templates and sample workbooks
/// for Home screen cards and quick-start templates.
class SampleWorkbooks {
  const SampleWorkbooks._();

  static final Map<String, Workbook Function()> _registry = {
    'Expenses 2026.gsheet': createExpensesSample,
    'Q3 Financial Report.gsheet': createQ3FinancialSample,
    'Inventory Matrix.csv': createInventorySample,
    'Annual Forecast 2026.gsheet': createAnnualForecastSample,
    'Welcome to Grid Sheet.gsheet': createWelcomeSample,
    'Monthly Budget.gsheet': createMonthlyBudgetSample,
    'Sales Pipeline.gsheet': createSalesPipelineSample,
  };

  /// Whether [fileNameOrPath] corresponds to a known sample workbook.
  static bool isSample(String fileNameOrPath) {
    final name = fileNameOrPath.split(RegExp(r'[\\/]')).last;
    return _registry.containsKey(name);
  }

  /// Creates and returns a fresh copy of the sample workbook named [fileNameOrPath],
  /// or `null` if not found.
  static Workbook? getSample(String fileNameOrPath) {
    final name = fileNameOrPath.split(RegExp(r'[\\/]')).last;
    final factory = _registry[name];
    if (factory != null) {
      return factory();
    }
    return null;
  }

  /// All available sample file names.
  static List<String> get sampleNames => _registry.keys.toList();

  static Workbook createExpensesSample() {
    final wb = Workbook(id: 'sample_expenses', title: 'Expenses 2026.gsheet');
    final sheet = wb.activeSheet;
    sheet.name = 'Expenses';

    sheet.setCellValue(
      const CellCoordinate(0, 0),
      const TextCellValue('Expenses 2026'),
      rawInput: 'Expenses 2026',
      style: const CellStyle(isBold: true, fontSize: 14),
    );

    sheet.setCellValue(
      const CellCoordinate(1, 0),
      const TextCellValue('Category'),
      rawInput: 'Category',
      style: const CellStyle(isBold: true),
    );
    sheet.setCellValue(
      const CellCoordinate(1, 1),
      const TextCellValue('Amount'),
      rawInput: 'Amount',
      style: const CellStyle(isBold: true),
    );

    sheet.setCellValue(
      const CellCoordinate(2, 0),
      const TextCellValue('Travel'),
      rawInput: 'Travel',
    );
    sheet.setCellValue(
      const CellCoordinate(2, 1),
      const NumberCellValue(1200),
      rawInput: '1200',
    );

    sheet.setCellValue(
      const CellCoordinate(3, 0),
      const TextCellValue('Software'),
      rawInput: 'Software',
    );
    sheet.setCellValue(
      const CellCoordinate(3, 1),
      const NumberCellValue(450),
      rawInput: '450',
    );

    sheet.setCellValue(
      const CellCoordinate(4, 0),
      const TextCellValue('Office Supplies'),
      rawInput: 'Office Supplies',
    );
    sheet.setCellValue(
      const CellCoordinate(4, 1),
      const NumberCellValue(320),
      rawInput: '320',
    );

    sheet.setCellValue(
      const CellCoordinate(5, 0),
      const TextCellValue('Total'),
      rawInput: 'Total',
      style: const CellStyle(isBold: true),
    );
    sheet.setCellValue(
      const CellCoordinate(5, 1),
      const NumberCellValue(1970),
      rawInput: '=SUM(B3:B5)',
      isFormula: true,
      style: const CellStyle(isBold: true),
    );

    return wb;
  }

  static Workbook createQ3FinancialSample() {
    final wb = Workbook(
      id: 'sample_q3_financial',
      title: 'Q3 Financial Report.gsheet',
    );
    final sheet = wb.activeSheet;
    sheet.name = 'Financials';

    sheet.setCellValue(
      const CellCoordinate(0, 0),
      const TextCellValue('Q3 Financial Report'),
      rawInput: 'Q3 Financial Report',
      style: const CellStyle(isBold: true, fontSize: 14),
    );

    sheet.setCellValue(
      const CellCoordinate(1, 0),
      const TextCellValue('Metric'),
      rawInput: 'Metric',
      style: const CellStyle(isBold: true),
    );
    sheet.setCellValue(
      const CellCoordinate(1, 1),
      const TextCellValue('Q3 Actual'),
      rawInput: 'Q3 Actual',
      style: const CellStyle(isBold: true),
    );

    sheet.setCellValue(
      const CellCoordinate(2, 0),
      const TextCellValue('Gross Revenue'),
      rawInput: 'Gross Revenue',
    );
    sheet.setCellValue(
      const CellCoordinate(2, 1),
      const NumberCellValue(125000),
      rawInput: '125000',
    );

    sheet.setCellValue(
      const CellCoordinate(3, 0),
      const TextCellValue('Operating Expenses'),
      rawInput: 'Operating Expenses',
    );
    sheet.setCellValue(
      const CellCoordinate(3, 1),
      const NumberCellValue(78000),
      rawInput: '78000',
    );

    sheet.setCellValue(
      const CellCoordinate(4, 0),
      const TextCellValue('Net Profit'),
      rawInput: 'Net Profit',
      style: const CellStyle(isBold: true),
    );
    sheet.setCellValue(
      const CellCoordinate(4, 1),
      const NumberCellValue(47000),
      rawInput: '=B3-B4',
      isFormula: true,
      style: const CellStyle(isBold: true),
    );

    return wb;
  }

  static Workbook createInventorySample() {
    final wb = Workbook(id: 'sample_inventory', title: 'Inventory Matrix.csv');
    final sheet = wb.activeSheet;
    sheet.name = 'Inventory';

    sheet.setCellValue(
      const CellCoordinate(0, 0),
      const TextCellValue('Inventory Matrix'),
      rawInput: 'Inventory Matrix',
      style: const CellStyle(isBold: true, fontSize: 14),
    );

    sheet.setCellValue(
      const CellCoordinate(1, 0),
      const TextCellValue('SKU'),
      rawInput: 'SKU',
      style: const CellStyle(isBold: true),
    );
    sheet.setCellValue(
      const CellCoordinate(1, 1),
      const TextCellValue('Item Description'),
      rawInput: 'Item Description',
      style: const CellStyle(isBold: true),
    );
    sheet.setCellValue(
      const CellCoordinate(1, 2),
      const TextCellValue('In Stock'),
      rawInput: 'In Stock',
      style: const CellStyle(isBold: true),
    );

    sheet.setCellValue(
      const CellCoordinate(2, 0),
      const TextCellValue('SKU-101'),
      rawInput: 'SKU-101',
    );
    sheet.setCellValue(
      const CellCoordinate(2, 1),
      const TextCellValue('Wireless Mouse'),
      rawInput: 'Wireless Mouse',
    );
    sheet.setCellValue(
      const CellCoordinate(2, 2),
      const NumberCellValue(240),
      rawInput: '240',
    );

    sheet.setCellValue(
      const CellCoordinate(3, 0),
      const TextCellValue('SKU-102'),
      rawInput: 'SKU-102',
    );
    sheet.setCellValue(
      const CellCoordinate(3, 1),
      const TextCellValue('Mechanical Keyboard'),
      rawInput: 'Mechanical Keyboard',
    );
    sheet.setCellValue(
      const CellCoordinate(3, 2),
      const NumberCellValue(85),
      rawInput: '85',
    );

    sheet.setCellValue(
      const CellCoordinate(4, 0),
      const TextCellValue('SKU-103'),
      rawInput: 'SKU-103',
    );
    sheet.setCellValue(
      const CellCoordinate(4, 1),
      const TextCellValue('4K Gaming Monitor'),
      rawInput: '4K Gaming Monitor',
    );
    sheet.setCellValue(
      const CellCoordinate(4, 2),
      const NumberCellValue(32),
      rawInput: '32',
    );

    return wb;
  }

  static Workbook createAnnualForecastSample() {
    final wb = Workbook(
      id: 'sample_annual_forecast',
      title: 'Annual Forecast 2026.gsheet',
    );
    final sheet = wb.activeSheet;
    sheet.name = 'Forecast';

    sheet.setCellValue(
      const CellCoordinate(0, 0),
      const TextCellValue('Annual Forecast 2026'),
      rawInput: 'Annual Forecast 2026',
      style: const CellStyle(isBold: true, fontSize: 14),
    );

    sheet.setCellValue(
      const CellCoordinate(1, 0),
      const TextCellValue('Quarter'),
      rawInput: 'Quarter',
      style: const CellStyle(isBold: true),
    );
    sheet.setCellValue(
      const CellCoordinate(1, 1),
      const TextCellValue('Projected Sales'),
      rawInput: 'Projected Sales',
      style: const CellStyle(isBold: true),
    );

    sheet.setCellValue(
      const CellCoordinate(2, 0),
      const TextCellValue('Q1'),
      rawInput: 'Q1',
    );
    sheet.setCellValue(
      const CellCoordinate(2, 1),
      const NumberCellValue(50000),
      rawInput: '50000',
    );

    sheet.setCellValue(
      const CellCoordinate(3, 0),
      const TextCellValue('Q2'),
      rawInput: 'Q2',
    );
    sheet.setCellValue(
      const CellCoordinate(3, 1),
      const NumberCellValue(65000),
      rawInput: '65000',
    );

    sheet.setCellValue(
      const CellCoordinate(4, 0),
      const TextCellValue('Q3'),
      rawInput: 'Q3',
    );
    sheet.setCellValue(
      const CellCoordinate(4, 1),
      const NumberCellValue(80000),
      rawInput: '80000',
    );

    sheet.setCellValue(
      const CellCoordinate(5, 0),
      const TextCellValue('Q4'),
      rawInput: 'Q4',
    );
    sheet.setCellValue(
      const CellCoordinate(5, 1),
      const NumberCellValue(95000),
      rawInput: '95000',
    );

    sheet.setCellValue(
      const CellCoordinate(6, 0),
      const TextCellValue('Total Forecast'),
      rawInput: 'Total Forecast',
      style: const CellStyle(isBold: true),
    );
    sheet.setCellValue(
      const CellCoordinate(6, 1),
      const NumberCellValue(29000),
      rawInput: '=SUM(B3:B6)',
      isFormula: true,
      style: const CellStyle(isBold: true),
    );

    return wb;
  }

  static Workbook createWelcomeSample() {
    final wb = Workbook(
      id: 'sample_welcome',
      title: 'Welcome to Grid Sheet.gsheet',
    );
    final sheet = wb.activeSheet;
    sheet.name = 'Welcome';

    sheet.setCellValue(
      const CellCoordinate(0, 0),
      const TextCellValue('Welcome to Grid Sheet'),
      rawInput: 'Welcome to Grid Sheet',
      style: const CellStyle(isBold: true, fontSize: 16),
    );
    sheet.setCellValue(
      const CellCoordinate(1, 0),
      const TextCellValue('A modern, high-performance spreadsheet engine'),
      rawInput: 'A modern, high-performance spreadsheet engine',
      style: const CellStyle(isItalic: true),
    );

    sheet.setCellValue(
      const CellCoordinate(3, 0),
      const TextCellValue('Quick Features:'),
      rawInput: 'Quick Features:',
      style: const CellStyle(isBold: true),
    );
    sheet.setCellValue(
      const CellCoordinate(4, 0),
      const TextCellValue('• 1,000+ virtual rows & columns navigation'),
      rawInput: '• 1,000+ virtual rows & columns navigation',
    );
    sheet.setCellValue(
      const CellCoordinate(5, 0),
      const TextCellValue('• Microsoft Excel (.xlsx) import & export'),
      rawInput: '• Microsoft Excel (.xlsx) import & export',
    );
    sheet.setCellValue(
      const CellCoordinate(6, 0),
      const TextCellValue(
        '• Full formula calculation engine with dependency graphs',
      ),
      rawInput: '• Full formula calculation engine with dependency graphs',
    );

    return wb;
  }

  static Workbook createMonthlyBudgetSample() {
    final wb = Workbook(
      id: 'sample_monthly_budget',
      title: 'Monthly Budget.gsheet',
    );
    final sheet = wb.activeSheet;
    sheet.name = 'Budget';

    sheet.setCellValue(
      const CellCoordinate(0, 0),
      const TextCellValue('Monthly Budget'),
      rawInput: 'Monthly Budget',
      style: const CellStyle(isBold: true, fontSize: 14),
    );

    sheet.setCellValue(
      const CellCoordinate(1, 0),
      const TextCellValue('Item'),
      rawInput: 'Item',
      style: const CellStyle(isBold: true),
    );
    sheet.setCellValue(
      const CellCoordinate(1, 1),
      const TextCellValue('Budgeted'),
      rawInput: 'Budgeted',
      style: const CellStyle(isBold: true),
    );

    sheet.setCellValue(
      const CellCoordinate(2, 0),
      const TextCellValue('Monthly Income'),
      rawInput: 'Monthly Income',
    );
    sheet.setCellValue(
      const CellCoordinate(2, 1),
      const NumberCellValue(5500),
      rawInput: '5500',
    );

    sheet.setCellValue(
      const CellCoordinate(3, 0),
      const TextCellValue('Rent / Mortgage'),
      rawInput: 'Rent / Mortgage',
    );
    sheet.setCellValue(
      const CellCoordinate(3, 1),
      const NumberCellValue(1800),
      rawInput: '1800',
    );

    sheet.setCellValue(
      const CellCoordinate(4, 0),
      const TextCellValue('Groceries & Food'),
      rawInput: 'Groceries & Food',
    );
    sheet.setCellValue(
      const CellCoordinate(4, 1),
      const NumberCellValue(650),
      rawInput: '650',
    );

    sheet.setCellValue(
      const CellCoordinate(5, 0),
      const TextCellValue('Utilities & Internet'),
      rawInput: 'Utilities & Internet',
    );
    sheet.setCellValue(
      const CellCoordinate(5, 1),
      const NumberCellValue(250),
      rawInput: '250',
    );

    sheet.setCellValue(
      const CellCoordinate(6, 0),
      const TextCellValue('Remaining Savings'),
      rawInput: 'Remaining Savings',
      style: const CellStyle(isBold: true),
    );
    sheet.setCellValue(
      const CellCoordinate(6, 1),
      const NumberCellValue(2800),
      rawInput: '=B3-SUM(B4:B6)',
      isFormula: true,
      style: const CellStyle(isBold: true),
    );

    return wb;
  }

  static Workbook createSalesPipelineSample() {
    final wb = Workbook(
      id: 'sample_sales_pipeline',
      title: 'Sales Pipeline.gsheet',
    );
    final sheet = wb.activeSheet;
    sheet.name = 'Pipeline';

    sheet.setCellValue(
      const CellCoordinate(0, 0),
      const TextCellValue('Sales Pipeline'),
      rawInput: 'Sales Pipeline',
      style: const CellStyle(isBold: true, fontSize: 14),
    );

    sheet.setCellValue(
      const CellCoordinate(1, 0),
      const TextCellValue('Client Name'),
      rawInput: 'Client Name',
      style: const CellStyle(isBold: true),
    );
    sheet.setCellValue(
      const CellCoordinate(1, 1),
      const TextCellValue('Deal Value'),
      rawInput: 'Deal Value',
      style: const CellStyle(isBold: true),
    );
    sheet.setCellValue(
      const CellCoordinate(1, 2),
      const TextCellValue('Stage'),
      rawInput: 'Stage',
      style: const CellStyle(isBold: true),
    );

    sheet.setCellValue(
      const CellCoordinate(2, 0),
      const TextCellValue('Acme Industrial'),
      rawInput: 'Acme Industrial',
    );
    sheet.setCellValue(
      const CellCoordinate(2, 1),
      const NumberCellValue(35000),
      rawInput: '35000',
    );
    sheet.setCellValue(
      const CellCoordinate(2, 2),
      const TextCellValue('Proposal Sent'),
      rawInput: 'Proposal Sent',
    );

    sheet.setCellValue(
      const CellCoordinate(3, 0),
      const TextCellValue('Globex Logistics'),
      rawInput: 'Globex Logistics',
    );
    sheet.setCellValue(
      const CellCoordinate(3, 1),
      const NumberCellValue(52000),
      rawInput: '52000',
    );
    sheet.setCellValue(
      const CellCoordinate(3, 2),
      const TextCellValue('Contract Review'),
      rawInput: 'Contract Review',
    );

    sheet.setCellValue(
      const CellCoordinate(4, 0),
      const TextCellValue('Initech Systems'),
      rawInput: 'Initech Systems',
    );
    sheet.setCellValue(
      const CellCoordinate(4, 1),
      const NumberCellValue(18500),
      rawInput: '18500',
    );
    sheet.setCellValue(
      const CellCoordinate(4, 2),
      const TextCellValue('Closed Won'),
      rawInput: 'Closed Won',
    );

    return wb;
  }
}
