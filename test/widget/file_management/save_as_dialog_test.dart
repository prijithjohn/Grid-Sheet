import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/features/file_management/file_management.dart';

void main() {
  group('SaveAsDialog Widget Tests', () {
    testWidgets(
      'Renders Save As dialog with filename input, format dropdown, and buttons',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () async {
                    await SaveAsDialog.show(
                      context,
                      initialFileName: 'FinancialReport.xlsx',
                      activeSheetName: 'Q1Summary',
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

        // Verify dialog header
        expect(find.byKey(const Key('save_as_dialog')), findsOneWidget);
        expect(find.text('Save As'), findsOneWidget);
        expect(
          find.text('Choose a file name and format to save your workbook.'),
          findsOneWidget,
        );

        // Verify initial filename populated
        final textField = tester.widget<TextField>(
          find.byKey(const Key('save_as_filename_input')),
        );
        expect(textField.controller?.text, equals('FinancialReport.xlsx'));

        // Verify format dropdown
        expect(
          find.byKey(const Key('save_as_format_dropdown')),
          findsOneWidget,
        );
        expect(find.text('Excel Workbook (*.xlsx)'), findsOneWidget);

        // Verify format info card
        expect(
          find.byKey(const Key('save_as_format_info_card')),
          findsOneWidget,
        );
        expect(find.textContaining('Microsoft Excel format'), findsOneWidget);

        // Verify buttons
        expect(find.byKey(const Key('save_as_cancel_button')), findsOneWidget);
        expect(find.byKey(const Key('save_as_save_button')), findsOneWidget);
      },
    );

    testWidgets(
      'Dropdown contains all four supported formats and switching synchronizes extension',
      (tester) async {
        SaveAsResult? result;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () async {
                    result = await SaveAsDialog.show(
                      context,
                      initialFileName: 'Budget2024.xlsx',
                      activeSheetName: 'Expenses',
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

        // Open format dropdown
        await tester.tap(find.byKey(const Key('save_as_format_dropdown')));
        await tester.pumpAndSettle();

        // Verify all 4 formats present
        expect(find.text('Grid Sheet Workbook (*.gsheet)'), findsWidgets);
        expect(find.text('Excel Workbook (*.xlsx)'), findsWidgets);
        expect(find.text('CSV UTF-8 (*.csv)'), findsWidgets);
        expect(find.text('Tab Delimited (*.tsv)'), findsWidgets);

        // Switch to CSV
        await tester.tap(find.byKey(const Key('save_as_format_item_csv')).last);
        await tester.pumpAndSettle();

        // Verify filename updated cleanly to .csv
        var textField = tester.widget<TextField>(
          find.byKey(const Key('save_as_filename_input')),
        );
        expect(textField.controller?.text, equals('Budget2024.csv'));
        expect(
          find.textContaining(
            'Exports the active sheet ("Expenses") as comma-separated values',
          ),
          findsOneWidget,
        );

        // Switch to GSHEET
        await tester.tap(find.byKey(const Key('save_as_format_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('save_as_format_item_gsheet')).last,
        );
        await tester.pumpAndSettle();

        textField = tester.widget<TextField>(
          find.byKey(const Key('save_as_filename_input')),
        );
        expect(textField.controller?.text, equals('Budget2024.gsheet'));
        expect(
          find.textContaining('native Grid Sheet metadata'),
          findsOneWidget,
        );

        // Switch to TSV
        await tester.tap(find.byKey(const Key('save_as_format_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('save_as_format_item_tsv')).last);
        await tester.pumpAndSettle();

        textField = tester.widget<TextField>(
          find.byKey(const Key('save_as_filename_input')),
        );
        expect(textField.controller?.text, equals('Budget2024.tsv'));
        expect(
          find.textContaining(
            'Exports the active sheet ("Expenses") as tab-delimited values',
          ),
          findsOneWidget,
        );

        // Tap Save and verify result
        await tester.tap(find.byKey(const Key('save_as_save_button')));
        await tester.pumpAndSettle();

        expect(result, isNotNull);
        expect(result?.fileName, equals('Budget2024.tsv'));
        expect(result?.format, equals(SaveAsFormat.tsv));
      },
    );

    testWidgets(
      'Live validation disables Save button on invalid characters and re-enables when fixed',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => SaveAsDialog.show(
                    context,
                    initialFileName: 'Report.xlsx',
                  ),
                  child: const Text('Open Dialog'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Dialog'));
        await tester.pumpAndSettle();

        // Initially valid
        ElevatedButton saveButton = tester.widget(
          find.byKey(const Key('save_as_save_button')),
        );
        expect(saveButton.onPressed, isNotNull);

        // Type forbidden character '/'
        await tester.enterText(
          find.byKey(const Key('save_as_filename_input')),
          'Report/2024.xlsx',
        );
        await tester.pumpAndSettle();

        // Error shown, save disabled
        expect(
          find.textContaining('cannot contain any of the following characters'),
          findsOneWidget,
        );
        saveButton = tester.widget(
          find.byKey(const Key('save_as_save_button')),
        );
        expect(saveButton.onPressed, isNull);

        // Clear text
        await tester.enterText(
          find.byKey(const Key('save_as_filename_input')),
          '   ',
        );
        await tester.pumpAndSettle();
        expect(find.text('File name cannot be empty.'), findsOneWidget);
        saveButton = tester.widget(
          find.byKey(const Key('save_as_save_button')),
        );
        expect(saveButton.onPressed, isNull);

        // Type reserved Windows device name
        await tester.enterText(
          find.byKey(const Key('save_as_filename_input')),
          'CON.xlsx',
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining('reserved system file name'),
          findsOneWidget,
        );
        saveButton = tester.widget(
          find.byKey(const Key('save_as_save_button')),
        );
        expect(saveButton.onPressed, isNull);

        // Fix with valid name containing spaces
        await tester.enterText(
          find.byKey(const Key('save_as_filename_input')),
          'Fiscal Year 2024 Audit',
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('cannot contain'), findsNothing);
        expect(find.text('File name cannot be empty.'), findsNothing);
        saveButton = tester.widget(
          find.byKey(const Key('save_as_save_button')),
        );
        expect(saveButton.onPressed, isNotNull);
      },
    );

    testWidgets('Canceling dialog via Cancel button returns null', (
      tester,
    ) async {
      SaveAsResult? result;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  result = await SaveAsDialog.show(
                    context,
                    initialFileName: 'Draft.xlsx',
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

      await tester.tap(find.byKey(const Key('save_as_cancel_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('save_as_dialog')), findsNothing);
      expect(result, isNull);
    });

    testWidgets(
      'Pressing Enter key on input submits dialog with synchronized extension',
      (tester) async {
        SaveAsResult? result;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () async {
                    result = await SaveAsDialog.show(
                      context,
                      initialFileName: 'RevenueForecast',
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

        // Submit by pressing Enter key on the text field
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('save_as_dialog')), findsNothing);
        expect(result, isNotNull);
        expect(result?.fileName, equals('RevenueForecast.xlsx'));
        expect(result?.format, equals(SaveAsFormat.xlsx));
      },
    );
  });
}
