import 'package:flutter/material.dart';

import '../../../domain/domain.dart';
import '../models/spreadsheet_template.dart';

extension _WorksheetHelper on Worksheet {
  void setCellData(
    int row,
    int col,
    CellValue value, {
    String? rawInput,
    CellStyle style = CellStyle.defaultStyle,
  }) {
    final coord = CellCoordinate(row, col);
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

/// Service providing pre-configured, production-grade spreadsheet templates.
class TemplateLibraryService {
  const TemplateLibraryService();

  /// Returns all available templates, optionally filtered by [category].
  List<SpreadsheetTemplate> getTemplates({TemplateCategory? category}) {
    final all = _templates;
    if (category == null || category == TemplateCategory.all) {
      return all;
    }
    return all.where((t) => t.category == category).toList();
  }

  /// Finds a template by its unique [id].
  SpreadsheetTemplate? getTemplateById(String id) {
    try {
      return _templates.firstWhere((t) => t.id == id);
    } catch (_) {
      return null;
    }
  }

  static const List<SpreadsheetTemplate> _templates = [
    // 1. Personal Budget
    SpreadsheetTemplate(
      id: 'personal_budget',
      title: 'Personal Budget',
      category: TemplateCategory.personal,
      description: 'Track monthly income, personal expenses, and net savings with automated totals.',
      icon: Icons.account_balance_wallet,
      accentColor: Color(0xFF00796B),
      factory: _createPersonalBudget,
    ),

    // 2. Business Budget
    SpreadsheetTemplate(
      id: 'business_budget',
      title: 'Business Budget',
      category: TemplateCategory.business,
      description: 'Comprehensive quarterly business forecast tracking revenue, COGS, operating expenses, and net profit.',
      icon: Icons.business,
      accentColor: Color(0xFF1A237E),
      factory: _createBusinessBudget,
    ),

    // 3. Invoice & Billing
    SpreadsheetTemplate(
      id: 'invoice_billing',
      title: 'Invoice & Billing',
      category: TemplateCategory.business,
      description: 'Professional invoice layout with itemized services, quantity multipliers, sales tax, and total due calculation.',
      icon: Icons.receipt_long,
      accentColor: Color(0xFF1565C0),
      factory: _createInvoiceBilling,
    ),

    // 4. Project Tracker
    SpreadsheetTemplate(
      id: 'project_tracker',
      title: 'Project Tracker',
      category: TemplateCategory.operations,
      description: 'Organize project deliverables, assignees, milestone dates, and average progress completion percentage.',
      icon: Icons.assignment,
      accentColor: Color(0xFFE65100),
      factory: _createProjectTracker,
    ),

    // 5. Employee Timesheet
    SpreadsheetTemplate(
      id: 'employee_timesheet',
      title: 'Employee Timesheet',
      category: TemplateCategory.operations,
      description: 'Weekly work hours log tracking shift start/end times, lunch breaks, total hours, and gross pay calculation.',
      icon: Icons.schedule,
      accentColor: Color(0xFFD84315),
      factory: _createEmployeeTimesheet,
    ),

    // 6. Sales Pipeline
    SpreadsheetTemplate(
      id: 'sales_pipeline',
      title: 'Sales Pipeline',
      category: TemplateCategory.business,
      description: 'Manage sales leads, deal stages, contract values, closing probabilities, and weighted revenue forecasts.',
      icon: Icons.trending_up,
      accentColor: Color(0xFF2E7D32),
      factory: _createSalesPipeline,
    ),

    // 7. Inventory Management
    SpreadsheetTemplate(
      id: 'inventory_management',
      title: 'Inventory Management',
      category: TemplateCategory.operations,
      description: 'Monitor stock quantities, reorder thresholds, unit prices, and total inventory holding valuation.',
      icon: Icons.inventory_2,
      accentColor: Color(0xFF37474F),
      factory: _createInventoryManagement,
    ),

    // 8. Attendance Tracker
    SpreadsheetTemplate(
      id: 'attendance_tracker',
      title: 'Attendance Tracker',
      category: TemplateCategory.operations,
      description: 'Weekly student or team attendance log recording daily presence, absences, and overall attendance percentage.',
      icon: Icons.how_to_reg,
      accentColor: Color(0xFF6A1B9A),
      factory: _createAttendanceTracker,
    ),

    // 9. Expense Tracker
    SpreadsheetTemplate(
      id: 'expense_tracker',
      title: 'Expense Tracker',
      category: TemplateCategory.finance,
      description: 'Detailed financial expense ledger categorizing operational and travel payments with dynamic sum summaries.',
      icon: Icons.attach_money,
      accentColor: Color(0xFF00695C),
      factory: _createExpenseTracker,
    ),

    // 10. Financial Summary
    SpreadsheetTemplate(
      id: 'financial_summary',
      title: 'Financial Summary',
      category: TemplateCategory.finance,
      description: 'Executive quarterly income statement displaying operating revenue, gross profit, EBITDA, and annual sums.',
      icon: Icons.analytics,
      accentColor: Color(0xFF4527A0),
      factory: _createFinancialSummary,
    ),
  ];

  // ==========================================
  // TEMPLATE 1: PERSONAL BUDGET
  // ==========================================
  static Workbook _createPersonalBudget() {
    final wb = Workbook(id: 'tpl_personal_budget', title: 'Personal Budget');
    final s = wb.activeSheet;
    s.name = 'Monthly Budget';

    const headerStyle = CellStyle(
      isBold: true,
      fontSize: 13,
      fillColor: 0xFFE0F2F1,
    );
    const sectionStyle = CellStyle(
      isBold: true,
      fontSize: 11,
      textColor: 0xFF00796B,
    );
    const boldStyle = CellStyle(isBold: true);

    s.setCellData(
      0,
      0,
      const TextCellValue('Personal Monthly Budget'),
      style: const CellStyle(isBold: true, fontSize: 16),
    );
    s.setCellData(2, 0, const TextCellValue('Category'), style: headerStyle);
    s.setCellData(2, 1, const TextCellValue('Description'), style: headerStyle);
    s.setCellData(2, 2, const TextCellValue('Amount (\$)'), style: headerStyle);

    // Income
    s.setCellData(3, 0, const TextCellValue('INCOME'), style: sectionStyle);
    s.setCellData(4, 0, const TextCellValue('Salary'), rawInput: 'Salary');
    s.setCellData(
      4,
      1,
      const TextCellValue('Primary Employment'),
      rawInput: 'Primary Employment',
    );
    s.setCellData(4, 2, const NumberCellValue(4500), rawInput: '4500');

    s.setCellData(
      5,
      0,
      const TextCellValue('Freelance'),
      rawInput: 'Freelance',
    );
    s.setCellData(
      5,
      1,
      const TextCellValue('Design & Consulting'),
      rawInput: 'Design & Consulting',
    );
    s.setCellData(5, 2, const NumberCellValue(800), rawInput: '800');

    s.setCellData(
      6,
      0,
      const TextCellValue('Investments'),
      rawInput: 'Investments',
    );
    s.setCellData(
      6,
      1,
      const TextCellValue('Dividends & Interest'),
      rawInput: 'Dividends & Interest',
    );
    s.setCellData(6, 2, const NumberCellValue(250), rawInput: '250');

    s.setCellData(7, 0, const TextCellValue('Total Income'), style: boldStyle);
    s.setCellData(
      7,
      2,
      const NumberCellValue(5550),
      rawInput: '=SUM(C5:C7)',
      style: boldStyle,
    );

    // Expenses
    s.setCellData(9, 0, const TextCellValue('EXPENSES'), style: sectionStyle);
    s.setCellData(10, 0, const TextCellValue('Housing'), rawInput: 'Housing');
    s.setCellData(
      10,
      1,
      const TextCellValue('Rent / Mortgage'),
      rawInput: 'Rent / Mortgage',
    );
    s.setCellData(10, 2, const NumberCellValue(1600), rawInput: '1600');

    s.setCellData(
      11,
      0,
      const TextCellValue('Utilities'),
      rawInput: 'Utilities',
    );
    s.setCellData(
      11,
      1,
      const TextCellValue('Electric, Water, Internet'),
      rawInput: 'Electric, Water, Internet',
    );
    s.setCellData(11, 2, const NumberCellValue(280), rawInput: '280');

    s.setCellData(
      12,
      0,
      const TextCellValue('Groceries'),
      rawInput: 'Groceries',
    );
    s.setCellData(
      12,
      1,
      const TextCellValue('Supermarket & Supplies'),
      rawInput: 'Supermarket & Supplies',
    );
    s.setCellData(12, 2, const NumberCellValue(550), rawInput: '550');

    s.setCellData(
      13,
      0,
      const TextCellValue('Transportation'),
      rawInput: 'Transportation',
    );
    s.setCellData(
      13,
      1,
      const TextCellValue('Fuel, Transit & Insurance'),
      rawInput: 'Fuel, Transit & Insurance',
    );
    s.setCellData(13, 2, const NumberCellValue(320), rawInput: '320');

    s.setCellData(
      14,
      0,
      const TextCellValue('Entertainment'),
      rawInput: 'Entertainment',
    );
    s.setCellData(
      14,
      1,
      const TextCellValue('Dining, Subscriptions'),
      rawInput: 'Dining, Subscriptions',
    );
    s.setCellData(14, 2, const NumberCellValue(200), rawInput: '200');

    s.setCellData(
      15,
      0,
      const TextCellValue('Total Expenses'),
      style: boldStyle,
    );
    s.setCellData(
      15,
      2,
      const NumberCellValue(2950),
      rawInput: '=SUM(C11:C15)',
      style: boldStyle,
    );

    // Net Savings
    s.setCellData(
      17,
      0,
      const TextCellValue('NET SAVINGS'),
      style: const CellStyle(isBold: true, fontSize: 12),
    );
    s.setCellData(
      17,
      2,
      const NumberCellValue(2600),
      rawInput: '=C8-C16',
      style: const CellStyle(isBold: true, fontSize: 12),
    );

    return wb;
  }

  // ==========================================
  // TEMPLATE 2: BUSINESS BUDGET
  // ==========================================
  static Workbook _createBusinessBudget() {
    final wb = Workbook(id: 'tpl_business_budget', title: 'Business Budget');
    final s = wb.activeSheet;
    s.name = 'Budget 2026';

    const headerStyle = CellStyle(isBold: true, fillColor: 0xFFE8EAF6);
    const sectionStyle = CellStyle(isBold: true, textColor: 0xFF1A237E);
    const boldStyle = CellStyle(isBold: true);

    s.setCellData(
      0,
      0,
      const TextCellValue('Annual Business Operating Budget'),
      style: const CellStyle(isBold: true, fontSize: 16),
    );
    s.setCellData(
      2,
      0,
      const TextCellValue('Account Line'),
      style: headerStyle,
    );
    s.setCellData(2, 1, const TextCellValue('Q1'), style: headerStyle);
    s.setCellData(2, 2, const TextCellValue('Q2'), style: headerStyle);
    s.setCellData(2, 3, const TextCellValue('Q3'), style: headerStyle);
    s.setCellData(2, 4, const TextCellValue('Q4'), style: headerStyle);
    s.setCellData(2, 5, const TextCellValue('Full Year'), style: headerStyle);

    // Revenue
    s.setCellData(3, 0, const TextCellValue('REVENUE'), style: sectionStyle);
    s.setCellData(4, 0, const TextCellValue('Product Sales'));
    s.setCellData(4, 1, const NumberCellValue(45000), rawInput: '45000');
    s.setCellData(4, 2, const NumberCellValue(52000), rawInput: '52000');
    s.setCellData(4, 3, const NumberCellValue(61000), rawInput: '61000');
    s.setCellData(4, 4, const NumberCellValue(75000), rawInput: '75000');
    s.setCellData(
      4,
      5,
      const NumberCellValue(233000),
      rawInput: '=SUM(B5:E5)',
      style: boldStyle,
    );

    s.setCellData(5, 0, const TextCellValue('Professional Services'));
    s.setCellData(5, 1, const NumberCellValue(18000), rawInput: '18000');
    s.setCellData(5, 2, const NumberCellValue(22000), rawInput: '22000');
    s.setCellData(5, 3, const NumberCellValue(25000), rawInput: '25000');
    s.setCellData(5, 4, const NumberCellValue(28000), rawInput: '28000');
    s.setCellData(
      5,
      5,
      const NumberCellValue(93000),
      rawInput: '=SUM(B6:E6)',
      style: boldStyle,
    );

    s.setCellData(6, 0, const TextCellValue('Total Revenue'), style: boldStyle);
    s.setCellData(
      6,
      1,
      const NumberCellValue(63000),
      rawInput: '=SUM(B5:B6)',
      style: boldStyle,
    );
    s.setCellData(
      6,
      2,
      const NumberCellValue(74000),
      rawInput: '=SUM(C5:C6)',
      style: boldStyle,
    );
    s.setCellData(
      6,
      3,
      const NumberCellValue(86000),
      rawInput: '=SUM(D5:D6)',
      style: boldStyle,
    );
    s.setCellData(
      6,
      4,
      const NumberCellValue(103000),
      rawInput: '=SUM(E5:E6)',
      style: boldStyle,
    );
    s.setCellData(
      6,
      5,
      const NumberCellValue(326000),
      rawInput: '=SUM(F5:F6)',
      style: boldStyle,
    );

    // COGS
    s.setCellData(
      8,
      0,
      const TextCellValue('COST OF GOODS SOLD (COGS)'),
      style: sectionStyle,
    );
    s.setCellData(9, 0, const TextCellValue('Materials & Direct Costs'));
    s.setCellData(9, 1, const NumberCellValue(15000), rawInput: '15000');
    s.setCellData(9, 2, const NumberCellValue(17000), rawInput: '17000');
    s.setCellData(9, 3, const NumberCellValue(20000), rawInput: '20000');
    s.setCellData(9, 4, const NumberCellValue(24000), rawInput: '24000');
    s.setCellData(
      9,
      5,
      const NumberCellValue(76000),
      rawInput: '=SUM(B10:E10)',
      style: boldStyle,
    );

    s.setCellData(10, 0, const TextCellValue('Gross Profit'), style: boldStyle);
    s.setCellData(
      10,
      1,
      const NumberCellValue(48000),
      rawInput: '=B7-B10',
      style: boldStyle,
    );
    s.setCellData(
      10,
      2,
      const NumberCellValue(57000),
      rawInput: '=C7-C10',
      style: boldStyle,
    );
    s.setCellData(
      10,
      3,
      const NumberCellValue(66000),
      rawInput: '=D7-D10',
      style: boldStyle,
    );
    s.setCellData(
      10,
      4,
      const NumberCellValue(79000),
      rawInput: '=E7-E10',
      style: boldStyle,
    );
    s.setCellData(
      10,
      5,
      const NumberCellValue(250000),
      rawInput: '=F7-F10',
      style: boldStyle,
    );

    return wb;
  }

  // ==========================================
  // TEMPLATE 3: INVOICE & BILLING
  // ==========================================
  static Workbook _createInvoiceBilling() {
    final wb = Workbook(id: 'tpl_invoice_billing', title: 'Invoice & Billing');
    final s = wb.activeSheet;
    s.name = 'Invoice';

    const headerStyle = CellStyle(isBold: true, fillColor: 0xFFE3F2FD);
    const boldStyle = CellStyle(isBold: true);

    s.setCellData(
      0,
      0,
      const TextCellValue('INVOICE'),
      style: const CellStyle(isBold: true, fontSize: 20),
    );
    s.setCellData(1, 0, const TextCellValue('Invoice No: INV-2026-0042'));
    s.setCellData(2, 0, const TextCellValue('Invoice Date: 2026-11-28'));
    s.setCellData(3, 0, const TextCellValue('Due Date: 2026-12-28'));

    s.setCellData(1, 3, const TextCellValue('Billed To:'));
    s.setCellData(2, 3, const TextCellValue('Acme Corporation'));
    s.setCellData(3, 3, const TextCellValue('100 Market St, San Francisco'));

    s.setCellData(
      5,
      0,
      const TextCellValue('Item Description'),
      style: headerStyle,
    );
    s.setCellData(5, 1, const TextCellValue('Quantity'), style: headerStyle);
    s.setCellData(
      5,
      2,
      const TextCellValue('Unit Price (\$)'),
      style: headerStyle,
    );
    s.setCellData(
      5,
      3,
      const TextCellValue('Line Total (\$)'),
      style: headerStyle,
    );

    s.setCellData(6, 0, const TextCellValue('Custom Spreadsheet Engine Setup'));
    s.setCellData(6, 1, const NumberCellValue(1), rawInput: '1');
    s.setCellData(6, 2, const NumberCellValue(2500), rawInput: '2500');
    s.setCellData(6, 3, const NumberCellValue(2500), rawInput: '=B7*C7');

    s.setCellData(
      7,
      0,
      const TextCellValue('Responsive UI Optimization (Mobile & Web)'),
    );
    s.setCellData(7, 1, const NumberCellValue(2), rawInput: '2');
    s.setCellData(7, 2, const NumberCellValue(1200), rawInput: '1200');
    s.setCellData(7, 3, const NumberCellValue(2400), rawInput: '=B8*C8');

    s.setCellData(
      8,
      0,
      const TextCellValue('Formula Engine Extension & Bug Fixes'),
    );
    s.setCellData(8, 1, const NumberCellValue(5), rawInput: '5');
    s.setCellData(8, 2, const NumberCellValue(300), rawInput: '300');
    s.setCellData(8, 3, const NumberCellValue(1500), rawInput: '=B9*C9');

    s.setCellData(10, 2, const TextCellValue('Subtotal:'), style: boldStyle);
    s.setCellData(
      10,
      3,
      const NumberCellValue(6400),
      rawInput: '=SUM(D7:D9)',
      style: boldStyle,
    );

    s.setCellData(11, 2, const TextCellValue('Sales Tax (8%):'));
    s.setCellData(11, 3, const NumberCellValue(512), rawInput: '=D11*0.08');

    s.setCellData(
      12,
      2,
      const TextCellValue('Total Due (\$) :'),
      style: const CellStyle(isBold: true, fontSize: 12),
    );
    s.setCellData(
      12,
      3,
      const NumberCellValue(6912),
      rawInput: '=D11+D12',
      style: const CellStyle(isBold: true, fontSize: 12),
    );

    return wb;
  }

  // ==========================================
  // TEMPLATE 4: PROJECT TRACKER
  // ==========================================
  static Workbook _createProjectTracker() {
    final wb = Workbook(id: 'tpl_project_tracker', title: 'Project Tracker');
    final s = wb.activeSheet;
    s.name = 'Tasks';

    const headerStyle = CellStyle(isBold: true, fillColor: 0xFFFFF3E0);
    const boldStyle = CellStyle(isBold: true);

    s.setCellData(
      0,
      0,
      const TextCellValue('Project Milestone Tracker'),
      style: const CellStyle(isBold: true, fontSize: 16),
    );
    s.setCellData(2, 0, const TextCellValue('Task Name'), style: headerStyle);
    s.setCellData(2, 1, const TextCellValue('Assignee'), style: headerStyle);
    s.setCellData(2, 2, const TextCellValue('Start Date'), style: headerStyle);
    s.setCellData(2, 3, const TextCellValue('Due Date'), style: headerStyle);
    s.setCellData(2, 4, const TextCellValue('Status'), style: headerStyle);
    s.setCellData(
      2,
      5,
      const TextCellValue('Completion %'),
      style: headerStyle,
    );

    s.setCellData(3, 0, const TextCellValue('Requirements Gathering'));
    s.setCellData(3, 1, const TextCellValue('Alice M.'));
    s.setCellData(3, 2, const TextCellValue('2026-11-01'));
    s.setCellData(3, 3, const TextCellValue('2026-11-07'));
    s.setCellData(3, 4, const TextCellValue('Completed'));
    s.setCellData(3, 5, const NumberCellValue(100), rawInput: '100');

    s.setCellData(4, 0, const TextCellValue('Architecture Design'));
    s.setCellData(4, 1, const TextCellValue('Bob T.'));
    s.setCellData(4, 2, const TextCellValue('2026-11-08'));
    s.setCellData(4, 3, const TextCellValue('2026-11-15'));
    s.setCellData(4, 4, const TextCellValue('Completed'));
    s.setCellData(4, 5, const NumberCellValue(100), rawInput: '100');

    s.setCellData(5, 0, const TextCellValue('Core Implementation'));
    s.setCellData(5, 1, const TextCellValue('Carol W.'));
    s.setCellData(5, 2, const TextCellValue('2026-11-16'));
    s.setCellData(5, 3, const TextCellValue('2026-12-05'));
    s.setCellData(5, 4, const TextCellValue('In Progress'));
    s.setCellData(5, 5, const NumberCellValue(65), rawInput: '65');

    s.setCellData(6, 0, const TextCellValue('Quality Assurance & Testing'));
    s.setCellData(6, 1, const TextCellValue('David K.'));
    s.setCellData(6, 2, const TextCellValue('2026-12-06'));
    s.setCellData(6, 3, const TextCellValue('2026-12-15'));
    s.setCellData(6, 4, const TextCellValue('Pending'));
    s.setCellData(6, 5, const NumberCellValue(0), rawInput: '0');

    s.setCellData(
      8,
      4,
      const TextCellValue('Average Progress:'),
      style: boldStyle,
    );
    s.setCellData(
      8,
      5,
      const NumberCellValue(66.25),
      rawInput: '=AVERAGE(F4:F7)',
      style: boldStyle,
    );

    return wb;
  }

  // ==========================================
  // TEMPLATE 5: EMPLOYEE TIMESHEET
  // ==========================================
  static Workbook _createEmployeeTimesheet() {
    final wb = Workbook(
      id: 'tpl_employee_timesheet',
      title: 'Employee Timesheet',
    );
    final s = wb.activeSheet;
    s.name = 'Timesheet';

    const headerStyle = CellStyle(isBold: true, fillColor: 0xFFFBE9E7);
    const boldStyle = CellStyle(isBold: true);

    s.setCellData(
      0,
      0,
      const TextCellValue('Weekly Employee Timesheet'),
      style: const CellStyle(isBold: true, fontSize: 16),
    );
    s.setCellData(1, 0, const TextCellValue('Employee: Jane Doe'));
    s.setCellData(1, 3, const TextCellValue('Week Ending: 2026-11-28'));

    s.setCellData(3, 0, const TextCellValue('Day'), style: headerStyle);
    s.setCellData(3, 1, const TextCellValue('Time In'), style: headerStyle);
    s.setCellData(3, 2, const TextCellValue('Time Out'), style: headerStyle);
    s.setCellData(3, 3, const TextCellValue('Lunch (Hrs)'), style: headerStyle);
    s.setCellData(3, 4, const TextCellValue('Total Hours'), style: headerStyle);

    final days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday'];
    for (int i = 0; i < days.length; i++) {
      s.setCellData(4 + i, 0, TextCellValue(days[i]));
      s.setCellData(4 + i, 1, const TextCellValue('09:00'));
      s.setCellData(4 + i, 2, const TextCellValue('17:30'));
      s.setCellData(4 + i, 3, const NumberCellValue(0.5), rawInput: '0.5');
      s.setCellData(4 + i, 4, const NumberCellValue(8.0), rawInput: '8.0');
    }

    s.setCellData(
      10,
      3,
      const TextCellValue('Total Weekly Hours:'),
      style: boldStyle,
    );
    s.setCellData(
      10,
      4,
      const NumberCellValue(40.0),
      rawInput: '=SUM(E5:E9)',
      style: boldStyle,
    );

    s.setCellData(
      11,
      3,
      const TextCellValue('Hourly Rate (\$):'),
      style: boldStyle,
    );
    s.setCellData(11, 4, const NumberCellValue(45.0), rawInput: '45.0');

    s.setCellData(
      12,
      3,
      const TextCellValue('Gross Pay (\$):'),
      style: const CellStyle(isBold: true, fontSize: 12),
    );
    s.setCellData(
      12,
      4,
      const NumberCellValue(1800.0),
      rawInput: '=E11*E12',
      style: const CellStyle(isBold: true, fontSize: 12),
    );

    return wb;
  }

  // ==========================================
  // TEMPLATE 6: SALES PIPELINE
  // ==========================================
  static Workbook _createSalesPipeline() {
    final wb = Workbook(id: 'tpl_sales_pipeline', title: 'Sales Pipeline');
    final s = wb.activeSheet;
    s.name = 'Pipeline';

    const headerStyle = CellStyle(isBold: true, fillColor: 0xFFE8F5E9);
    const boldStyle = CellStyle(isBold: true);

    s.setCellData(
      0,
      0,
      const TextCellValue('B2B Sales Pipeline Forecast'),
      style: const CellStyle(isBold: true, fontSize: 16),
    );
    s.setCellData(
      2,
      0,
      const TextCellValue('Lead / Company'),
      style: headerStyle,
    );
    s.setCellData(
      2,
      1,
      const TextCellValue('Contact Person'),
      style: headerStyle,
    );
    s.setCellData(2, 2, const TextCellValue('Stage'), style: headerStyle);
    s.setCellData(
      2,
      3,
      const TextCellValue('Deal Value (\$)'),
      style: headerStyle,
    );
    s.setCellData(2, 4, const TextCellValue('Probability'), style: headerStyle);
    s.setCellData(
      2,
      5,
      const TextCellValue('Weighted Value (\$)'),
      style: headerStyle,
    );

    s.setCellData(3, 0, const TextCellValue('Apex Global'));
    s.setCellData(3, 1, const TextCellValue('Sarah Connor'));
    s.setCellData(3, 2, const TextCellValue('Qualified'));
    s.setCellData(3, 3, const NumberCellValue(25000), rawInput: '25000');
    s.setCellData(3, 4, const NumberCellValue(0.40), rawInput: '0.40');
    s.setCellData(3, 5, const NumberCellValue(10000), rawInput: '=D4*E4');

    s.setCellData(4, 0, const TextCellValue('Beacon Logistics'));
    s.setCellData(4, 1, const TextCellValue('Mark Miller'));
    s.setCellData(4, 2, const TextCellValue('Proposal Sent'));
    s.setCellData(4, 3, const NumberCellValue(60000), rawInput: '60000');
    s.setCellData(4, 4, const NumberCellValue(0.60), rawInput: '0.60');
    s.setCellData(4, 5, const NumberCellValue(36000), rawInput: '=D5*E5');

    s.setCellData(5, 0, const TextCellValue('Crestview Health'));
    s.setCellData(5, 1, const TextCellValue('Dr. Wilson'));
    s.setCellData(5, 2, const TextCellValue('Negotiation'));
    s.setCellData(5, 3, const NumberCellValue(90000), rawInput: '90000');
    s.setCellData(5, 4, const NumberCellValue(0.80), rawInput: '0.80');
    s.setCellData(5, 5, const NumberCellValue(72000), rawInput: '=D6*E6');

    s.setCellData(
      7,
      2,
      const TextCellValue('Total Pipeline:'),
      style: boldStyle,
    );
    s.setCellData(
      7,
      3,
      const NumberCellValue(175000),
      rawInput: '=SUM(D4:D6)',
      style: boldStyle,
    );
    s.setCellData(
      7,
      4,
      const TextCellValue('Total Forecast:'),
      style: boldStyle,
    );
    s.setCellData(
      7,
      5,
      const NumberCellValue(118000),
      rawInput: '=SUM(F4:F6)',
      style: boldStyle,
    );

    return wb;
  }

  // ==========================================
  // TEMPLATE 7: INVENTORY MANAGEMENT
  // ==========================================
  static Workbook _createInventoryManagement() {
    final wb = Workbook(
      id: 'tpl_inventory_management',
      title: 'Inventory Management',
    );
    final s = wb.activeSheet;
    s.name = 'Inventory';

    const headerStyle = CellStyle(isBold: true, fillColor: 0xFFECEFF1);
    const boldStyle = CellStyle(isBold: true);

    s.setCellData(
      0,
      0,
      const TextCellValue('Warehouse Inventory Ledger'),
      style: const CellStyle(isBold: true, fontSize: 16),
    );
    s.setCellData(2, 0, const TextCellValue('SKU'), style: headerStyle);
    s.setCellData(2, 1, const TextCellValue('Item Name'), style: headerStyle);
    s.setCellData(2, 2, const TextCellValue('Category'), style: headerStyle);
    s.setCellData(
      2,
      3,
      const TextCellValue('Unit Cost (\$)'),
      style: headerStyle,
    );
    s.setCellData(2, 4, const TextCellValue('In Stock'), style: headerStyle);
    s.setCellData(
      2,
      5,
      const TextCellValue('Total Value (\$)'),
      style: headerStyle,
    );
    s.setCellData(
      2,
      6,
      const TextCellValue('Reorder Level'),
      style: headerStyle,
    );

    s.setCellData(3, 0, const TextCellValue('SKU-1001'));
    s.setCellData(3, 1, const TextCellValue('Wireless Optical Mouse'));
    s.setCellData(3, 2, const TextCellValue('Peripherals'));
    s.setCellData(3, 3, const NumberCellValue(14.50), rawInput: '14.50');
    s.setCellData(3, 4, const NumberCellValue(120), rawInput: '120');
    s.setCellData(3, 5, const NumberCellValue(1740), rawInput: '=D4*E4');
    s.setCellData(3, 6, const NumberCellValue(25), rawInput: '25');

    s.setCellData(4, 0, const TextCellValue('SKU-1002'));
    s.setCellData(4, 1, const TextCellValue('Mechanical Keyboard'));
    s.setCellData(4, 2, const TextCellValue('Peripherals'));
    s.setCellData(4, 3, const NumberCellValue(55.00), rawInput: '55.00');
    s.setCellData(4, 4, const NumberCellValue(45), rawInput: '45');
    s.setCellData(4, 5, const NumberCellValue(2475), rawInput: '=D5*E5');
    s.setCellData(4, 6, const NumberCellValue(15), rawInput: '15');

    s.setCellData(5, 0, const TextCellValue('SKU-1003'));
    s.setCellData(5, 1, const TextCellValue('USB-C 4K Monitor Dock'));
    s.setCellData(5, 2, const TextCellValue('Accessories'));
    s.setCellData(5, 3, const NumberCellValue(85.00), rawInput: '85.00');
    s.setCellData(5, 4, const NumberCellValue(30), rawInput: '30');
    s.setCellData(5, 5, const NumberCellValue(2550), rawInput: '=D6*E6');
    s.setCellData(5, 6, const NumberCellValue(10), rawInput: '10');

    s.setCellData(
      7,
      4,
      const TextCellValue('Total Valuation:'),
      style: boldStyle,
    );
    s.setCellData(
      7,
      5,
      const NumberCellValue(6765),
      rawInput: '=SUM(F4:F6)',
      style: boldStyle,
    );

    return wb;
  }

  // ==========================================
  // TEMPLATE 8: ATTENDANCE TRACKER
  // ==========================================
  static Workbook _createAttendanceTracker() {
    final wb = Workbook(
      id: 'tpl_attendance_tracker',
      title: 'Attendance Tracker',
    );
    final s = wb.activeSheet;
    s.name = 'Attendance';

    const headerStyle = CellStyle(isBold: true, fillColor: 0xFFF3E5F5);
    const boldStyle = CellStyle(isBold: true);

    s.setCellData(
      0,
      0,
      const TextCellValue('Class / Team Attendance Log'),
      style: const CellStyle(isBold: true, fontSize: 16),
    );
    s.setCellData(
      2,
      0,
      const TextCellValue('Student / Employee'),
      style: headerStyle,
    );
    s.setCellData(2, 1, const TextCellValue('Mon'), style: headerStyle);
    s.setCellData(2, 2, const TextCellValue('Tue'), style: headerStyle);
    s.setCellData(2, 3, const TextCellValue('Wed'), style: headerStyle);
    s.setCellData(2, 4, const TextCellValue('Thu'), style: headerStyle);
    s.setCellData(2, 5, const TextCellValue('Fri'), style: headerStyle);
    s.setCellData(
      2,
      6,
      const TextCellValue('Days Present'),
      style: headerStyle,
    );

    final roster = [
      'Alex Johnson',
      'Brian Smith',
      'Chloe Martinez',
      'Daniel Lee',
    ];
    for (int i = 0; i < roster.length; i++) {
      final r = 3 + i;
      s.setCellData(r, 0, TextCellValue(roster[i]));
      s.setCellData(r, 1, const NumberCellValue(1), rawInput: '1');
      s.setCellData(r, 2, const NumberCellValue(1), rawInput: '1');
      s.setCellData(
        r,
        3,
        NumberCellValue(i == 1 ? 0 : 1),
        rawInput: i == 1 ? '0' : '1',
      );
      s.setCellData(r, 4, const NumberCellValue(1), rawInput: '1');
      s.setCellData(r, 5, const NumberCellValue(1), rawInput: '1');
      s.setCellData(
        r,
        6,
        NumberCellValue(i == 1 ? 4 : 5),
        rawInput: '=SUM(B${r + 1}:F${r + 1})',
        style: boldStyle,
      );
    }

    s.setCellData(
      8,
      0,
      const TextCellValue('Daily Total Present'),
      style: boldStyle,
    );
    s.setCellData(
      8,
      1,
      const NumberCellValue(4),
      rawInput: '=SUM(B4:B7)',
      style: boldStyle,
    );
    s.setCellData(
      8,
      2,
      const NumberCellValue(4),
      rawInput: '=SUM(C4:C7)',
      style: boldStyle,
    );
    s.setCellData(
      8,
      3,
      const NumberCellValue(3),
      rawInput: '=SUM(D4:D7)',
      style: boldStyle,
    );
    s.setCellData(
      8,
      4,
      const NumberCellValue(4),
      rawInput: '=SUM(E4:E7)',
      style: boldStyle,
    );
    s.setCellData(
      8,
      5,
      const NumberCellValue(4),
      rawInput: '=SUM(F4:F7)',
      style: boldStyle,
    );

    return wb;
  }

  // ==========================================
  // TEMPLATE 9: EXPENSE TRACKER
  // ==========================================
  static Workbook _createExpenseTracker() {
    final wb = Workbook(id: 'tpl_expense_tracker', title: 'Expense Tracker');
    final s = wb.activeSheet;
    s.name = 'Expenses';

    const headerStyle = CellStyle(isBold: true, fillColor: 0xFFE0F2F1);
    const boldStyle = CellStyle(isBold: true);

    s.setCellData(
      0,
      0,
      const TextCellValue('Operational Expense Ledger'),
      style: const CellStyle(isBold: true, fontSize: 16),
    );
    s.setCellData(2, 0, const TextCellValue('Date'), style: headerStyle);
    s.setCellData(2, 1, const TextCellValue('Category'), style: headerStyle);
    s.setCellData(2, 2, const TextCellValue('Vendor'), style: headerStyle);
    s.setCellData(
      2,
      3,
      const TextCellValue('Payment Method'),
      style: headerStyle,
    );
    s.setCellData(2, 4, const TextCellValue('Amount (\$)'), style: headerStyle);

    s.setCellData(3, 0, const TextCellValue('2026-11-05'));
    s.setCellData(3, 1, const TextCellValue('Software'));
    s.setCellData(3, 2, const TextCellValue('Cloud Hosting Co.'));
    s.setCellData(3, 3, const TextCellValue('Credit Card'));
    s.setCellData(3, 4, const NumberCellValue(249.00), rawInput: '249.00');

    s.setCellData(4, 0, const TextCellValue('2026-11-10'));
    s.setCellData(4, 1, const TextCellValue('Office Supplies'));
    s.setCellData(4, 2, const TextCellValue('Staples Express'));
    s.setCellData(4, 3, const TextCellValue('Corporate Debit'));
    s.setCellData(4, 4, const NumberCellValue(85.40), rawInput: '85.40');

    s.setCellData(5, 0, const TextCellValue('2026-11-14'));
    s.setCellData(5, 1, const TextCellValue('Travel & Lodging'));
    s.setCellData(5, 2, const TextCellValue('Metro Airlines'));
    s.setCellData(5, 3, const TextCellValue('Credit Card'));
    s.setCellData(5, 4, const NumberCellValue(420.00), rawInput: '420.00');

    s.setCellData(6, 0, const TextCellValue('2026-11-20'));
    s.setCellData(6, 1, const TextCellValue('Client Dinner'));
    s.setCellData(6, 2, const TextCellValue('The Bistro'));
    s.setCellData(6, 3, const TextCellValue('Credit Card'));
    s.setCellData(6, 4, const NumberCellValue(135.50), rawInput: '135.50');

    s.setCellData(
      8,
      3,
      const TextCellValue('Total Expenses:'),
      style: boldStyle,
    );
    s.setCellData(
      8,
      4,
      const NumberCellValue(889.90),
      rawInput: '=SUM(E4:E7)',
      style: boldStyle,
    );

    return wb;
  }

  // ==========================================
  // TEMPLATE 10: FINANCIAL SUMMARY
  // ==========================================
  static Workbook _createFinancialSummary() {
    final wb = Workbook(
      id: 'tpl_financial_summary',
      title: 'Financial Summary',
    );
    final s = wb.activeSheet;
    s.name = 'Financial Statement';

    const headerStyle = CellStyle(isBold: true, fillColor: 0xFFEDE7F6);
    const boldStyle = CellStyle(isBold: true);

    s.setCellData(
      0,
      0,
      const TextCellValue('Executive Financial Performance Summary'),
      style: const CellStyle(isBold: true, fontSize: 16),
    );
    s.setCellData(2, 0, const TextCellValue('Metric'), style: headerStyle);
    s.setCellData(2, 1, const TextCellValue('Q1 2026'), style: headerStyle);
    s.setCellData(2, 2, const TextCellValue('Q2 2026'), style: headerStyle);
    s.setCellData(2, 3, const TextCellValue('Q3 2026'), style: headerStyle);
    s.setCellData(2, 4, const TextCellValue('Q4 2026'), style: headerStyle);
    s.setCellData(
      2,
      5,
      const TextCellValue('Annual Total'),
      style: headerStyle,
    );

    s.setCellData(3, 0, const TextCellValue('Gross Revenue'));
    s.setCellData(3, 1, const NumberCellValue(120000), rawInput: '120000');
    s.setCellData(3, 2, const NumberCellValue(145000), rawInput: '145000');
    s.setCellData(3, 3, const NumberCellValue(160000), rawInput: '160000');
    s.setCellData(3, 4, const NumberCellValue(190000), rawInput: '190000');
    s.setCellData(
      3,
      5,
      const NumberCellValue(615000),
      rawInput: '=SUM(B4:E4)',
      style: boldStyle,
    );

    s.setCellData(4, 0, const TextCellValue('Cost of Goods Sold (COGS)'));
    s.setCellData(4, 1, const NumberCellValue(40000), rawInput: '40000');
    s.setCellData(4, 2, const NumberCellValue(48000), rawInput: '48000');
    s.setCellData(4, 3, const NumberCellValue(52000), rawInput: '52000');
    s.setCellData(4, 4, const NumberCellValue(60000), rawInput: '60000');
    s.setCellData(
      4,
      5,
      const NumberCellValue(200000),
      rawInput: '=SUM(B5:E5)',
      style: boldStyle,
    );

    s.setCellData(5, 0, const TextCellValue('Gross Profit'), style: boldStyle);
    s.setCellData(
      5,
      1,
      const NumberCellValue(80000),
      rawInput: '=B4-B5',
      style: boldStyle,
    );
    s.setCellData(
      5,
      2,
      const NumberCellValue(97000),
      rawInput: '=C4-C5',
      style: boldStyle,
    );
    s.setCellData(
      5,
      3,
      const NumberCellValue(108000),
      rawInput: '=D4-D5',
      style: boldStyle,
    );
    s.setCellData(
      5,
      4,
      const NumberCellValue(130000),
      rawInput: '=E4-E5',
      style: boldStyle,
    );
    s.setCellData(
      5,
      5,
      const NumberCellValue(415000),
      rawInput: '=F4-F5',
      style: boldStyle,
    );

    s.setCellData(7, 0, const TextCellValue('Operating Expenses'));
    s.setCellData(7, 1, const NumberCellValue(35000), rawInput: '35000');
    s.setCellData(7, 2, const NumberCellValue(38000), rawInput: '38000');
    s.setCellData(7, 3, const NumberCellValue(42000), rawInput: '42000');
    s.setCellData(7, 4, const NumberCellValue(45000), rawInput: '45000');
    s.setCellData(
      7,
      5,
      const NumberCellValue(160000),
      rawInput: '=SUM(B8:E8)',
      style: boldStyle,
    );

    s.setCellData(
      8,
      0,
      const TextCellValue('EBITDA / Operating Income'),
      style: const CellStyle(isBold: true, fontSize: 12),
    );
    s.setCellData(
      8,
      1,
      const NumberCellValue(45000),
      rawInput: '=B6-B8',
      style: const CellStyle(isBold: true, fontSize: 12),
    );
    s.setCellData(
      8,
      2,
      const NumberCellValue(59000),
      rawInput: '=C6-C8',
      style: const CellStyle(isBold: true, fontSize: 12),
    );
    s.setCellData(
      8,
      3,
      const NumberCellValue(66000),
      rawInput: '=D6-D8',
      style: const CellStyle(isBold: true, fontSize: 12),
    );
    s.setCellData(
      8,
      4,
      const NumberCellValue(85000),
      rawInput: '=E6-E8',
      style: const CellStyle(isBold: true, fontSize: 12),
    );
    s.setCellData(
      8,
      5,
      const NumberCellValue(255000),
      rawInput: '=F6-F8',
      style: const CellStyle(isBold: true, fontSize: 12),
    );

    return wb;
  }
}
