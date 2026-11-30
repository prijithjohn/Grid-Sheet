import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/core/keyboard/custom_shortcuts_manager.dart';
import 'package:grid_sheet/features/shortcuts/dialogs/keyboard_shortcuts_dialog.dart';

void main() {
  group('Feature 14: KeyboardShortcutsDialog Widget Tests', () {
    late CustomShortcutsManager manager;

    setUp(() {
      manager = CustomShortcutsManager();
    });

    testWidgets('renders dialog, searches, and filters categories', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: KeyboardShortcutsDialog(manager: manager)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Keyboard Shortcuts'), findsOneWidget);
      expect(find.text('COMMAND'), findsOneWidget);
      expect(find.text('KEYBINDING'), findsOneWidget);
      expect(find.text('Paste Special'), findsOneWidget);

      // Search for "Flash"
      await tester.enterText(find.byType(TextField), 'Flash');
      await tester.pumpAndSettle();

      expect(find.text('Flash Fill'), findsOneWidget);
      expect(find.text('Paste Special'), findsNothing);

      // Clear search
      await tester.enterText(find.byType(TextField), '');
      await tester.pumpAndSettle();

      // Filter by category "Formatting"
      await tester.tap(find.widgetWithText(ChoiceChip, 'Formatting'));
      await tester.pumpAndSettle();

      expect(find.text('Toggle Bold'), findsOneWidget);
      expect(find.text('Toggle Italic'), findsOneWidget);
      expect(find.text('Paste Special'), findsNothing);

      // Reset All button
      await tester.tap(find.text('Reset All'));
      await tester.pumpAndSettle();
    });
  });
}
