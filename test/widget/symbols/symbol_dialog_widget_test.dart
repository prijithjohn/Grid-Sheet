import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/symbols/dialogs/symbol_dialog.dart';
import 'package:grid_sheet/features/workbook/widgets/ribbon_bar.dart';

Widget createTestApp(Widget child) {
  return MaterialApp(home: Scaffold(body: child));
}

void main() {
  group('Symbol Dialog & Ribbon Widget Tests', () {
    late WorkbookState state;

    setUp(() {
      state = WorkbookState();
    });

    tearDown(() {
      state.dispose();
    });

    testWidgets('Ribbon Insert tab displays enabled Symbol button', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createTestApp(RibbonBar(state: state)));
      await tester.pumpAndSettle();

      // Switch to Insert tab
      final insertTab = find.text('Insert');
      expect(insertTab, findsOneWidget);
      await tester.tap(insertTab);
      await tester.pumpAndSettle();

      // Verify Symbol button is visible and enabled
      final symbolButton = find.widgetWithText(InkWell, 'Symbol');
      expect(symbolButton, findsOneWidget);

      final iconFinder = find.byIcon(Icons.emoji_symbols);
      expect(iconFinder, findsOneWidget);
    });

    testWidgets('Tapping Symbol button in Ribbon opens SymbolDialog', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createTestApp(RibbonBar(state: state)));
      await tester.pumpAndSettle();

      // Switch to Insert tab
      await tester.tap(find.text('Insert'));
      await tester.pumpAndSettle();

      // Tap Symbol button
      final symbolFinder = find.widgetWithText(InkWell, 'Symbol');
      await tester.ensureVisible(symbolFinder);
      await tester.tap(symbolFinder);
      await tester.pumpAndSettle();

      // Verify dialog is open
      expect(find.byType(SymbolDialog), findsOneWidget);
      expect(find.text('Insert Symbol'), findsOneWidget);
      expect(find.text('Cell: A1'), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Insert'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
    });

    testWidgets('SymbolDialog category filtering updates visible symbols', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestApp(
          SymbolDialog(
            state: state,
            targetCoordinate: const CellCoordinate(0, 0),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Initially on 'All' category
      expect(find.text('All'), findsOneWidget);

      // Change category to 'Currency'
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Currency').last);
      await tester.pumpAndSettle();

      // Currency symbols should be visible
      expect(find.text('₹'), findsWidgets);
      expect(find.text(r'$'), findsWidgets);
      expect(find.text('€'), findsWidgets);
    });

    testWidgets('SymbolDialog search field filters symbols in real-time', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestApp(
          SymbolDialog(
            state: state,
            targetCoordinate: const CellCoordinate(0, 0),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Search for 'Rupee'
      await tester.enterText(find.byType(TextField), 'Rupee');
      await tester.pumpAndSettle();

      expect(find.text('₹'), findsWidgets);
      expect(find.text('Indian Rupee'), findsOneWidget);

      // Search for non-existent
      await tester.enterText(find.byType(TextField), 'xyzunknown999');
      await tester.pumpAndSettle();

      expect(find.text('No symbols match "xyzunknown999"'), findsOneWidget);
    });

    testWidgets('Canceling SymbolDialog does not modify cell', (tester) async {
      const coord = CellCoordinate(0, 0);
      state.selectCell(coord);

      await tester.pumpWidget(
        createTestApp(SymbolDialog(state: state, targetCoordinate: coord)),
      );
      await tester.pumpAndSettle();

      // Tap Cancel button
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.byType(SymbolDialog), findsNothing);
      expect(state.activeWorksheet.getCell(coord), isNull);
    });

    testWidgets('Selecting a symbol and tapping Insert adds it to the cell', (
      tester,
    ) async {
      const coord = CellCoordinate(0, 0);
      state.selectCell(coord);

      await tester.pumpWidget(
        createTestApp(SymbolDialog(state: state, targetCoordinate: coord)),
      );
      await tester.pumpAndSettle();

      // Select '₹' symbol tile
      final rupeeFinder = find.widgetWithText(InkWell, '₹').first;
      await tester.tap(rupeeFinder);
      await tester.pumpAndSettle();

      // Preview footer should show details
      expect(find.text('Indian Rupee'), findsOneWidget);
      expect(find.text('Currency • U+20B9'), findsOneWidget);

      // Tap Insert
      await tester.tap(find.text('Insert'));
      await tester.pumpAndSettle();

      expect(find.byType(SymbolDialog), findsNothing);
      expect(state.activeCellInput, equals('₹'));
    });

    testWidgets('Double tapping a symbol tile inserts it immediately', (
      tester,
    ) async {
      const coord = CellCoordinate(1, 1);
      state.selectCell(coord);
      state.editCellAt(coord, 'Score: ');

      await tester.pumpWidget(
        createTestApp(SymbolDialog(state: state, targetCoordinate: coord)),
      );
      await tester.pumpAndSettle();

      // Search for 'Check'
      await tester.enterText(find.byType(TextField), 'Check');
      await tester.pumpAndSettle();

      final checkFinder = find.widgetWithText(InkWell, '✓').first;
      // Double tap check mark
      await tester.tap(checkFinder);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(checkFinder);
      await tester.pumpAndSettle();

      expect(find.byType(SymbolDialog), findsNothing);
      expect(state.activeCellInput, equals('Score: ✓'));
    });
  });
}
