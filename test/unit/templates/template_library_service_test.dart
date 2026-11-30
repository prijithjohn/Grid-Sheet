import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/templates/models/spreadsheet_template.dart';
import 'package:grid_sheet/features/templates/services/template_library_service.dart';

void main() {
  group('TemplateLibraryService', () {
    const service = TemplateLibraryService();

    test('provides exactly 10 production-grade templates', () {
      final templates = service.getTemplates();
      expect(templates.length, 10);

      final ids = templates.map((t) => t.id).toSet();
      expect(
        ids,
        containsAll([
          'personal_budget',
          'business_budget',
          'invoice_billing',
          'project_tracker',
          'employee_timesheet',
          'sales_pipeline',
          'inventory_management',
          'attendance_tracker',
          'expense_tracker',
          'financial_summary',
        ]),
      );
    });

    test('filters templates by category correctly', () {
      final finance = service.getTemplates(category: TemplateCategory.finance);
      expect(finance.length, 2);
      expect(
        finance.map((t) => t.id),
        containsAll(['expense_tracker', 'financial_summary']),
      );

      final business = service.getTemplates(
        category: TemplateCategory.business,
      );
      expect(business.length, 3);
      expect(
        business.map((t) => t.id),
        containsAll(['business_budget', 'invoice_billing', 'sales_pipeline']),
      );

      final operations = service.getTemplates(
        category: TemplateCategory.operations,
      );
      expect(operations.length, 4);

      final personal = service.getTemplates(
        category: TemplateCategory.personal,
      );
      expect(personal.length, 1);
      expect(personal.first.id, 'personal_budget');
    });

    test('getTemplateById finds existing and returns null for unknown', () {
      final t = service.getTemplateById('invoice_billing');
      expect(t, isNotNull);
      expect(t!.title, 'Invoice & Billing');

      final none = service.getTemplateById('non_existent_id');
      expect(none, isNull);
    });

    test(
      'every template generates a valid, populated Workbook with formulas',
      () {
        final templates = service.getTemplates();
        final engine = FormulaEngine();

        for (final t in templates) {
          final wb = t.createWorkbook();
          expect(wb.sheets.isNotEmpty, isTrue, reason: '${t.id} has no sheets');
          final sheet = wb.activeSheet;
          expect(
            sheet.populatedCells.isNotEmpty,
            isTrue,
            reason: '${t.id} active sheet is empty',
          );

          // Verify formulas exist and recalculation succeeds without throwing
          final formulaCells = sheet.populatedCells
              .where((c) => c.isFormula)
              .toList();
          expect(
            formulaCells.isNotEmpty,
            isTrue,
            reason: '${t.id} has no formula cells',
          );

          expect(
            () => engine.recalculateWorkbook(wb),
            returnsNormally,
            reason: '${t.id} recalculation threw an error',
          );
        }
      },
    );
  });
}
