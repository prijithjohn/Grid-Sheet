import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/formula_bar/widgets/formula_bar.dart';
import 'package:grid_sheet/features/workbook/screens/workbook_screen.dart';

void main() {
  testWidgets(
    'View Formula Bar toggle changes workbook layout and restores it',
    (tester) async {
      final state = WorkbookState(initialWorkbook: Workbook.createDefault());
      await tester.pumpWidget(MaterialApp(home: WorkbookScreen(state: state)));
      await tester.pumpAndSettle();

      expect(find.byType(FormulaBar), findsOneWidget);

      await tester.ensureVisible(find.text('View'));
      await tester.tap(find.text('View'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Formula Bar'));
      await tester.tap(find.text('Formula Bar'));
      await tester.pumpAndSettle();

      expect(find.byType(FormulaBar), findsNothing);
      expect(state.activeWorksheet.showFormulaBar, isFalse);

      state.updateViewOptions(formulaBar: true);
      await tester.pumpAndSettle();
      expect(find.byType(FormulaBar), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
