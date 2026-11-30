import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/features/grid/painters/grid_painter.dart';
import 'package:grid_sheet/features/grid/widgets/grid_viewport.dart';

void main() {
  testWidgets('View settings control grid rendering and worksheet headings', (
    tester,
  ) async {
    final state = WorkbookState();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 700,
            height: 500,
            child: GridViewport(state: state),
          ),
        ),
      ),
    );

    expect(find.text('A'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    state.updateViewOptions(gridlines: false);
    await tester.pump();

    final gridPainters = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .where((paint) => paint.painter is GridPainter);
    expect(gridPainters.single.painter, isA<GridPainter>());
    expect(
      (gridPainters.single.painter! as GridPainter).showGridlines,
      isFalse,
    );

    state.updateViewOptions(headings: false);
    await tester.pump();
    expect(find.text('A'), findsNothing);
    expect(find.text('1'), findsNothing);

    state.updateViewOptions(gridlines: true, headings: true);
    await tester.pump();
    expect(find.text('A'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
  });
}
