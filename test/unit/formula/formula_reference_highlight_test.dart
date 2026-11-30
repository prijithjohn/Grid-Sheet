import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('FormulaReferenceExtractor', () {
    test('extracts single cell reference', () {
      final refs = FormulaReferenceExtractor.extract('=A1 + 5');
      expect(refs.length, 1);
      expect(refs[0].text, 'A1');
      expect(refs[0].range.leftCol, 0);
      expect(refs[0].range.topRow, 0);
      expect(refs[0].color, FormulaReferenceExtractor.referenceColors[0]);
    });

    test('extracts multiple cell and range references with cycling colors', () {
      final refs = FormulaReferenceExtractor.extract('=SUM(A1:B5, C10, D1:E2)');
      expect(refs.length, 3);
      expect(refs[0].text, 'A1:B5');
      expect(refs[0].range.leftCol, 0);
      expect(refs[0].range.topRow, 0);
      expect(refs[0].range.rightCol, 1);
      expect(refs[0].range.bottomRow, 4);
      expect(refs[0].color, FormulaReferenceExtractor.referenceColors[0]);

      expect(refs[1].text, 'C10');
      expect(refs[1].range.leftCol, 2);
      expect(refs[1].range.topRow, 9);
      expect(refs[1].color, FormulaReferenceExtractor.referenceColors[1]);

      expect(refs[2].text, 'D1:E2');
      expect(refs[2].range.leftCol, 3);
      expect(refs[2].range.topRow, 0);
      expect(refs[2].range.rightCol, 4);
      expect(refs[2].range.bottomRow, 1);
      expect(refs[2].color, FormulaReferenceExtractor.referenceColors[2]);
    });

    test('handles absolute references with dollar signs', () {
      final refs = FormulaReferenceExtractor.extract('=\$A\$1 + \$B2:C\$5');
      expect(refs.length, 2);
      expect(refs[0].text, 'A1');
      expect(refs[0].range.leftCol, 0);
      expect(refs[0].range.topRow, 0);

      expect(refs[1].text, 'B2:C5');
      expect(refs[1].range.leftCol, 1);
      expect(refs[1].range.topRow, 1);
      expect(refs[1].range.rightCol, 2);
      expect(refs[1].range.bottomRow, 4);
    });

    test('handles lowercase references and functions', () {
      final refs = FormulaReferenceExtractor.extract('=sum(a1:b2, c3)');
      expect(refs.length, 2);
      expect(refs[0].text, 'A1:B2');
      expect(refs[1].text, 'C3');
    });

    test(
      'returns empty list for non-formulas or formulas without references',
      () {
        expect(FormulaReferenceExtractor.extract('Hello World'), isEmpty);
        expect(FormulaReferenceExtractor.extract(''), isEmpty);
        expect(FormulaReferenceExtractor.extract('=1+2*3'), isEmpty);
        expect(FormulaReferenceExtractor.extract('=PI()'), isEmpty);
      },
    );
  });

  group('WorkbookState activeFormulaReferences integration', () {
    test('updates activeFormulaReferences while editing a formula', () {
      final state = WorkbookState();

      expect(state.activeFormulaReferences, isEmpty);

      state.selectCell(const CellCoordinate(0, 0));
      state.startEditing(initialText: '=SUM(B1:B10, ');
      expect(state.activeFormulaReferences.length, 1);
      expect(state.activeFormulaReferences[0].text, 'B1:B10');

      state.updateEditingText('=SUM(B1:B10, C1:C5)');
      expect(state.activeFormulaReferences.length, 2);
      expect(state.activeFormulaReferences[1].text, 'C1:C5');

      state.commitEdit();
      expect(state.activeFormulaReferences, isEmpty);
    });

    test('clears activeFormulaReferences on cancelEdit', () {
      final state = WorkbookState();
      state.selectCell(const CellCoordinate(0, 0));
      state.startEditing(initialText: '=A1+B1');
      expect(state.activeFormulaReferences.length, 2);

      state.cancelEdit();
      expect(state.activeFormulaReferences, isEmpty);
    });
  });
}
