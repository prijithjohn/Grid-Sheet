import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/features/templates/dialogs/template_gallery_dialog.dart';
import 'package:grid_sheet/features/templates/models/spreadsheet_template.dart';

void main() {
  group('TemplateGalleryDialog Widget Tests', () {
    testWidgets('renders dialog and lists templates', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1000, 700));

      SpreadsheetTemplate? selected;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  TemplateGalleryDialog.show(
                    context,
                    onSelectTemplate: (t) => selected = t,
                  );
                },
                child: const Text('Open Dialog'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      expect(find.text('Spreadsheet Templates'), findsOneWidget);
      expect(find.text('Personal Budget'), findsOneWidget);
      expect(find.text('Business Budget'), findsOneWidget);

      // Search filtering
      await tester.enterText(find.byType(TextField), 'Invoice');
      await tester.pumpAndSettle();

      expect(find.text('Invoice & Billing'), findsOneWidget);
      expect(find.text('Personal Budget'), findsNothing);

      // Select template
      await tester.tap(find.text('Invoice & Billing'));
      await tester.pumpAndSettle();

      expect(selected, isNotNull);
      expect(selected!.id, 'invoice_billing');
    });
  });
}
