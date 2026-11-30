import 'package:flutter_test/flutter_test.dart';

import 'package:grid_sheet/core/commands/commands.dart';
import 'package:grid_sheet/data/import_export/xlsx_service.dart';
import 'package:grid_sheet/data/serialization/workbook_serializer.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/sorting/sorting.dart';

void main() {
  group('SheetTable Workflow & Acceptance Criteria', () {
    late Worksheet sheet;
    late CommandStack commandStack;

    setUp(() {
      sheet = Worksheet(id: 'sheet1', name: 'Sheet1');
      commandStack = CommandStack();
    });

    test('Criteria 1: Never overwrite existing cells when hasHeaders is false (shift down)', () {
      // Place existing data in A1:B3
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Alpha'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), '100'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'Beta'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 1), '200'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(2, 0), 'Gamma'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(2, 1), '300'));

      final range = CellRange.fromBounds(
        topRow: 0,
        bottomRow: 2,
        leftCol: 0,
        rightCol: 1,
      );

      final cmd = CreateTableCommand(
        worksheet: sheet,
        range: range,
        hasHeaders:
            false, // Must insert extra header row safely without losing data
      );
      cmd.execute();

      // Top row (row 0) should have generated headers Column1, Column2
      expect(
        sheet.getCell(const CellCoordinate(0, 0))?.formattedText,
        'Column1',
      );
      expect(
        sheet.getCell(const CellCoordinate(0, 1))?.formattedText,
        'Column2',
      );

      // Original data must be shifted down to rows 1..3 with zero loss
      expect(sheet.getCell(const CellCoordinate(1, 0))?.formattedText, 'Alpha');
      expect(sheet.getCell(const CellCoordinate(1, 1))?.formattedText, '100');
      expect(sheet.getCell(const CellCoordinate(2, 0))?.formattedText, 'Beta');
      expect(sheet.getCell(const CellCoordinate(2, 1))?.formattedText, '200');
      expect(sheet.getCell(const CellCoordinate(3, 0))?.formattedText, 'Gamma');
      expect(sheet.getCell(const CellCoordinate(3, 1))?.formattedText, '300');

      // Effective table range should now span row 0 to row 3
      final table = sheet.tables.first;
      expect(table.range.topRow, 0);
      expect(table.range.bottomRow, 3);
    });

    test('Criteria 2: Prevent overlapping table definitions', () {
      // Create first table in A1:C5 (rows 0..4, cols 0..2)
      final range1 = CellRange.fromBounds(
        topRow: 0,
        bottomRow: 4,
        leftCol: 0,
        rightCol: 2,
      );
      final cmd1 = CreateTableCommand(
        worksheet: sheet,
        range: range1,
        hasHeaders: true,
      );
      cmd1.execute();
      expect(sheet.tables.length, 1);

      // Attempt to create overlapping table in B3:D8 (rows 2..7, cols 1..3)
      final overlappingRange = CellRange.fromBounds(
        topRow: 2,
        bottomRow: 7,
        leftCol: 1,
        rightCol: 3,
      );
      final cmd2 = CreateTableCommand(
        worksheet: sheet,
        range: overlappingRange,
        hasHeaders: true,
      );

      expect(
        () => cmd2.execute(),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('overlaps with an existing table'),
          ),
        ),
      );
      expect(sheet.tables.length, 1);

      // Disjoint range E1:F5 (rows 0..4, cols 4..5) should succeed
      final disjointRange = CellRange.fromBounds(
        topRow: 0,
        bottomRow: 4,
        leftCol: 4,
        rightCol: 5,
      );
      final cmd3 = CreateTableCommand(
        worksheet: sheet,
        range: disjointRange,
        hasHeaders: true,
      );
      cmd3.execute();
      expect(sheet.tables.length, 2);
    });

    test('Criteria 3: Sorting and filtering affect table range and do not corrupt outside data', () {
      // Populate Table in A1:B4 (rows 0..3, cols 0..1)
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Product'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'Score'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'Cherry'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 1), '30'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(2, 0), 'Apple'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(2, 1), '10'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(3, 0), 'Banana'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(3, 1), '20'));

      // Populate outside unrelated data in D1:D3 and A10
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 3), 'UnrelatedD1'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 3), 'UnrelatedD2'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(2, 3), 'UnrelatedD3'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(9, 0), 'FarAwayData'));

      final tableRange = CellRange.fromBounds(
        topRow: 0,
        bottomRow: 3,
        leftCol: 0,
        rightCol: 1,
      );
      final tableCmd = CreateTableCommand(
        worksheet: sheet,
        range: tableRange,
        hasHeaders: true,
      );
      tableCmd.execute();

      // Verify table created and filter configured on table range
      expect(sheet.filter, isNotNull);
      final filter = sheet.filter as WorksheetFilter;
      expect(filter.range.a1, tableRange.a1);

      // 1. Test Sort on table column 0 (ascending A-Z)
      final sortOptions = SortOptions(
        range: tableRange,
        sortColumn: 0,
        ascending: true,
        hasHeader: true,
      );
      final sortCmd = SortRangeCommand(
        worksheet: sheet,
        options: sortOptions,
        engine: FormulaEngine(),
      );
      sortCmd.execute();

      // Table rows 1..3 should now be sorted: Apple (10), Banana (20), Cherry (30)
      expect(sheet.getCell(const CellCoordinate(1, 0))?.formattedText, 'Apple');
      expect(sheet.getCell(const CellCoordinate(1, 1))?.formattedText, '10');
      expect(
        sheet.getCell(const CellCoordinate(2, 0))?.formattedText,
        'Banana',
      );
      expect(sheet.getCell(const CellCoordinate(2, 1))?.formattedText, '20');
      expect(
        sheet.getCell(const CellCoordinate(3, 0))?.formattedText,
        'Cherry',
      );
      expect(sheet.getCell(const CellCoordinate(3, 1))?.formattedText, '30');

      // Verify outside cells are completely unaffected
      expect(
        sheet.getCell(const CellCoordinate(0, 3))?.formattedText,
        'UnrelatedD1',
      );
      expect(
        sheet.getCell(const CellCoordinate(1, 3))?.formattedText,
        'UnrelatedD2',
      );
      expect(
        sheet.getCell(const CellCoordinate(2, 3))?.formattedText,
        'UnrelatedD3',
      );
      expect(
        sheet.getCell(const CellCoordinate(9, 0))?.formattedText,
        'FarAwayData',
      );

      // 2. Test Filtering on table
      // Filter for Product contains 'an' (matches Banana)
      filter.setColumnFilter(0, const ColumnFilterCriteria(textContains: 'an'));
      filter.apply(sheet);

      // Rows 1 (Apple) and 3 (Cherry) should be hidden, row 2 (Banana) visible
      expect(sheet.isRowHidden(1), isTrue);
      expect(sheet.isRowHidden(2), isFalse);
      expect(sheet.isRowHidden(3), isTrue);

      // Outside rows like row 9 or 0 must not be hidden
      expect(sheet.isRowHidden(0), isFalse); // Header
      expect(sheet.isRowHidden(9), isFalse); // Outside row
    });

    test('Criteria 4: Undo restores original cells, styles, and filter; Redo recreates table', () {
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Name'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'Age'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 0), 'Alice'));
      sheet.setCell(Cell.fromInput(const CellCoordinate(1, 1), '25'));

      final initialFilter = WorksheetFilter(
        range: CellRange.fromBounds(
          topRow: 10,
          bottomRow: 12,
          leftCol: 0,
          rightCol: 1,
        ),
      );
      sheet.filter = initialFilter;

      final range = CellRange.fromBounds(
        topRow: 0,
        bottomRow: 1,
        leftCol: 0,
        rightCol: 1,
      );

      final cmd = CreateTableCommand(
        worksheet: sheet,
        range: range,
        hasHeaders: true,
      );
      commandStack.execute(cmd);

      // Verify table exists
      expect(sheet.tables.length, 1);
      final headerStyle = sheet.getCell(const CellCoordinate(0, 0))?.style;
      expect(headerStyle?.isBold, isTrue);
      expect(headerStyle?.fillColor, 0xFF2B579A);

      // UNDO
      commandStack.undo();
      expect(sheet.tables.isEmpty, isTrue);
      expect(sheet.filter, equals(initialFilter));
      final restoredHeaderCell = sheet.getCell(const CellCoordinate(0, 0));
      expect(restoredHeaderCell?.formattedText, 'Name');
      expect(restoredHeaderCell?.style.isBold, isFalse);

      // REDO
      commandStack.redo();
      expect(sheet.tables.length, 1);
      expect(sheet.filter, isNotNull);
      expect(sheet.getCell(const CellCoordinate(0, 0))?.style.isBold, isTrue);
    });

    test(
      'Criteria 5: .gsheet round-trip persistence and .xlsx interoperability',
      () {
        sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Category'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(0, 1), 'Revenue'));
        sheet.setCell(
          Cell.fromInput(const CellCoordinate(1, 0), 'Electronics'),
        );
        sheet.setCell(Cell.fromInput(const CellCoordinate(1, 1), '5000'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(2, 0), 'Books'));
        sheet.setCell(Cell.fromInput(const CellCoordinate(2, 1), '1200'));

        final range = CellRange.fromBounds(
          topRow: 0,
          bottomRow: 2,
          leftCol: 0,
          rightCol: 1,
        );
        final cmd = CreateTableCommand(
          worksheet: sheet,
          range: range,
          hasHeaders: true,
        );
        cmd.execute();

        final workbook = Workbook(
          id: 'wb1',
          title: 'TablePersistenceTest',
          initialSheets: [sheet],
        );

        // 1. .gsheet JSON serialization round-trip
        const serializer = WorkbookSerializer();
        final jsonString = serializer.encode(workbook);
        final deserializedWb = serializer.decode(jsonString);

        final restoredSheet = deserializedWb.sheets.first;
        expect(restoredSheet.tables.length, 1);
        final restoredTable = restoredSheet.tables.first;
        expect(restoredTable.name, cmd.createdTable!.name);
        expect(restoredTable.range.a1, range.a1);
        expect(restoredTable.columnNames, ['Category', 'Revenue']);
        expect(restoredSheet.filter, isNotNull);
        expect((restoredSheet.filter as WorksheetFilter).range.a1, range.a1);

        // 2. .xlsx export verification
        final xlsxService = XlsxService();
        final xlsxBytes = xlsxService.exportXlsx(workbook);
        expect(xlsxBytes.isNotEmpty, isTrue);

        // Verify XLSX imports back with cell data and styles preserved
        final importedXlsxWb = xlsxService.importXlsx(xlsxBytes);
        final importedSheet = importedXlsxWb.sheets.first;
        expect(
          importedSheet.getCell(const CellCoordinate(0, 0))?.formattedText,
          'Category',
        );
        expect(
          importedSheet.getCell(const CellCoordinate(0, 1))?.formattedText,
          'Revenue',
        );
        expect(
          importedSheet.getCell(const CellCoordinate(1, 0))?.formattedText,
          'Electronics',
        );
        expect(
          importedSheet.getCell(const CellCoordinate(1, 1))?.formattedText,
          '5000',
        );
      },
    );

    test('Criteria 6: Empty ranges, blank headers, duplicate headers, and invalid ranges', () {
      // 1. Blank headers auto-named Column1, Column2
      final rawHeaders = [null, '', '   '];
      final sanitized = SheetTable.sanitizeHeaders(rawHeaders, 3);
      expect(sanitized, ['Column1', 'Column2', 'Column3']);

      // 2. Duplicate header names disambiguated
      final dupHeaders = ['Sales', 'Region', 'Sales', 'sales', 'Sales'];
      final disambiguated = SheetTable.sanitizeHeaders(dupHeaders, 5);
      expect(disambiguated[0], 'Sales');
      expect(disambiguated[1], 'Region');
      expect(disambiguated[2], 'Sales2');
      expect(disambiguated[3], 'sales3');
      expect(disambiguated[4], 'Sales4');

      // 3. Invalid range parsing
      expect(CellRange.tryParse(''), isNull);
      expect(CellRange.tryParse('invalid'), isNull);
      expect(CellRange.tryParse('A1:B2:C3'), isNull);
      expect(CellRange.tryParse('A1:C5'), isNotNull);

      // 4. Overlap detection helper
      final t1 = SheetTable(
        id: 't1',
        name: 'Table1',
        range: CellRange.fromBounds(
          topRow: 0,
          bottomRow: 4,
          leftCol: 0,
          rightCol: 3,
        ),
        hasHeaders: true,
        columnNames: ['C1', 'C2', 'C3', 'C4'],
      );
      expect(
        t1.overlaps(
          CellRange.fromBounds(
            topRow: 2,
            bottomRow: 6,
            leftCol: 1,
            rightCol: 4,
          ),
        ),
        isTrue,
      );
      expect(
        t1.overlaps(
          CellRange.fromBounds(
            topRow: 5,
            bottomRow: 8,
            leftCol: 0,
            rightCol: 3,
          ),
        ),
        isFalse,
      );
    });
  });
}
