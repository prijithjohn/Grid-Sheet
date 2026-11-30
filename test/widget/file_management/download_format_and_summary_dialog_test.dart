import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/data/import_export/xlsx_service.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/file_management/file_management.dart';

void main() {
  group('DownloadFormatDialog Widget Tests', () {
    late WorkbookState state;

    setUp(() {
      final wb = Workbook(id: 'test_wb', title: 'Sales 2024');
      state = WorkbookState(initialWorkbook: wb);
    });

    testWidgets(
      'renders dialog with both XLSX and GSHEET options and output names',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: DownloadFormatDialog(state: state)),
          ),
        );

        expect(find.text('Download Workbook'), findsOneWidget);
        expect(find.text('Microsoft Excel Workbook (.xlsx)'), findsOneWidget);
        expect(find.text('Grid Sheet Workbook (.gsheet)'), findsOneWidget);
        expect(find.text('Output: Sales 2024.xlsx'), findsOneWidget);
        expect(find.text('Output: Sales 2024.gsheet'), findsOneWidget);
        expect(
          find.byKey(const Key('download_option_xlsx_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('download_option_gsheet_card')),
          findsOneWidget,
        );
      },
    );

    testWidgets('tapping XLSX option returns DownloadFormat.xlsx', (
      tester,
    ) async {
      DownloadFormat? selected;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  selected = await DownloadFormatDialog.show(
                    context,
                    state: state,
                  );
                },
                child: const Text('Open Dialog'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('download_option_xlsx_card')));
      await tester.pumpAndSettle();

      expect(selected, DownloadFormat.xlsx);
    });

    testWidgets('tapping GSHEET option returns DownloadFormat.gsheet', (
      tester,
    ) async {
      DownloadFormat? selected;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () async {
                  selected = await DownloadFormatDialog.show(
                    context,
                    state: state,
                  );
                },
                child: const Text('Open Dialog'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Dialog'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('download_option_gsheet_card')));
      await tester.pumpAndSettle();

      expect(selected, DownloadFormat.gsheet);
    });
  });

  group('ExportSummaryDialog Widget Tests', () {
    testWidgets('renders summary counts, preserved features, and limitations', (
      tester,
    ) async {
      const summary = XlsxExportSummary(
        worksheetsCount: 3,
        cellsCount: 150,
        formulasCount: 12,
        styledCellsCount: 45,
        mergedRangesCount: 4,
        freezePanesCount: 2,
        hyperlinksCount: 1,
        validationsCount: 3,
        unsupportedFeatures: [
          'Vector shapes (2 on "Sheet1") are preserved in .gsheet',
        ],
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ExportSummaryDialog(
              summary: summary,
              fileName: 'Financials.xlsx',
            ),
          ),
        ),
      );

      expect(find.text('Excel Export Complete'), findsOneWidget);
      expect(find.text('Financials.xlsx'), findsOneWidget);
      expect(find.text('3 sheets'), findsOneWidget);
      expect(find.text('150 cells'), findsOneWidget);
      expect(find.text('12 formulas'), findsOneWidget);
      expect(find.text('45 cells'), findsOneWidget);
      expect(find.text('4 ranges'), findsOneWidget);
      expect(find.text('2 sheets'), findsOneWidget);
      expect(find.text('3 rules'), findsOneWidget);
      expect(find.text('Format Limitations'), findsOneWidget);
      expect(find.textContaining('Vector shapes'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
    });
  });

  group('BackstageScreen Download Panel Widget Tests', () {
    late WorkbookState state;

    setUp(() {
      final wb = Workbook(id: 'wb_test', title: 'Q4 Budget');
      state = WorkbookState(initialWorkbook: wb);
    });

    testWidgets(
      'navigating to Download tab displays both download cards and triggers callbacks',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1200, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        bool gsheetDownloaded = false;
        bool xlsxDownloaded = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BackstageScreen(
                state: state,
                onBack: () {},
                onNew: () {},
                onOpen: () {},
                onSave: () {},
                onSaveAs: () {},
                onDownloadGsheet: () => gsheetDownloaded = true,
                onDownloadXlsx: () => xlsxDownloaded = true,
                onExportCsv: () {},
                onExportTsv: () {},
                onClose: () {},
              ),
            ),
          ),
        );

        // Verify Download item is in sidebar
        final downloadNav = find.byKey(
          const Key('ribbon_file_download_button'),
        );
        expect(downloadNav, findsOneWidget);

        // Click Download nav
        await tester.tap(downloadNav);
        await tester.pumpAndSettle();

        // Verify Download Panel is rendered
        expect(find.text('Download Workbook'), findsOneWidget);
        expect(
          find.byKey(const Key('backstage_download_xlsx_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('backstage_download_gsheet_button')),
          findsOneWidget,
        );

        // Click Download .xlsx
        await tester.tap(
          find.byKey(const Key('backstage_download_xlsx_button')),
        );
        await tester.pumpAndSettle();
        expect(xlsxDownloaded, isTrue);

        // Click Download .gsheet
        await tester.tap(
          find.byKey(const Key('backstage_download_gsheet_button')),
        );
        await tester.pumpAndSettle();
        expect(gsheetDownloaded, isTrue);
      },
    );
  });
}
