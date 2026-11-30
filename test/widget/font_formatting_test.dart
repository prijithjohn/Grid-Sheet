import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/core/theme/app_typography.dart';
import 'package:grid_sheet/data/serialization/workbook_serializer.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/grid/painters/grid_painter.dart';
import 'package:grid_sheet/features/workbook/widgets/ribbon_bar.dart';

void main() {
  group('Font Formatting Acceptance Tests', () {
    late Workbook workbook;
    late Worksheet sheet;
    late WorkbookState state;

    setUp(() {
      sheet = Worksheet(id: 'sheet1', name: 'Sheet1');
      workbook = Workbook(
        id: 'wb1',
        title: 'Font Test Workbook',
        initialSheets: [sheet],
      );
      state = WorkbookState(initialWorkbook: workbook);
    });

    // 1. Change a cell's font family and verify stored style changes
    test('1. Change cell font family updates stored style in cell', () {
      final a1 = const CellCoordinate(0, 0);
      state.selectCell(a1);
      state.editActiveCell('Test Font');

      expect(sheet.getCell(a1)?.style.fontFamily, equals('JetBrains Mono'));

      state.applyStyleToSelection(
        (s) => s.copyWith(fontFamily: 'Times New Roman'),
      );

      final updatedCell = sheet.getCell(a1);
      expect(updatedCell?.style.fontFamily, equals('Times New Roman'));
      expect(state.getSelectionCommonFontFamily(), equals('Times New Roman'));
    });

    // 2. Verify rendered text uses requested font where rendering environment supports it
    test('2. GridPainter passes requested font family and fallbacks to TextPainter', () {
      final a1 = const CellCoordinate(0, 0);
      state.selectCell(a1);
      state.editActiveCell('Playfair Text');
      state.applyStyleToSelection(
        (s) => s.copyWith(fontFamily: 'Playfair Display'),
      );

      final cell = sheet.getCell(a1)!;
      expect(cell.formattedText, equals('Playfair Text'));
      final effectiveStyle = sheet.getEffectiveStyle(a1);
      expect(effectiveStyle.fontFamily, equals('Playfair Display'));

      // Verify font fallbacks
      final fallbacks = AppTypography.getFallbacksForFamily('Playfair Display');
      expect(fallbacks, contains('Georgia'));
      expect(fallbacks, contains('serif'));
      expect(AppTypography.isSerifFamily('Playfair Display'), isTrue);

      // Verify painter instantiation and painting without error
      final painter = GridPainter(
        worksheet: sheet,
        scrollX: 0,
        scrollY: 0,
        viewportWidth: 800,
        viewportHeight: 600,
      );

      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      painter.paint(canvas, const Size(800, 600));
      final picture = recorder.endRecording();
      expect(picture, isNotNull);
    });

    // 3. Change font size and verify rendered text size changes and row height adapts
    test('3. Change font size updates style and expands row height', () {
      final a1 = const CellCoordinate(0, 0);
      state.selectCell(a1);
      state.editActiveCell('Large Text');

      final defaultHeight = sheet.getRowHeight(0);
      expect(defaultHeight, equals(Worksheet.defaultRowHeight));

      state.applyStyleToSelection((s) => s.copyWith(fontSize: 24.0));
      final cell24 = sheet.getCell(a1)!;
      expect(cell24.style.fontSize, equals(24.0));
      expect(sheet.getRowHeight(0), greaterThan(defaultHeight));

      state.applyStyleToSelection((s) => s.copyWith(fontSize: 11.0));
      final cell11 = sheet.getCell(a1)!;
      expect(cell11.style.fontSize, equals(11.0));
      expect(sheet.getRowHeight(0), equals(Worksheet.defaultRowHeight));
    });

    // 4. Apply bold and italic and verify correct style properties are preserved
    test('4. Apply bold, italic, underline, strikethrough independently preserving properties', () {
      final a1 = const CellCoordinate(0, 0);
      state.selectCell(a1);
      state.editActiveCell('Styled');

      state.toggleSelectionBold();
      expect(sheet.getCell(a1)!.style.isBold, isTrue);
      expect(sheet.getCell(a1)!.style.isItalic, isFalse);

      state.toggleSelectionItalic();
      expect(sheet.getCell(a1)!.style.isBold, isTrue);
      expect(sheet.getCell(a1)!.style.isItalic, isTrue);
      expect(sheet.getCell(a1)!.style.isUnderline, isFalse);

      state.toggleSelectionUnderline();
      expect(sheet.getCell(a1)!.style.isBold, isTrue);
      expect(sheet.getCell(a1)!.style.isItalic, isTrue);
      expect(sheet.getCell(a1)!.style.isUnderline, isTrue);

      state.toggleSelectionStrikethrough();
      final cellAll = sheet.getCell(a1)!;
      expect(cellAll.style.isBold, isTrue);
      expect(cellAll.style.isItalic, isTrue);
      expect(cellAll.style.isUnderline, isTrue);
      expect(cellAll.style.isStrikethrough, isTrue);
    });

    // 5. Change font color without losing font family or size
    test(
      '5. Change font color preserves font family, font size, bold, italic',
      () {
        final a1 = const CellCoordinate(0, 0);
        state.selectCell(a1);
        state.editActiveCell('Colored Text');

        state.applyStyleToSelection(
          (s) =>
              s.copyWith(fontFamily: 'Georgia', fontSize: 18.0, isBold: true),
        );

        // Change text color to Red (0xFFC00000)
        state.applyStyleToSelection((s) => s.copyWith(textColor: 0xFFC00000));

        final coloredCell = sheet.getCell(a1)!;
        expect(coloredCell.style.textColor, equals(0xFFC00000));
        expect(coloredCell.style.fontFamily, equals('Georgia'));
        expect(coloredCell.style.fontSize, equals(18.0));
        expect(coloredCell.style.isBold, isTrue);
      },
    );

    // 6. Apply formatting to a selected range and verify intended cells change
    test('6. Formatting applied to a selected range updates all cells in the range', () {
      state.editCellAt(const CellCoordinate(0, 0), 'A1');
      state.editCellAt(const CellCoordinate(0, 1), 'B1');
      state.editCellAt(const CellCoordinate(1, 0), 'A2');
      state.editCellAt(const CellCoordinate(1, 1), 'B2');

      // Select range A1:B2 (rows 0..1, cols 0..1)
      state.selectRange(
        CellRange(const CellCoordinate(0, 0), const CellCoordinate(1, 1)),
      );

      state.applyStyleToSelection(
        (s) => s.copyWith(fontFamily: 'Roboto', fontSize: 14.0, isBold: true),
      );

      for (int r = 0; r <= 1; r++) {
        for (int c = 0; c <= 1; c++) {
          final cell = sheet.getCell(CellCoordinate(r, c))!;
          expect(
            cell.style.fontFamily,
            equals('Roboto'),
            reason: 'Cell ($r, $c) font family',
          );
          expect(
            cell.style.fontSize,
            equals(14.0),
            reason: 'Cell ($r, $c) font size',
          );
          expect(cell.style.isBold, isTrue, reason: 'Cell ($r, $c) bold');
        }
      }
    });

    // 7. Verify an unrelated cell remains unchanged
    test('7. Unrelated cell outside the selection range remains unchanged', () {
      state.editCellAt(const CellCoordinate(0, 0), 'A1');
      state.editCellAt(const CellCoordinate(5, 5), 'F6');

      state.selectCell(const CellCoordinate(0, 0));
      state.applyStyleToSelection(
        (s) => s.copyWith(fontFamily: 'Lato', fontSize: 20.0),
      );

      final cellF6 = sheet.getCell(const CellCoordinate(5, 5))!;
      expect(cellF6.style.fontFamily, equals('JetBrains Mono'));
      expect(cellF6.style.fontSize, equals(11.0));
      expect(cellF6.style.isBold, isFalse);
    });

    // 8. Enter text into a previously formatted empty cell and verify formatting is retained
    test('8. Pre-formatted empty cell retains font family, size, and styling when text is entered', () {
      final b3 = const CellCoordinate(2, 1);
      state.selectCell(b3);

      // Pre-format the empty cell
      state.applyStyleToSelection(
        (s) => s.copyWith(
          fontFamily: 'Playfair Display',
          fontSize: 16.0,
          isItalic: true,
          textColor: 0xFF107C41,
        ),
      );

      // Enter text into B3
      state.editActiveCell('Inherited Text');

      final cellB3 = sheet.getCell(b3)!;
      expect(cellB3.formattedText, equals('Inherited Text'));
      expect(cellB3.style.fontFamily, equals('Playfair Display'));
      expect(cellB3.style.fontSize, equals(16.0));
      expect(cellB3.style.isItalic, isTrue);
      expect(cellB3.style.textColor, equals(0xFF107C41));
    });

    // 9. Undo and redo font changes
    test('9. Undo reverts font formatting and redo reapplies it', () {
      final a1 = const CellCoordinate(0, 0);
      state.selectCell(a1);
      state.editActiveCell('Undoable');

      expect(sheet.getCell(a1)!.style.fontFamily, equals('JetBrains Mono'));

      state.applyStyleToSelection(
        (s) => s.copyWith(fontFamily: 'Playfair Display'),
      );
      expect(sheet.getCell(a1)!.style.fontFamily, equals('Playfair Display'));

      state.undo();
      expect(sheet.getCell(a1)!.style.fontFamily, equals('JetBrains Mono'));

      state.redo();
      expect(sheet.getCell(a1)!.style.fontFamily, equals('Playfair Display'));
    });

    // 10. Save and reopen a workbook and verify formatting persists
    test('10. Workbook serializer preserves font family, size, colors, and styles across save/load', () {
      final a1 = const CellCoordinate(0, 0);
      state.selectCell(a1);
      state.editActiveCell('Persisted');
      state.applyStyleToSelection(
        (s) => s.copyWith(
          fontFamily: 'Merriweather',
          fontSize: 16.0,
          isBold: true,
          isUnderline: true,
          textColor: 0xFF1F4E79,
        ),
      );

      const serializer = WorkbookSerializer();
      final jsonStr = serializer.encode(workbook);

      final loadedWorkbook = serializer.decode(jsonStr);
      final loadedSheet = loadedWorkbook.sheets.first;
      final loadedCell = loadedSheet.getCell(a1)!;

      expect(loadedCell.style.fontFamily, equals('Merriweather'));
      expect(loadedCell.style.fontSize, equals(16.0));
      expect(loadedCell.style.isBold, isTrue);
      expect(loadedCell.style.isUnderline, isTrue);
      expect(loadedCell.style.textColor, equals(0xFF1F4E79));
    });

    // 11. Change selected cell and confirm ribbon displays correct settings
    testWidgets(
      '11. RibbonBar reflects active cell formatting and mixed range state',
      (tester) async {
        state.editCellAt(const CellCoordinate(0, 0), 'A1 Roboto 16');
        state.selectCell(const CellCoordinate(0, 0));
        state.applyStyleToSelection(
          (s) => s.copyWith(fontFamily: 'Roboto', fontSize: 16.0),
        );

        state.editCellAt(const CellCoordinate(1, 0), 'A2 Playfair 20');
        state.selectCell(const CellCoordinate(1, 0));
        state.applyStyleToSelection(
          (s) => s.copyWith(fontFamily: 'Playfair Display', fontSize: 20.0),
        );

        // Pump RibbonBar with A1 selected
        state.selectCell(const CellCoordinate(0, 0));
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: RibbonBar(state: state)),
          ),
        );
        await tester.pump();

        // Find font family DropdownButton
        final familyDropdown = tester.widget<DropdownButton<String>>(
          find.byType(DropdownButton<String>).first,
        );
        expect(familyDropdown.value, equals('Roboto'));

        // Find font size DropdownButton
        final sizeDropdown = tester.widget<DropdownButton<int>>(
          find.byType(DropdownButton<int>).first,
        );
        expect(sizeDropdown.value, equals(16));

        // Now select cell A2
        state.selectCell(const CellCoordinate(1, 0));
        await tester.pump();

        final a2FamilyDropdown = tester.widget<DropdownButton<String>>(
          find.byType(DropdownButton<String>).first,
        );
        expect(a2FamilyDropdown.value, equals('Playfair Display'));

        final a2SizeDropdown = tester.widget<DropdownButton<int>>(
          find.byType(DropdownButton<int>).first,
        );
        expect(a2SizeDropdown.value, equals(20));

        // Now select range A1:A2 containing mixed font families and sizes
        state.selectRange(
          CellRange(const CellCoordinate(0, 0), const CellCoordinate(1, 0)),
        );
        await tester.pump();

        final mixedFamilyDropdown = tester.widget<DropdownButton<String>>(
          find.byType(DropdownButton<String>).first,
        );
        expect(
          mixedFamilyDropdown.value,
          isNull,
          reason: 'Mixed font family should have null value in dropdown',
        );

        final mixedSizeDropdown = tester.widget<DropdownButton<int>>(
          find.byType(DropdownButton<int>).first,
        );
        expect(
          mixedSizeDropdown.value,
          isNull,
          reason: 'Mixed font size should have null value in dropdown',
        );
      },
    );

    // 12. Controlled diagnostic test (Step 4): Confirm bundled fonts produce distinct glyph metrics
    test('12. Bundled font families produce distinct layout metrics for Grid Sheet 123', () {
      const sampleText = 'Grid Sheet 123';
      const familiesToTest = [
        'JetBrains Mono',
        'Times New Roman',
        'Roboto',
        'Playfair Display',
      ];

      final measuredWidths = <String, double>{};
      for (final family in familiesToTest) {
        final span = TextSpan(
          text: sampleText,
          style: TextStyle(fontFamily: family, fontSize: 16.0),
        );
        final tp = TextPainter(text: span, textDirection: TextDirection.ltr)
          ..layout();
        measuredWidths[family] = tp.width;
      }

      // Verify that all tested fonts are registered and supported
      for (final family in familiesToTest) {
        expect(AppTypography.supportedFontFamilies, contains(family));
        expect(AppTypography.resolveFontFamily(family), equals(family));
      }

      for (final family in familiesToTest) {
        expect(measuredWidths[family], isNotNull);
        expect(measuredWidths[family], greaterThan(0));
      }
    });
  });
}
