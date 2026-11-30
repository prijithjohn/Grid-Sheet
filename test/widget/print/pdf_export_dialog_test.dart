import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/print/dialogs/pdf_export_dialog.dart';

void main() {
  group('PdfExportDialog Widget Tests', () {
    late WorkbookState state;
    late Workbook workbook;
    late Worksheet sheet;

    setUp(() {
      sheet = Worksheet(id: 'sheet1', name: 'Q1 Financials');
      workbook = Workbook(id: 'wb1', initialSheets: [sheet]);
      state = WorkbookState(initialWorkbook: workbook);
    });

    testWidgets('renders all designer controls and export triggers', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => PdfExportDialog.show(context, state: state),
                child: const Text('Open Dialog'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      // Verify Header
      expect(find.text('Direct PDF Export & Report Designer'), findsOneWidget);

      // Verify Scope chips
      expect(find.text('Active Sheet'), findsOneWidget);
      expect(find.text('Entire Workbook'), findsOneWidget);

      // Verify Action buttons
      expect(find.text('Print Preview...'), findsOneWidget);
      expect(find.text('Export & Save PDF'), findsOneWidget);

      // Verify header text input has sheet name default
      expect(find.text('Q1 Financials'), findsWidgets);
    });
  });
}
