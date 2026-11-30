import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/state.dart';
import 'package:grid_sheet/features/formula/dialogs/defined_names_dialog.dart';

void main() {
  testWidgets('Define Name saves a range and Use in Formula inserts it', (
    tester,
  ) async {
    final state = WorkbookState();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              key: const Key('open_defined_names'),
              onPressed: () => DefinedNamesDialog.show(
                context,
                state: state,
                openNewName: true,
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('open_defined_names')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('defined_name_name_input')),
      'TaxValue',
    );
    await tester.enterText(
      find.byKey(const Key('defined_name_reference_input')),
      'A1:A3',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(state.workbook.getDefinedName('TaxValue')?.range.a1, 'A1:A3');
    expect(find.text('TaxValue'), findsOneWidget);

    await tester.tap(find.byTooltip('Use in Formula'));
    await tester.pumpAndSettle();

    expect(state.editingText, '=TaxValue');
    expect(find.text('Name Manager'), findsNothing);
  });
}
