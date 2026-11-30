import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/formula/autocomplete/formula_autocomplete_dropdown.dart';
import 'package:grid_sheet/features/formula_bar/widgets/formula_bar.dart';
import 'package:grid_sheet/features/grid/widgets/grid_viewport.dart';

Widget buildTestApp(WorkbookState state) {
  return MaterialApp(
    home: Scaffold(
      body: Column(
        children: [
          FormulaBar(state: state),
          Expanded(child: GridViewport(state: state)),
        ],
      ),
    ),
  );
}

void main() {
  group(
    'FormulaBar AutoComplete Tests (Single Dropdown Below Active Cell)',
    () {
      testWidgets(
        'typing in formula bar shows single autocomplete dropdown below active cell only',
        (tester) async {
          final state = WorkbookState(
            initialWorkbook: Workbook.createDefault(),
          );

          await tester.pumpWidget(buildTestApp(state));
          await tester.pumpAndSettle();

          state.startEditing(initialText: '=');
          await tester.pumpAndSettle();

          final input = find.byKey(const Key('formula_bar_input'));
          await tester.enterText(input, '=su');
          await tester.pumpAndSettle();

          // Exactly ONE dropdown is visible (below the active cell, none near the formula bar)
          expect(find.byType(FormulaAutocompleteDropdown), findsOneWidget);
          expect(find.text('SUM'), findsWidgets);
          expect(find.textContaining('Description:'), findsOneWidget);
        },
      );

      testWidgets(
        'pressing Enter in formula bar accepts suggestion and updates editor',
        (tester) async {
          final state = WorkbookState(
            initialWorkbook: Workbook.createDefault(),
          );

          await tester.pumpWidget(buildTestApp(state));
          await tester.pumpAndSettle();

          state.startEditing(initialText: '=');
          await tester.pumpAndSettle();

          final input = find.byKey(const Key('formula_bar_input'));
          await tester.enterText(input, '=sum');
          await tester.pumpAndSettle();

          expect(find.byType(FormulaAutocompleteDropdown), findsOneWidget);

          // Press Enter while focusing formula bar input
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();

          expect(state.editingText, '=SUM()');
          expect(state.cursorOffset, 5);
          expect(find.byType(FormulaAutocompleteDropdown), findsNothing);
        },
      );

      testWidgets(
        'pressing Escape in formula bar closes autocomplete dropdown without closing editor',
        (tester) async {
          final state = WorkbookState(
            initialWorkbook: Workbook.createDefault(),
          );

          await tester.pumpWidget(buildTestApp(state));
          await tester.pumpAndSettle();

          state.startEditing(initialText: '=');
          await tester.pumpAndSettle();

          final input = find.byKey(const Key('formula_bar_input'));
          await tester.enterText(input, '=su');
          await tester.pumpAndSettle();

          expect(find.byType(FormulaAutocompleteDropdown), findsOneWidget);

          // Press Escape
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();

          expect(find.byType(FormulaAutocompleteDropdown), findsNothing);
          expect(state.isEditing, isTrue);
        },
      );
    },
  );
}
