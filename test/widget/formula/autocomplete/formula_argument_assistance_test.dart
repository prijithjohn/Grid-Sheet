import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/cell/cell_coordinate.dart';
import 'package:grid_sheet/domain/formula/function_metadata.dart';
import 'package:grid_sheet/domain/workbook/workbook_model.dart';
import 'package:grid_sheet/features/formula/autocomplete/formula_autocomplete.dart';
import 'package:grid_sheet/features/formula_bar/widgets/formula_bar.dart';
import 'package:grid_sheet/features/grid/widgets/grid_viewport.dart';

Widget buildFullTestApp(WorkbookState state) {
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
  group('FormulaArgumentHintCard Tests', () {
    testWidgets(
      'renders function name and argument list with highlighted active argument',
      (tester) async {
        final meta = FormulaFunctionCatalog.metadataFor('IF');
        final contextData = FormulaArgumentContext(
          metadata: meta,
          activeArgumentIndex: 1, // 'value_if_true'
          functionName: 'IF',
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: FormulaArgumentHintCard(contextData: contextData),
              ),
            ),
          ),
        );

        expect(find.byType(FormulaArgumentHintCard), findsOneWidget);
        expect(find.byType(RichText), findsWidgets);
        // Contains the description for the active argument (value_if_true)
        expect(find.textContaining('value_if_true'), findsWidgets);
      },
    );

    testWidgets(
      'typing =SUM( in formula bar shows argument assistance below active cell',
      (tester) async {
        final state = WorkbookState(initialWorkbook: Workbook.createDefault());

        await tester.pumpWidget(buildFullTestApp(state));
        await tester.pumpAndSettle();

        state.startEditing(initialText: '=');
        await tester.pumpAndSettle();

        final input = find.byKey(const Key('formula_bar_input'));
        await tester.enterText(input, '=SUM(');
        await tester.pumpAndSettle();

        expect(find.byType(FormulaArgumentHintCard), findsOneWidget);
        expect(find.textContaining('number1'), findsWidgets);
      },
    );

    testWidgets('typing =IF( in cell editor shows argument assistance', (
      tester,
    ) async {
      final state = WorkbookState(initialWorkbook: Workbook.createDefault());

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: GridViewport(state: state)),
        ),
      );
      await tester.pumpAndSettle();

      state.selectCell(const CellCoordinate(0, 0));
      await tester.pump();

      // Double-click cell to start editing
      await tester.tapAt(const Offset(60, 36));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(const Offset(60, 36));
      await tester.pumpAndSettle();

      final editor = find.byType(TextField);
      await tester.enterText(editor, '=IF(');
      await tester.pumpAndSettle();

      expect(find.byType(FormulaArgumentHintCard), findsOneWidget);
      expect(find.textContaining('logical_test'), findsWidgets);
    });

    testWidgets(
      'dynamic argument transition from number1 to number2 in formula bar',
      (tester) async {
        final state = WorkbookState(initialWorkbook: Workbook.createDefault());

        await tester.pumpWidget(buildFullTestApp(state));
        await tester.pumpAndSettle();

        state.startEditing(initialText: '=');
        await tester.pumpAndSettle();

        final input = find.byKey(const Key('formula_bar_input'));
        await tester.enterText(input, '=SUM(');
        await tester.pumpAndSettle();

        expect(find.byType(FormulaArgumentHintCard), findsOneWidget);
        expect(find.textContaining('number1'), findsWidgets);

        // Add argument and comma
        await tester.enterText(input, '=SUM(D2:D9,');
        await tester.pumpAndSettle();

        expect(find.byType(FormulaArgumentHintCard), findsOneWidget);
        expect(find.textContaining('number2'), findsWidgets);
      },
    );

    testWidgets(
      'dynamic argument transition through IF arguments in cell editor',
      (tester) async {
        final state = WorkbookState(initialWorkbook: Workbook.createDefault());

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: GridViewport(state: state)),
          ),
        );
        await tester.pumpAndSettle();

        state.selectCell(const CellCoordinate(0, 0));
        await tester.pump();

        // Double-click cell to start editing
        await tester.tapAt(const Offset(60, 36));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tapAt(const Offset(60, 36));
        await tester.pumpAndSettle();

        final editor = find.byType(TextField);

        // Arg 0: logical_test
        await tester.enterText(editor, '=IF(');
        await tester.pumpAndSettle();
        expect(find.textContaining('logical_test'), findsWidgets);

        // Arg 1: value_if_true
        await tester.enterText(editor, '=IF(A1>10,');
        await tester.pumpAndSettle();
        expect(find.textContaining('value_if_true'), findsWidgets);

        // Arg 2: value_if_false
        await tester.enterText(editor, '=IF(A1>10,"Pass",');
        await tester.pumpAndSettle();
        expect(find.textContaining('value_if_false'), findsWidgets);
      },
    );
  });
}
