import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/validation/dialogs/data_validation_dialog.dart';

void main() {
  group('DataValidationDialog Widget Tests', () {
    late WorkbookState state;

    setUp(() {
      state = WorkbookState();
    });

    testWidgets('Renders dialog with Settings and Error Alert tabs', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => DataValidationDialog.show(context, state),
                child: const Text('Open Validation'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Validation'));
      await tester.pumpAndSettle();

      expect(find.text('Data Validation'), findsOneWidget);
      expect(find.text('Range: A1'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Error Alert'), findsOneWidget);
      expect(find.text('Apply Rule'), findsOneWidget);
      expect(find.text('Clear All'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
    });

    testWidgets('Applies dropdown list validation rule', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => DataValidationDialog.show(context, state),
                child: const Text('Open Validation'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Validation'));
      await tester.pumpAndSettle();

      // Enter custom options
      final textField = find.widgetWithText(TextField, 'High, Medium, Low');
      await tester.enterText(textField, 'Gold, Silver, Bronze');
      await tester.tap(find.text('Apply Rule'));
      await tester.pumpAndSettle();

      expect(find.byType(DataValidationDialog), findsNothing);
      final rule = state.getValidationRuleForCell(const CellCoordinate(0, 0));
      expect(rule, isNotNull);
      expect(rule!.type, DataValidationType.list);
      expect(rule.listItems, ['Gold', 'Silver', 'Bronze']);
    });

    testWidgets('Clear All removes existing validation rule', (tester) async {
      final range = CellRange(
        const CellCoordinate(0, 0),
        const CellCoordinate(0, 0),
      );
      state.setValidationRule(
        DataValidationRule(
          range: range,
          type: DataValidationType.list,
          value1: 'Active, Inactive',
        ),
      );
      expect(
        state.getValidationRuleForCell(const CellCoordinate(0, 0)),
        isNotNull,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => DataValidationDialog.show(context, state),
                child: const Text('Open Validation'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Validation'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Clear All'));
      await tester.pumpAndSettle();

      expect(
        state.getValidationRuleForCell(const CellCoordinate(0, 0)),
        isNull,
      );
    });

    testWidgets('Empty list source input displays validation warning', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => DataValidationDialog.show(context, state),
                child: const Text('Open Validation'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Validation'));
      await tester.pumpAndSettle();

      final textField = find.widgetWithText(TextField, 'High, Medium, Low');
      await tester.enterText(textField, '   ');
      await tester.tap(find.text('Apply Rule'));
      await tester.pumpAndSettle();

      expect(
        find.text('Please provide at least one list item.'),
        findsOneWidget,
      );
      expect(
        state.getValidationRuleForCell(const CellCoordinate(0, 0)),
        isNull,
      );
    });
  });
}
