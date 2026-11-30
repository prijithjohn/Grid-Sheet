import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/conditional_formatting/dialogs/conditional_format_dialog.dart';

void main() {
  group('ConditionalFormatDialog Widget Tests', () {
    late WorkbookState state;

    setUp(() {
      state = WorkbookState();
    });

    testWidgets('Renders Greater Than dialog with prompt and input fields', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => ConditionalFormatDialog.show(
                  context,
                  state: state,
                  type: ConditionalRuleType.greaterThan,
                ),
                child: const Text('Open CF'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open CF'));
      await tester.pumpAndSettle();

      expect(find.text('Greater Than'), findsOneWidget);
      expect(
        find.textContaining('Format cells in A1 that are GREATER THAN:'),
        findsOneWidget,
      );
      expect(find.text('OK'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
    });

    testWidgets('Applying rule creates ConditionalFormatRule on state', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => ConditionalFormatDialog.show(
                  context,
                  state: state,
                  type: ConditionalRuleType.greaterThan,
                ),
                child: const Text('Open CF'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open CF'));
      await tester.pumpAndSettle();

      final textField = find.byType(TextField);
      await tester.enterText(textField, '75');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(find.byType(ConditionalFormatDialog), findsNothing);
      expect(state.activeWorksheet.conditionalRules.length, 1);
      final rule = state.activeWorksheet.conditionalRules.first;
      expect(rule.type, ConditionalRuleType.greaterThan);
      expect(rule.value1, '75');
    });

    testWidgets('Cancelling dialog leaves state untouched', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => ConditionalFormatDialog.show(
                  context,
                  state: state,
                  type: ConditionalRuleType.lessThan,
                ),
                child: const Text('Open CF'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open CF'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(state.activeWorksheet.conditionalRules, isEmpty);
    });
  });
}
