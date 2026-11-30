import 'package:flutter_test/flutter_test.dart';

import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/data/import_export/xlsx_service.dart';
import 'package:grid_sheet/data/serialization/workbook_serializer.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('SymbolCatalog & SpreadsheetSymbol Tests', () {
    test('Catalog contains all required categories and symbols', () {
      expect(SymbolCatalog.categories, contains(SymbolCatalog.categoryAll));
      expect(
        SymbolCatalog.categories,
        contains(SymbolCatalog.categoryCurrency),
      );
      expect(
        SymbolCatalog.categories,
        contains(SymbolCatalog.categoryMathematical),
      );
      expect(SymbolCatalog.categories, contains(SymbolCatalog.categoryArrows));
      expect(SymbolCatalog.categories, contains(SymbolCatalog.categoryCommon));
      expect(SymbolCatalog.categories, contains(SymbolCatalog.categoryGreek));

      // Verify specific required characters
      final chars = SymbolCatalog.allSymbols.map((s) => s.char).toSet();

      // Currency: ₹, $, €, £, ¥, ₩, ₽
      expect(chars, containsAll(['₹', r'$', '€', '£', '¥', '₩', '₽']));

      // Mathematical: ±, ×, ÷, ≠, ≤, ≥, √, ∞, ≈, ∑, π, °, %
      expect(
        chars,
        containsAll([
          '±',
          '×',
          '÷',
          '≠',
          '≤',
          '≥',
          '√',
          '∞',
          '≈',
          '∑',
          'π',
          '°',
          '%',
        ]),
      );

      // Arrows: ←, →, ↑, ↓, ↔, ⇒, ⇐
      expect(chars, containsAll(['←', '→', '↑', '↓', '↔', '⇒', '⇐']));

      // Common: ©, ®, ™, •, ✓, ✗, ★, ☆, ♥
      expect(chars, containsAll(['©', '®', '™', '•', '✓', '✗', '★', '☆', '♥']));

      // Greek letters: α, β, γ, δ, θ, λ, μ, π, σ, Ω
      expect(
        chars,
        containsAll(['α', 'β', 'γ', 'δ', 'θ', 'λ', 'μ', 'π', 'σ', 'Ω']),
      );
    });

    test('Filter by category returns only symbols in that category', () {
      final currencyOnly = SymbolCatalog.filter(
        category: SymbolCatalog.categoryCurrency,
      );
      expect(currencyOnly.isNotEmpty, isTrue);
      for (final s in currencyOnly) {
        expect(s.category, equals(SymbolCatalog.categoryCurrency));
      }

      final greekOnly = SymbolCatalog.filter(
        category: SymbolCatalog.categoryGreek,
      );
      expect(greekOnly.isNotEmpty, isTrue);
      for (final s in greekOnly) {
        expect(s.category, equals(SymbolCatalog.categoryGreek));
      }
    });

    test('Filter by query searches char, name, category, and keywords', () {
      // By char
      final byChar = SymbolCatalog.filter(query: '₹');
      expect(byChar.map((s) => s.char), contains('₹'));

      // By name
      final byName = SymbolCatalog.filter(query: 'Rupee');
      expect(byName.map((s) => s.char), contains('₹'));

      // By keyword
      final byKeyword = SymbolCatalog.filter(query: 'inr');
      expect(byKeyword.map((s) => s.char), contains('₹'));

      // By unicode hex
      final byHex = SymbolCatalog.filter(query: '20B9');
      expect(byHex.map((s) => s.char), contains('₹'));

      // Unmatched query returns empty
      final none = SymbolCatalog.filter(query: 'xyznonexistent123');
      expect(none, isEmpty);
    });

    test('SpreadsheetSymbol properties and unicode formatting', () {
      const sym = SpreadsheetSymbol(
        char: '₹',
        name: 'Indian Rupee',
        category: 'Currency',
        keywords: ['inr'],
      );

      expect(sym.unicodeHex, equals('U+20B9'));
      expect(sym.matches('rupee'), isTrue);
      expect(sym.matches('U+20B9'), isTrue);
      expect(sym.matches('dollar'), isFalse);
    });
  });

  group('WorkbookState Symbol Insertion Workflow', () {
    late WorkbookState state;

    setUp(() {
      state = WorkbookState();
    });

    tearDown(() {
      state.dispose();
    });

    test('Insert symbol into an empty cell sets the symbol text', () {
      const coord = CellCoordinate(0, 0);
      state.selectCell(coord);
      expect(state.activeCellInput, isEmpty);

      state.insertSymbol('₹');

      expect(state.activeCellInput, equals('₹'));
      final cell = state.activeWorksheet.getCell(coord);
      expect(cell, isNotNull);
      expect(cell!.computedValue.displayString, equals('₹'));
      expect(cell.isFormula, isFalse);
    });

    test('Insert symbol into cell containing existing text appends symbol', () {
      const coord = CellCoordinate(1, 1);
      state.selectCell(coord);
      state.editCellAt(coord, 'Total: ');
      expect(state.activeCellInput, equals('Total: '));

      state.insertSymbol('€');

      expect(state.activeCellInput, equals('Total: €'));
      final cell = state.activeWorksheet.getCell(coord);
      expect(cell!.computedValue.displayString, equals('Total: €'));
    });

    test('Insert symbol during active edit inserts at cursor offset', () {
      const coord = CellCoordinate(2, 0);
      state.selectCell(coord);

      // Start editing with "Price  USD" and cursor at position 6 (between spaces)
      state.startEditing(initialText: 'Price  USD');
      state.updateCursorOffset(6);

      state.insertSymbol('₹');

      expect(state.activeCellInput, equals('Price ₹ USD'));
      expect(state.isEditing, isFalse);
    });

    test('Insert symbol during active edit without cursor offset appends', () {
      const coord = CellCoordinate(3, 0);
      state.selectCell(coord);

      state.startEditing(initialText: 'Value: ');
      state.updateCursorOffset(null);

      state.insertSymbol('¥');

      expect(state.activeCellInput, equals('Value: ¥'));
      expect(state.isEditing, isFalse);
    });

    test('Target coordinate is respected even if active selection changes', () {
      const targetCoord = CellCoordinate(4, 0);
      const otherCoord = CellCoordinate(5, 5);

      state.selectCell(targetCoord);
      state.editCellAt(targetCoord, 'Original');

      // Now selection moves away to another cell
      state.selectCell(otherCoord);

      // Dialog was opened on targetCoord, so insert targets targetCoord explicitly
      state.insertSymbol(' ★', targetCoordinate: targetCoord);

      expect(
        state.activeWorksheet.getCell(targetCoord)?.rawInput,
        equals('Original ★'),
      );
      expect(state.activeWorksheet.getCell(otherCoord), isNull);
    });

    test('Preserves existing cell styles and formatting', () {
      const coord = CellCoordinate(0, 2);
      state.selectCell(coord);
      state.editCellAt(coord, '100');

      // Apply bold, custom text color, and background fill
      state.applyStyleToSelection(
        (curr) => curr.copyWith(
          isBold: true,
          textColor: 0xFF123456,
          fillColor: 0xFFAABBCC,
        ),
      );

      final styleBefore = state.activeWorksheet.getCell(coord)!.style;
      expect(styleBefore.isBold, isTrue);
      expect(styleBefore.textColor, equals(0xFF123456));
      expect(styleBefore.fillColor, equals(0xFFAABBCC));

      // Insert symbol
      state.insertSymbol(' %');

      final cellAfter = state.activeWorksheet.getCell(coord)!;
      expect(cellAfter.rawInput, equals('100 %'));
      expect(cellAfter.style.isBold, isTrue);
      expect(cellAfter.style.textColor, equals(0xFF123456));
      expect(cellAfter.style.fillColor, equals(0xFFAABBCC));
    });

    test('Undo and Redo restores previous and inserted cell content', () {
      const coord = CellCoordinate(0, 0);
      state.selectCell(coord);
      state.editCellAt(coord, 'Initial');

      // Insert symbol
      state.insertSymbol(' ✓');
      expect(state.activeCellInput, equals('Initial ✓'));

      // Undo
      state.undo();
      expect(state.activeCellInput, equals('Initial'));

      // Redo
      state.redo();
      expect(state.activeCellInput, equals('Initial ✓'));
    });
  });

  group('Unicode Persistence Tests', () {
    test(
      '.gsheet serialization and deserialization preserves all Unicode symbols',
      () {
        final sheet = Worksheet(id: 'sheet1', name: 'Sheet1');
        sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), '₹'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), '±'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(0, 2), '←'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(0, 3), '✓'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(0, 4), 'Ω'));
        sheet.setCell(
          Cell.fromInput(const CellCoordinate(1, 0), 'Price: ₹ 1,500.00'),
        );

        final wb = Workbook(
          id: 'wb1',
          title: 'SymbolTest.gsheet',
          initialSheets: [sheet],
        );

        const serializer = WorkbookSerializer();
        final encodedJson = serializer.encode(wb);
        final restored = serializer.decode(encodedJson);

        final restoredSheet = restored.sheets.first;
        expect(
          restoredSheet
              .getCell(const CellCoordinate(0, 0))
              ?.computedValue
              .displayString,
          equals('₹'),
        );
        expect(
          restoredSheet
              .getCell(const CellCoordinate(0, 1))
              ?.computedValue
              .displayString,
          equals('±'),
        );
        expect(
          restoredSheet
              .getCell(const CellCoordinate(0, 2))
              ?.computedValue
              .displayString,
          equals('←'),
        );
        expect(
          restoredSheet
              .getCell(const CellCoordinate(0, 3))
              ?.computedValue
              .displayString,
          equals('✓'),
        );
        expect(
          restoredSheet
              .getCell(const CellCoordinate(0, 4))
              ?.computedValue
              .displayString,
          equals('Ω'),
        );
        expect(
          restoredSheet
              .getCell(const CellCoordinate(1, 0))
              ?.computedValue
              .displayString,
          equals('Price: ₹ 1,500.00'),
        );
      },
    );

    test('.xlsx export and import preserves Unicode symbol text values', () {
      final sheet = Worksheet(id: 'sheet1', name: 'Sheet1');
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), '₹'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), '±'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 2), 'Total: € 500'));

      final wb = Workbook(
        id: 'wb1',
        title: 'SymbolXlsxTest.xlsx',
        initialSheets: [sheet],
      );

      final xlsxService = XlsxService();
      final bytes = xlsxService.exportXlsx(wb);
      expect(bytes.isNotEmpty, isTrue);

      final importedWb = xlsxService.importXlsx(bytes);
      final importedSheet = importedWb.sheets.first;

      expect(
        importedSheet
            .getCell(const CellCoordinate(0, 0))
            ?.computedValue
            .displayString,
        equals('₹'),
      );
      expect(
        importedSheet
            .getCell(const CellCoordinate(0, 1))
            ?.computedValue
            .displayString,
        equals('±'),
      );
      expect(
        importedSheet
            .getCell(const CellCoordinate(0, 2))
            ?.computedValue
            .displayString,
        equals('Total: € 500'),
      );
    });
  });
}
