import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/data/persistence/recent_functions_service.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/formula_bar/widgets/formula_bar.dart';
import 'package:grid_sheet/features/formula/dialogs/function_assistant_dialog.dart';
import 'package:grid_sheet/features/workbook/widgets/ribbon_bar.dart';

void main() {
  testWidgets(
    'Formula ribbon searches supported functions and inserts an evaluated formula',
    (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = WorkbookState();
      state.editCellAt(const CellCoordinate(0, 0), '3');
      state.editCellAt(const CellCoordinate(1, 0), '4');
      state.selectCell(const CellCoordinate(2, 0));

      var serializedRecents = '[]';
      final recentFunctions = RecentFunctionsService(
        read: () async => serializedRecents,
        write: (contents) async => serializedRecents = contents,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RibbonBar(
              state: state,
              recentFunctionService: recentFunctions,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Formulas').first);
      await tester.pumpAndSettle();
      expect(find.text('Financial'), findsNothing);
      expect(find.byKey(const Key('function_category_text')), findsOneWidget);
      expect(
        find.byKey(const Key('function_category_statistical')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('function_category_text')));
      await tester.pumpAndSettle();
      expect(find.text('LEFT'), findsOneWidget);
      await tester.tap(find.text('LEFT'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('function_syntax')), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('function_category_logical')));
      await tester.pumpAndSettle();
      expect(find.text('IF'), findsOneWidget);
      await tester.tap(find.text('IF'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('function_syntax')), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Insert Function').first);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('function_search')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('function_search')),
        'conditional',
      );
      await tester.pumpAndSettle();
      expect(find.text('IF'), findsWidgets);
      await tester.enterText(find.byKey(const Key('function_search')), 'sum');
      await tester.pumpAndSettle();
      expect(find.text('SUM'), findsWidgets);
      expect(find.text('PRODUCT'), findsNothing);

      await tester.enterText(
        find.byKey(const Key('function_arguments')),
        'A1:A2',
      );
      await tester.pump();
      expect(find.text('Preview: =SUM(A1:A2)'), findsOneWidget);

      await tester.tap(find.byKey(const Key('insert_function_button')));
      await tester.pumpAndSettle();
      expect(state.isEditing, isTrue);
      expect(state.editingText, '=SUM(A1:A2)');

      state.commitEdit();
      expect(state.activeCellInput, '=SUM(A1:A2)');
      expect((state.activeCell!.computedValue as NumberCellValue).value, 7);
      expect(jsonDecode(serializedRecents), ['SUM']);
      expect(state.undo(), isTrue);
      expect(state.activeWorksheet.getCell(const CellCoordinate(2, 0)), isNull);
      expect(state.redo(), isTrue);
      expect(state.activeCellInput, '=SUM(A1:A2)');

      await tester.tap(find.byKey(const Key('recent_functions_menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('SUM').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('function_arguments')), findsOneWidget);
      await tester.tap(find.byKey(const Key('insert_function_button')));
      await tester.pumpAndSettle();
      expect(state.editingText, '=SUM()');
      expect(state.cursorOffset, state.editingText.length - 1);
      state.cancelEdit();
    },
  );

  testWidgets('AutoSum dropdown inserts the selected aggregation formula', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = WorkbookState();
    state.editCellAt(const CellCoordinate(0, 1), '10');
    state.editCellAt(const CellCoordinate(1, 1), '20');
    state.selectCell(const CellCoordinate(2, 1));
    final recentFunctions = RecentFunctionsService(
      read: () async => '[]',
      write: (_) async {},
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RibbonBar(state: state, recentFunctionService: recentFunctions),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Formulas').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('autosum_options')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('AVERAGE').last);
    await tester.pumpAndSettle();

    expect(state.editingText, '=AVERAGE(B1:B2)');
    state.commitEdit();
    expect((state.activeCell!.computedValue as NumberCellValue).value, 15);
    expect(recentFunctions.recentFunctions, ['AVERAGE']);
  });

  testWidgets('formula bar fx inserts into the editor and evaluates', (
    tester,
  ) async {
    final state = WorkbookState();
    state.editCellAt(const CellCoordinate(0, 0), '-5');
    state.selectCell(const CellCoordinate(0, 1));
    final recentFunctions = RecentFunctionsService(
      read: () async => '[]',
      write: (_) async {},
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FormulaBar(
            state: state,
            recentFunctionService: recentFunctions,
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('formula_bar_function_assistant')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('function_search')), 'ABS');
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('function_arguments')), 'A1');
    await tester.tap(find.byKey(const Key('insert_function_button')));
    await tester.pumpAndSettle();

    expect(state.isEditing, isTrue);
    expect(state.cursorOffset, state.editingText.length);
    final formulaField = tester.widget<TextField>(
      find.byKey(const Key('formula_bar_input')),
    );
    expect(formulaField.controller!.text, '=ABS(A1)');
    state.commitEdit();
    expect((state.activeCell!.computedValue as NumberCellValue).value, 5);
  });

  testWidgets(
    'fx inserts at the formula bar cursor without losing the buffer',
    (tester) async {
      final state = WorkbookState();
      state.startEditing(initialText: '=SUM()');
      state.updateCursorOffset(5);
      final recentFunctions = RecentFunctionsService(
        read: () async => '[]',
        write: (_) async {},
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FormulaBar(
              state: state,
              recentFunctionService: recentFunctions,
            ),
          ),
        ),
      );
      final initialField = tester.widget<TextField>(
        find.byKey(const Key('formula_bar_input')),
      );
      expect(initialField.controller!.selection.baseOffset, 5);

      await tester.tap(find.byKey(const Key('formula_bar_function_assistant')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('function_search')), 'ABS');
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('function_arguments')), '2');
      await tester.tap(find.byKey(const Key('insert_function_button')));
      await tester.pumpAndSettle();

      expect(state.editingText, '=SUM(ABS(2))');
      expect(state.cursorOffset, 11);
      final formulaField = tester.widget<TextField>(
        find.byKey(const Key('formula_bar_input')),
      );
      expect(formulaField.controller!.selection.baseOffset, 11);
    },
  );

  testWidgets('Insert Function remains usable at reduced viewport widths', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;

    final state = WorkbookState();
    final recentFunctions = RecentFunctionsService(
      read: () async => '[]',
      write: (_) async {},
    );

    for (final size in [const Size(520, 760), const Size(360, 640)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () => FunctionAssistantDialog.show(
                    context,
                    state: state,
                    recentFunctions: recentFunctions.recentFunctions,
                  ),
                  child: const Text('Open function dialog'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open function dialog'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('compact_function_content')), findsOneWidget);
      expect(find.byKey(const Key('function_search')), findsOneWidget);
      expect(find.byKey(const Key('function_category')), findsOneWidget);
      expect(find.byKey(const Key('function_results')), findsOneWidget);
      expect(find.byKey(const Key('insert_function_button')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('function_search')),
        'COUNTA',
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('function_arguments')));
      await tester.enterText(
        find.byKey(const Key('function_arguments')),
        'A1:A2',
      );
      await tester.pump();
      expect(find.text('Preview: =COUNTA(A1:A2)'), findsOneWidget);

      final footerRect = tester.getRect(
        find.byKey(const Key('insert_function_button')),
      );
      expect(footerRect.bottom, lessThanOrEqualTo(size.height));
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('Formula ribbon adapts without clipping across window widths', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    final state = WorkbookState();
    state.editCellAt(const CellCoordinate(0, 0), '5');
    state.editCellAt(const CellCoordinate(0, 1), '=A1*2');
    state.selectCell(const CellCoordinate(0, 1));
    final recentFunctions = RecentFunctionsService(
      read: () async => '[]',
      write: (_) async {},
    );

    for (final width in [1920.0, 1280.0, 950.0, 520.0, 360.0]) {
      tester.view.physicalSize = Size(width, 760);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RibbonBar(
              state: state,
              recentFunctionService: recentFunctions,
            ),
          ),
        ),
      );
      final formulasTab = find.text('Formulas').first;
      await tester.ensureVisible(formulasTab);
      await tester.tap(formulasTab);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull, reason: 'Width: $width');
      if (width >= 1600) {
        expect(find.text('Trace Precedents'), findsOneWidget);
        expect(find.text('Watch Window'), findsOneWidget);
        expect(find.byKey(const Key('formula_overflow_menu')), findsNothing);
      } else {
        expect(find.byKey(const Key('formula_overflow_menu')), findsOneWidget);
        if (width >= 1100) {
          expect(find.text('Name Manager'), findsOneWidget);
          expect(find.text('Error Checking'), findsOneWidget);
        } else {
          expect(find.text('Insert Function'), findsOneWidget);
          if (width >= 420) {
            expect(find.text('Show Formulas'), findsOneWidget);
          }
        }
      }

      if (width == 520) {
        await tester.tap(find.byKey(const Key('formula_overflow_menu')));
        await tester.pumpAndSettle();
        expect(find.text('Define Name...'), findsOneWidget);
        expect(find.text('Trace Precedents'), findsOneWidget);
        await tester.ensureVisible(find.text('Trace Precedents'));
        await tester.tap(find.text('Trace Precedents'));
        await tester.pumpAndSettle();
        expect(state.formulaTraceCoordinates, [const CellCoordinate(0, 0)]);
      }

      final homeTab = find.text('Home').first;
      await tester.ensureVisible(homeTab);
      await tester.tap(homeTab);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Home at width: $width');
    }
  });
}
