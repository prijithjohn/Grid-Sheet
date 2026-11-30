import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/notes/dialogs/cell_note_dialog.dart';

void main() {
  group('CellNoteDialog Widget Tests', () {
    late WorkbookState state;

    setUp(() {
      state = WorkbookState();
    });

    testWidgets('Renders empty dialog for cell without note', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => CellNoteDialog.show(context, state),
                child: const Text('Open Dialog'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      expect(find.text('New Note'), findsOneWidget);
      expect(find.text('Cell: A1'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Save Note'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
    });

    testWidgets('Cancelling dialog does not change state', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => CellNoteDialog.show(context, state),
                child: const Text('Open Dialog'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Unsaved draft');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(state.getNote(const CellCoordinate(0, 0)), isNull);
    });

    testWidgets('Saving note updates state and closes dialog', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => CellNoteDialog.show(context, state),
                child: const Text('Open Dialog'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Important memo');
      await tester.tap(find.text('Save Note'));
      await tester.pumpAndSettle();

      expect(find.byType(CellNoteDialog), findsNothing);
      expect(state.getNote(const CellCoordinate(0, 0))?.text, 'Important memo');
    });

    testWidgets('Empty text shows warning message and does not save', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => CellNoteDialog.show(context, state),
                child: const Text('Open Dialog'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '   ');
      await tester.tap(find.text('Save Note'));
      await tester.pumpAndSettle();

      expect(find.text('Note text cannot be empty.'), findsOneWidget);
      expect(state.getNote(const CellCoordinate(0, 0)), isNull);
    });

    testWidgets('Editing existing note and deleting it works', (tester) async {
      final coord = const CellCoordinate(0, 0);
      state.setNote(coordinate: coord, text: 'Initial Note');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => CellNoteDialog.show(context, state),
                child: const Text('Open Dialog'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      expect(find.text('Initial Note'), findsOneWidget);
      expect(find.text('Delete Note'), findsOneWidget);

      await tester.tap(find.text('Delete Note'));
      await tester.pumpAndSettle();

      expect(state.getNote(coord), isNull);
    });
  });
}
