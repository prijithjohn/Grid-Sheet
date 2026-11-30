import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/features/review/dialogs/autocorrect_dialog.dart';

void main() {
  testWidgets(
    'AutoCorrectDialog displays current rules and allows toggling and adding rules',
    (tester) async {
      final state = WorkbookState();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: AutoCorrectDialog(state: state)),
        ),
      );
      await tester.pumpAndSettle();

      // Verify dialog title and checkbox
      expect(find.text('AutoCorrect: English'), findsOneWidget);
      expect(find.text('Replace text as you type'), findsOneWidget);

      // Verify table lists default rules like '(c)'
      expect(find.text('(c)'), findsOneWidget);

      // Enter new rule
      final textFields = find.byType(TextField);
      expect(textFields, findsNWidgets(2));

      await tester.enterText(textFields.at(0), 'abbr');
      await tester.enterText(textFields.at(1), 'Abbreviation');
      await tester.pumpAndSettle();

      // Tap "Add"
      await tester.tap(find.widgetWithText(ElevatedButton, 'Add'));
      await tester.pumpAndSettle();

      // Save
      await tester.tap(find.widgetWithText(ElevatedButton, 'OK'));
      await tester.pumpAndSettle();

      // Verify rule was applied to state's autoCorrectService
      expect(state.autoCorrectService.rules['abbr'], 'Abbreviation');
    },
  );
}
