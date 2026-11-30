import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/data/persistence/recent_files_service.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/file_management/widgets/backstage_screen.dart';
import 'package:grid_sheet/features/mobile/widgets/mobile_app_bar.dart';
import 'package:grid_sheet/features/mobile/widgets/mobile_sheet_selector.dart';
import 'package:grid_sheet/features/mobile/widgets/mobile_zoom_control.dart';
import 'package:grid_sheet/features/workbook/screens/workbook_screen.dart';
import 'package:path/path.dart' as p;

void main() {
  group('Mobile File Access & Backstage Screen Tests', () {
    late WorkbookState state;
    late Directory tempDir;
    late RecentFilesService recentFilesService;

    setUp(() async {
      RecentFilesService.clearForTesting();
      tempDir = await Directory.systemTemp.createTemp('mobile_file_test_');
      recentFilesService = RecentFilesService(
        customStoragePath: p.join(tempDir.path, 'recent.json'),
      );
      state = WorkbookState();
    });

    tearDown(() async {
      RecentFilesService.clearForTesting();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    testWidgets(
      'Tapping Grid Sheet icon in MobileAppBar opens BackstageScreen',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(390, 844);

        await tester.pumpWidget(
          MaterialApp(home: WorkbookScreen(state: state)),
        );
        await tester.pumpAndSettle();

        // Verify spreadsheet is initially open
        expect(find.byType(MobileAppBar), findsOneWidget);
        expect(
          find.byKey(const Key('mobile_file_menu_button')),
          findsOneWidget,
        );
        expect(find.byType(BackstageScreen), findsNothing);

        // Tap the top-left File menu trigger
        await tester.tap(find.byKey(const Key('mobile_file_menu_button')));
        await tester.pumpAndSettle();

        // BackstageScreen must now be displayed
        expect(find.byType(BackstageScreen), findsOneWidget);
        expect(find.text('File'), findsOneWidget);
        expect(find.byKey(const Key('backstage_back_button')), findsOneWidget);

        // Tap backstage_back_button to return to workbook
        await tester.tap(find.byKey(const Key('backstage_back_button')));
        await tester.pumpAndSettle();

        // BackstageScreen closed, spreadsheet visible again
        expect(find.byType(BackstageScreen), findsNothing);
        expect(find.byType(MobileAppBar), findsOneWidget);
      },
    );

    testWidgets(
      'Mobile BackstageScreen renders nav strip, quick actions, templates and file tabs',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(390, 844);

        bool newTapped = false;
        bool openTapped = false;
        bool saveTapped = false;
        bool saveAsTapped = false;
        bool closeTapped = false;

        await tester.pumpWidget(
          MaterialApp(
            home: BackstageScreen(
              state: state,
              onBack: () {},
              onNew: () => newTapped = true,
              onOpen: () => openTapped = true,
              onSave: () => saveTapped = true,
              onSaveAs: () => saveAsTapped = true,
              onExportCsv: () {},
              onExportTsv: () {},
              onClose: () => closeTapped = true,
              recentFilesService: recentFilesService,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Check mobile header
        expect(find.byKey(const Key('backstage_back_button')), findsOneWidget);

        // Check mobile quick action shortcuts
        expect(find.byKey(const Key('mobile_action_new')), findsOneWidget);
        expect(find.byKey(const Key('mobile_action_open')), findsOneWidget);
        expect(find.byKey(const Key('mobile_action_save')), findsOneWidget);
        expect(find.byKey(const Key('mobile_action_save_as')), findsOneWidget);
        expect(find.byKey(const Key('mobile_action_download')), findsOneWidget);
        expect(find.byKey(const Key('mobile_action_export')), findsOneWidget);
        expect(find.byKey(const Key('mobile_action_import')), findsOneWidget);
        expect(find.byKey(const Key('mobile_action_print')), findsOneWidget);
        expect(find.byKey(const Key('mobile_action_close')), findsOneWidget);

        // Test tapping quick action buttons
        await tester.tap(find.byKey(const Key('mobile_action_new')));
        expect(newTapped, isTrue);

        await tester.tap(find.byKey(const Key('mobile_action_open')));
        expect(openTapped, isTrue);

        await tester.tap(find.byKey(const Key('mobile_action_save')));
        expect(saveTapped, isTrue);

        await tester.tap(find.byKey(const Key('mobile_action_save_as')));
        expect(saveAsTapped, isTrue);

        await tester.tap(find.byKey(const Key('mobile_action_close')));
        expect(closeTapped, isTrue);

        // Check search field
        expect(find.byKey(const Key('file_search_field')), findsOneWidget);

        // Check Recent and Pinned tabs
        expect(find.text('Recent'), findsOneWidget);
        expect(find.text('Pinned'), findsOneWidget);
      },
    );

    testWidgets(
      'File search and pinning work properly on mobile BackstageScreen',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(390, 844);

        await tester.pumpWidget(
          MaterialApp(
            home: BackstageScreen(
              state: state,
              onBack: () {},
              onNew: () {},
              onOpen: () {},
              onSave: () {},
              onSaveAs: () {},
              onExportCsv: () {},
              onExportTsv: () {},
              onClose: () {},
              recentFilesService: recentFilesService,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Default sample files should be visible
        expect(find.text('Expenses 2026.gsheet'), findsOneWidget);
        expect(find.text('Q3 Financial Report.gsheet'), findsOneWidget);

        // Search for specific file
        await tester.enterText(
          find.byKey(const Key('file_search_field')),
          'Expenses',
        );
        await tester.pumpAndSettle();

        expect(find.text('Expenses 2026.gsheet'), findsOneWidget);
        expect(find.text('Q3 Financial Report.gsheet'), findsNothing);

        // Clear search
        await tester.enterText(find.byKey(const Key('file_search_field')), '');
        await tester.pumpAndSettle();
        expect(find.text('Expenses 2026.gsheet'), findsOneWidget);
        expect(find.text('Q3 Financial Report.gsheet'), findsOneWidget);

        // Pin "Expenses 2026.gsheet"
        final pinButton = find.byKey(
          const Key('pin_file_Expenses 2026.gsheet'),
        );
        expect(pinButton, findsOneWidget);
        await tester.tap(pinButton);
        await tester.pumpAndSettle();

        // Switch to Pinned tab
        await tester.tap(find.text('Pinned'));
        await tester.pumpAndSettle();

        // Only pinned file should appear
        expect(find.text('Expenses 2026.gsheet'), findsOneWidget);
        expect(find.text('Q3 Financial Report.gsheet'), findsNothing);

        // Unpin "Expenses 2026.gsheet"
        await tester.tap(
          find.byKey(const Key('pin_file_Expenses 2026.gsheet')),
        );
        await tester.pumpAndSettle();

        // Now pinned tab shows empty state
        expect(find.text('No pinned files'), findsOneWidget);
      },
    );
  });

  group('Mobile Zoom Control Tests', () {
    late WorkbookState state;

    setUp(() {
      state = WorkbookState();
    });

    testWidgets(
      'MobileZoomControl displays current percentage and zooms in/out',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(child: MobileZoomControl(state: state)),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Initial zoom is 100%
        expect(find.text('100%'), findsOneWidget);
        expect(find.byKey(const Key('mobile_zoom_in_button')), findsOneWidget);
        expect(find.byKey(const Key('mobile_zoom_out_button')), findsOneWidget);
        expect(
          find.byKey(const Key('mobile_zoom_percentage_label')),
          findsOneWidget,
        );

        // Zoom in (+)
        await tester.tap(find.byKey(const Key('mobile_zoom_in_button')));
        await tester.pumpAndSettle();
        expect(state.activeWorksheet.zoomFactor, closeTo(1.10, 0.01));
        expect(find.text('110%'), findsOneWidget);

        // Zoom out (-) twice
        await tester.tap(find.byKey(const Key('mobile_zoom_out_button')));
        await tester.pumpAndSettle();
        expect(state.activeWorksheet.zoomFactor, closeTo(1.0, 0.01));
        expect(find.text('100%'), findsOneWidget);

        await tester.tap(find.byKey(const Key('mobile_zoom_out_button')));
        await tester.pumpAndSettle();
        expect(state.activeWorksheet.zoomFactor, closeTo(0.90, 0.01));
        expect(find.text('90%'), findsOneWidget);

        // Tapping percentage label resets zoom to 100%
        await tester.tap(find.byKey(const Key('mobile_zoom_percentage_label')));
        await tester.pumpAndSettle();
        expect(state.activeWorksheet.zoomFactor, closeTo(1.0, 0.01));
        expect(find.text('100%'), findsOneWidget);
      },
    );

    testWidgets('MobileZoomControl respects min and max limits', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(child: MobileZoomControl(state: state)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Set to min zoom factor (0.25 / 25%)
      state.setZoomFactor(Worksheet.minZoomFactor);
      await tester.pumpAndSettle();
      expect(find.text('25%'), findsOneWidget);

      // Tapping zoom out button should not decrease below minZoomFactor
      await tester.tap(find.byKey(const Key('mobile_zoom_out_button')));
      await tester.pumpAndSettle();
      expect(state.activeWorksheet.zoomFactor, equals(Worksheet.minZoomFactor));
      expect(find.text('25%'), findsOneWidget);

      // Set to max zoom factor (2.0 / 200%)
      state.setZoomFactor(Worksheet.maxZoomFactor);
      await tester.pumpAndSettle();
      expect(find.text('200%'), findsOneWidget);

      // Tapping zoom in button should not increase beyond maxZoomFactor
      await tester.tap(find.byKey(const Key('mobile_zoom_in_button')));
      await tester.pumpAndSettle();
      expect(state.activeWorksheet.zoomFactor, equals(Worksheet.maxZoomFactor));
      expect(find.text('200%'), findsOneWidget);
    });

    testWidgets('MobileZoomControl synchronizes with external zoom changes', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(child: MobileZoomControl(state: state)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Externally change zoom (e.g. pinch-to-zoom)
      state.setZoomFactor(1.35);
      await tester.pumpAndSettle();
      expect(find.text('135%'), findsOneWidget);

      state.setZoomFactor(0.75);
      await tester.pumpAndSettle();
      expect(find.text('75%'), findsOneWidget);
    });

    testWidgets(
      'MobileSheetSelector integrates zoom control without overflow across screen widths',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        tester.view.devicePixelRatio = 1.0;

        final testWidths = [320.0, 360.0, 390.0, 430.0];

        for (final width in testWidths) {
          tester.view.physicalSize = Size(width, 800);
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Column(children: [MobileSheetSelector(state: state)]),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // MobileZoomControl is present
          expect(find.byType(MobileZoomControl), findsOneWidget);
          expect(
            tester.takeException(),
            isNull,
            reason: 'Should not have overflow on width $width',
          );
        }
      },
    );
  });
}
