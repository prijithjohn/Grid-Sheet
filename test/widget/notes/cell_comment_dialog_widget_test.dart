import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/notes/dialogs/cell_comment_dialog.dart';

void main() {
  testWidgets('creates a comment, rejects empty content, and edits it', (
    tester,
  ) async {
    final state = WorkbookState();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => CellCommentDialog.show(context, state: state),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Comment text cannot be empty.'), findsOneWidget);
    expect(state.getComment(const CellCoordinate(0, 0)), isNull);

    await tester.enterText(find.byType(TextField), 'Review this value');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      state.getComment(const CellCoordinate(0, 0))?.text,
      'Review this value',
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Comment'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Updated review');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      state.getComment(const CellCoordinate(0, 0))?.text,
      'Updated review',
    );
  });
}
