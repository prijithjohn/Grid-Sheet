import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/formula/autocomplete/formula_autocomplete_dropdown.dart';
import 'package:grid_sheet/features/formula/autocomplete/formula_autocomplete.dart';
import 'package:grid_sheet/features/grid/widgets/grid_viewport.dart';

void main() {
  group('In-Grid Formula AutoComplete Tests', () {
    Widget buildViewport(WorkbookState state) {
      return MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 800,
            height: 600,
            child: GridViewport(state: state),
          ),
        ),
      );
    }

    testWidgets('typing =su in cell editor displays autocomplete dropdown', (
      tester,
    ) async {
      final state = WorkbookState(initialWorkbook: Workbook.createDefault());

      await tester.pumpWidget(buildViewport(state));
      await tester.pumpAndSettle();

      state.selectCell(const CellCoordinate(0, 0));
      await tester.pump();

      // Double tap cell A1 to activate editor
      await tester.tapAt(const Offset(60, 36));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(const Offset(60, 36));
      await tester.pumpAndSettle();

      final editor = find.byType(TextField);
      expect(editor, findsOneWidget);

      await tester.enterText(editor, '=su');
      await tester.pumpAndSettle();

      expect(find.byType(FormulaAutocompleteDropdown), findsOneWidget);
    });

    testWidgets(
      'argument assistance stays visible during direct cell editing',
      (tester) async {
        final state = WorkbookState(initialWorkbook: Workbook.createDefault());
        await tester.pumpWidget(buildViewport(state));
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(60, 36));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tapAt(const Offset(60, 36));
        await tester.pumpAndSettle();

        final editor = find.byType(TextField);
        await tester.enterText(editor, '=SUM(');
        await tester.pumpAndSettle();

        expect(find.byType(FormulaArgumentHintCard), findsOneWidget);
        expect(
          state.autocompleteController.argumentContext?.activeArgumentIndex,
          0,
        );

        await tester.enterText(editor, '=SUM(D2:D9,');
        await tester.pumpAndSettle();

        expect(find.byType(FormulaArgumentHintCard), findsOneWidget);
        expect(
          state.autocompleteController.argumentContext?.activeArgumentIndex,
          1,
        );
        expect(find.textContaining('number2:'), findsOneWidget);

        await tester.enterText(editor, '=IF(A1>10,');
        await tester.pumpAndSettle();

        expect(find.byType(FormulaArgumentHintCard), findsOneWidget);
        expect(
          state.autocompleteController.argumentContext?.activeArgumentIndex,
          1,
        );
        expect(find.textContaining('value_if_true:'), findsOneWidget);

        // User's reported scenario: =sum(e2:e5) with closing parenthesis
        await tester.enterText(editor, '=sum(e2:e5)');
        await tester.pumpAndSettle();

        expect(find.byType(FormulaArgumentHintCard), findsOneWidget);
        expect(
          state.autocompleteController.argumentContext?.activeArgumentIndex,
          0,
        );
        expect(find.textContaining('number1'), findsWidgets);
      },
    );

    testWidgets(
      'pressing Enter accepts formula autocomplete suggestion in cell',
      (tester) async {
        final state = WorkbookState(initialWorkbook: Workbook.createDefault());

        await tester.pumpWidget(buildViewport(state));
        await tester.pumpAndSettle();

        state.selectCell(const CellCoordinate(0, 0));
        await tester.pump();

        await tester.tapAt(const Offset(60, 36));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tapAt(const Offset(60, 36));
        await tester.pumpAndSettle();

        final editor = find.byType(TextField);
        await tester.enterText(editor, '=sum');
        await tester.pumpAndSettle();

        expect(find.byType(FormulaAutocompleteDropdown), findsOneWidget);

        // Send Enter key to accept autocomplete suggestion
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();

        expect(state.editingText, '=SUM()');
        expect(state.cursorOffset, 5);
        expect(find.byType(FormulaAutocompleteDropdown), findsNothing);
      },
    );

    testWidgets(
      'pressing Escape closes autocomplete dropdown without closing editor',
      (tester) async {
        final state = WorkbookState(initialWorkbook: Workbook.createDefault());

        await tester.pumpWidget(buildViewport(state));
        await tester.pumpAndSettle();

        state.selectCell(const CellCoordinate(0, 0));
        await tester.pump();

        await tester.tapAt(const Offset(60, 36));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tapAt(const Offset(60, 36));
        await tester.pumpAndSettle();

        final editor = find.byType(TextField);
        await tester.enterText(editor, '=sum');
        await tester.pumpAndSettle();

        expect(find.byType(FormulaAutocompleteDropdown), findsOneWidget);

        // Press Escape - should close autocomplete dropdown, but stay editing
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        expect(find.byType(FormulaAutocompleteDropdown), findsNothing);
        expect(state.isEditing, isTrue);
      },
    );
  });
}
