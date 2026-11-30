import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/formula/autocomplete/formula_autocomplete_dropdown.dart';

void main() {
  testWidgets(
    'FormulaAutocompleteDropdown displays items and triggers onSelect',
    (tester) async {
      final suggestions = [
        FunctionRegistry.supportedMetadata.firstWhere((m) => m.name == 'SUM'),
        FunctionRegistry.supportedMetadata.firstWhere(
          (m) => m.name == 'AVERAGE',
        ),
      ];

      FormulaFunctionMetadata? selected;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 300,
                height: 240,
                child: FormulaAutocompleteDropdown(
                  suggestions: suggestions,
                  selectedIndex: 0,
                  onSelect: (meta) => selected = meta,
                ),
              ),
            ),
          ),
        ),
      );

      // Verify both function names are displayed (SUM in list and info panel, AVERAGE in list)
      expect(find.text('SUM'), findsWidgets);
      expect(find.text('AVERAGE'), findsOneWidget);

      // Verify syntax/description info panel is displayed for selected index 0 (SUM)
      expect(find.text(suggestions[0].syntax), findsWidgets);

      // Tap on AVERAGE (second item)
      await tester.tap(find.text('AVERAGE'));
      await tester.pump();

      expect(selected, isNotNull);
      expect(selected!.name, 'AVERAGE');
    },
  );
}
