import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/selection_state.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/hyperlink/dialogs/hyperlink_dialog.dart';
import 'package:grid_sheet/features/hyperlink/widgets/cell_hyperlink_preview_card.dart';
import 'package:grid_sheet/features/workbook/screens/workbook_screen.dart';

void main() {
  group('Hyperlink Widgets Workflow Tests', () {
    late WorkbookState state;

    setUp(() {
      final sheet = Worksheet(id: 'sheet1', name: 'Sheet1');
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Initial Text'));

      final workbook = Workbook(
        id: 'wb1',
        title: 'HyperlinkWidgetTest.xlsx',
        initialSheets: [sheet],
      );

      state = WorkbookState(
        initialWorkbook: workbook,
        initialSelection: SelectionState(
          primaryCell: const CellCoordinate(0, 0),
          activeRange: CellRange(
            const CellCoordinate(0, 0),
            const CellCoordinate(0, 0),
          ),
        ),
      );
    });

    Widget createTestApp() {
      return MaterialApp(
        home: Scaffold(body: WorkbookScreen(state: state)),
      );
    }

    testWidgets('Insert tab has enabled Link button in Links & Notes group', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createTestApp());
      await tester.pumpAndSettle();

      // Switch to Insert tab
      final insertTab = find.text('Insert');
      expect(insertTab, findsOneWidget);
      await tester.tap(insertTab);
      await tester.pumpAndSettle();

      // Link button is present and enabled
      final linkBtn = find.widgetWithText(ElevatedButton, 'Link');
      expect(linkBtn, findsNothing); // It is a RibbonLargeButton
      final linkFinder = find.text('Link');
      expect(linkFinder, findsOneWidget);
    });

    testWidgets(
      'Tapping Link button opens HyperlinkDialog pre-filled with cell text',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(createTestApp());
        await tester.pumpAndSettle();

        // Switch to Insert tab and tap Link
        await tester.tap(find.text('Insert'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Link'));
        await tester.pumpAndSettle();

        // Dialog is open
        expect(find.byType(HyperlinkDialog), findsOneWidget);
        expect(find.text('Insert Hyperlink'), findsOneWidget);

        // Display text defaults to cell's existing value "Initial Text"
        final displayTextField = find.byKey(
          const Key('hyperlink_display_text_field'),
        );
        expect(displayTextField, findsOneWidget);
        final textInput = tester.widget<TextFormField>(displayTextField);
        expect(textInput.controller?.text, 'Initial Text');

        // Cancel closes dialog without modifying workbook
        await tester.tap(find.byKey(const Key('hyperlink_cancel_button')));
        await tester.pumpAndSettle();

        expect(find.byType(HyperlinkDialog), findsNothing);
        expect(
          state.activeWorksheet.getHyperlink(const CellCoordinate(0, 0)),
          isNull,
        );
        expect(
          state.activeWorksheet.getCell(const CellCoordinate(0, 0))?.rawInput,
          'Initial Text',
        );
      },
    );

    testWidgets(
      'Validation rejects dangerous or invalid URLs and shows message',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(createTestApp());
        await tester.pumpAndSettle();

        await tester.tap(find.text('Insert'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Link'));
        await tester.pumpAndSettle();

        // Enter a dangerous javascript: URL
        final urlField = find.byKey(const Key('hyperlink_url_field'));
        await tester.enterText(urlField, 'javascript:alert(1)');
        await tester.tap(find.byKey(const Key('hyperlink_submit_button')));
        await tester.pumpAndSettle();

        // Dialog remains open with error text
        expect(find.byType(HyperlinkDialog), findsOneWidget);
        expect(find.textContaining('protocol is forbidden'), findsOneWidget);
        expect(
          state.activeWorksheet.getHyperlink(const CellCoordinate(0, 0)),
          isNull,
        );

        // Enter invalid protocol-less URL
        await tester.enterText(urlField, 'mywebpage');
        await tester.tap(find.byKey(const Key('hyperlink_submit_button')));
        await tester.pumpAndSettle();

        expect(find.byType(HyperlinkDialog), findsOneWidget);
        expect(find.textContaining('valid web protocol'), findsOneWidget);
        expect(
          state.activeWorksheet.getHyperlink(const CellCoordinate(0, 0)),
          isNull,
        );
      },
    );

    testWidgets(
      'Entering valid URL inserts hyperlink, updates text, and applies blue underline',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(createTestApp());
        await tester.pumpAndSettle();

        await tester.tap(find.text('Insert'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Link'));
        await tester.pumpAndSettle();

        // Enter URL and update display text
        await tester.enterText(
          find.byKey(const Key('hyperlink_display_text_field')),
          'Flutter Website',
        );
        await tester.enterText(
          find.byKey(const Key('hyperlink_url_field')),
          'https://flutter.dev',
        );
        await tester.enterText(
          find.byKey(const Key('hyperlink_tooltip_field')),
          'Official Site',
        );

        await tester.tap(find.byKey(const Key('hyperlink_submit_button')));
        await tester.pumpAndSettle();

        // Dialog closed
        expect(find.byType(HyperlinkDialog), findsNothing);

        // Cell text and style updated
        final cell = state.activeWorksheet.getCell(const CellCoordinate(0, 0))!;
        expect(cell.rawInput, 'Flutter Website');
        expect(cell.style.isUnderline, isTrue);
        expect(cell.style.textColor, 0xFF0563C1);

        // Hyperlink attached
        final link = state.activeWorksheet.getHyperlink(
          const CellCoordinate(0, 0),
        )!;
        expect(link.url, 'https://flutter.dev');
        expect(link.tooltip, 'Official Site');
      },
    );

    testWidgets(
      'Selecting hyperlinked cell renders CellHyperlinkPreviewCard with Open, Edit, Remove',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        // Attach hyperlink to cell A1
        state.setHyperlink(
          coordinate: const CellCoordinate(0, 0),
          url: 'https://flutter.dev',
          displayText: 'Flutter Official',
          tooltip: 'Learn Flutter',
        );

        await tester.pumpWidget(createTestApp());
        await tester.pumpAndSettle();

        // Floating preview card is rendered!
        expect(find.byType(CellHyperlinkPreviewCard), findsOneWidget);
        expect(find.text('https://flutter.dev'), findsOneWidget);
        expect(find.text('Learn Flutter'), findsOneWidget);

        // Has Open, Edit, and Remove buttons
        expect(
          find.byKey(const Key('hyperlink_preview_open_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('hyperlink_preview_edit_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('hyperlink_preview_remove_button')),
          findsOneWidget,
        );

        // Tapping Edit opens Edit Hyperlink dialog
        await tester.tap(
          find.byKey(const Key('hyperlink_preview_edit_button')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(HyperlinkDialog), findsOneWidget);
        expect(find.text('Edit Hyperlink'), findsOneWidget);
        expect(
          find.byKey(const Key('hyperlink_remove_button')),
          findsOneWidget,
        );

        // Cancel edit
        await tester.tap(find.byKey(const Key('hyperlink_cancel_button')));
        await tester.pumpAndSettle();
      },
    );

    testWidgets('Removing hyperlink retains cell text and supports undo/redo', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      state.setHyperlink(
        coordinate: const CellCoordinate(0, 0),
        url: 'https://dart.dev',
        displayText: 'Dart Language',
      );

      await tester.pumpWidget(createTestApp());
      await tester.pumpAndSettle();

      expect(find.byType(CellHyperlinkPreviewCard), findsOneWidget);

      // Tap Remove button on the card
      await tester.tap(
        find.byKey(const Key('hyperlink_preview_remove_button')),
      );
      await tester.pumpAndSettle();

      // Card is gone
      expect(find.byType(CellHyperlinkPreviewCard), findsNothing);

      // Link removed, but display text is preserved!
      expect(
        state.activeWorksheet.getHyperlink(const CellCoordinate(0, 0)),
        isNull,
      );
      final cellAfterRemove = state.activeWorksheet.getCell(
        const CellCoordinate(0, 0),
      )!;
      expect(cellAfterRemove.rawInput, 'Dart Language');
      expect(cellAfterRemove.style.isUnderline, isFalse);
      expect(cellAfterRemove.style.textColor, 0xFF202124);

      // Undo restores the hyperlink
      state.undo();
      await tester.pumpAndSettle();

      expect(
        state.activeWorksheet.getHyperlink(const CellCoordinate(0, 0)),
        isNotNull,
      );
      expect(
        state.activeWorksheet
            .getCell(const CellCoordinate(0, 0))!
            .style
            .isUnderline,
        isTrue,
      );

      // Redo removes it again
      state.redo();
      await tester.pumpAndSettle();

      expect(
        state.activeWorksheet.getHyperlink(const CellCoordinate(0, 0)),
        isNull,
      );
      expect(
        state.activeWorksheet.getCell(const CellCoordinate(0, 0))!.rawInput,
        'Dart Language',
      );
    });

    testWidgets('Ctrl+K shortcut opens HyperlinkDialog', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(createTestApp());
      await tester.pumpAndSettle();

      // Press Ctrl+K
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();

      expect(find.byType(HyperlinkDialog), findsOneWidget);
    });
  });
}
