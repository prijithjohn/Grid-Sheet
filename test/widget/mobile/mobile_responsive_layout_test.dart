import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/app/state/workbook_state.dart';
import 'package:grid_sheet/core/responsive/responsive_layout.dart';
import 'package:grid_sheet/domain/domain.dart';
import 'package:grid_sheet/features/grid/widgets/grid_viewport.dart';
import 'package:grid_sheet/features/mobile/widgets/mobile_action_sheet.dart';
import 'package:grid_sheet/features/mobile/widgets/mobile_app_bar.dart';
import 'package:grid_sheet/features/mobile/widgets/mobile_formula_bar.dart';
import 'package:grid_sheet/features/mobile/widgets/mobile_ribbon_bottom_bar.dart';
import 'package:grid_sheet/features/mobile/widgets/mobile_sheet_selector.dart';
import 'package:grid_sheet/features/workbook/screens/workbook_screen.dart';

void main() {
  group('Mobile Responsive Breakpoints Tests', () {
    test('ResponsiveBreakpoints correctly categorizes widths', () {
      expect(
        ResponsiveBreakpoints.getScreenTypeFromWidth(360),
        ScreenType.mobile,
      );
      expect(
        ResponsiveBreakpoints.getScreenTypeFromWidth(390),
        ScreenType.mobile,
      );
      expect(
        ResponsiveBreakpoints.getScreenTypeFromWidth(430),
        ScreenType.mobile,
      );
      expect(
        ResponsiveBreakpoints.getScreenTypeFromWidth(599.9),
        ScreenType.mobile,
      );

      expect(
        ResponsiveBreakpoints.getScreenTypeFromWidth(600),
        ScreenType.tablet,
      );
      expect(
        ResponsiveBreakpoints.getScreenTypeFromWidth(768),
        ScreenType.tablet,
      );
      expect(
        ResponsiveBreakpoints.getScreenTypeFromWidth(800),
        ScreenType.tablet,
      );
      expect(
        ResponsiveBreakpoints.getScreenTypeFromWidth(1023.9),
        ScreenType.tablet,
      );

      expect(
        ResponsiveBreakpoints.getScreenTypeFromWidth(1024),
        ScreenType.desktop,
      );
      expect(
        ResponsiveBreakpoints.getScreenTypeFromWidth(1366),
        ScreenType.desktop,
      );
      expect(
        ResponsiveBreakpoints.getScreenTypeFromWidth(1920),
        ScreenType.desktop,
      );
    });

    testWidgets(
      'ResponsiveLayout switches correctly between mobile, tablet, and desktop',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        tester.view.devicePixelRatio = 1.0;

        // 1. Mobile width (390)
        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpWidget(
          MaterialApp(
            home: ResponsiveLayout(
              mobile: (_) => const Text('MobileView'),
              tablet: (_) => const Text('TabletView'),
              desktop: (_) => const Text('DesktopView'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('MobileView'), findsOneWidget);
        expect(find.text('TabletView'), findsNothing);
        expect(find.text('DesktopView'), findsNothing);

        // 2. Tablet width (800)
        tester.view.physicalSize = const Size(800, 1280);
        await tester.pumpWidget(
          MaterialApp(
            home: ResponsiveLayout(
              mobile: (_) => const Text('MobileView'),
              tablet: (_) => const Text('TabletView'),
              desktop: (_) => const Text('DesktopView'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('TabletView'), findsOneWidget);
        expect(find.text('MobileView'), findsNothing);
        expect(find.text('DesktopView'), findsNothing);

        // 3. Desktop width (1366)
        tester.view.physicalSize = const Size(1366, 768);
        await tester.pumpWidget(
          MaterialApp(
            home: ResponsiveLayout(
              mobile: (_) => const Text('MobileView'),
              tablet: (_) => const Text('TabletView'),
              desktop: (_) => const Text('DesktopView'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('DesktopView'), findsOneWidget);
        expect(find.text('MobileView'), findsNothing);
        expect(find.text('TabletView'), findsNothing);
      },
    );
  });

  group('Mobile Smartphone Layout & UI Component Tests', () {
    testWidgets(
      'WorkbookScreen renders all mobile components on phone viewport (390x844)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final state = WorkbookState(initialWorkbook: Workbook.createDefault());
        await tester.pumpWidget(
          MaterialApp(home: WorkbookScreen(state: state)),
        );
        await tester.pumpAndSettle();

        // Mobile App Bar
        expect(find.byType(MobileAppBar), findsOneWidget);

        // Mobile Formula Bar
        expect(find.byType(MobileFormulaBar), findsOneWidget);

        // Main Grid Viewport
        expect(find.byType(GridViewport), findsOneWidget);

        // Mobile Sheet Selector Strip
        expect(find.byType(MobileSheetSelector), findsOneWidget);

        // Mobile Ribbon Bottom Navigation Bar with 6 tabs
        expect(find.byType(MobileRibbonBottomBar), findsOneWidget);
        expect(find.text('Home'), findsOneWidget);
        expect(find.text('Insert'), findsOneWidget);
        expect(find.text('Formulas'), findsOneWidget);
        expect(find.text('Data'), findsOneWidget);
        expect(find.text('Review'), findsOneWidget);
        expect(find.text('View'), findsOneWidget);
      },
    );

    testWidgets(
      'Tapping bottom navigation tabs opens corresponding MobileActionSheet',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final state = WorkbookState(initialWorkbook: Workbook.createDefault());
        await tester.pumpWidget(
          MaterialApp(home: WorkbookScreen(state: state)),
        );
        await tester.pumpAndSettle();

        // Initially action sheet is not shown
        expect(find.byType(MobileActionSheet), findsNothing);

        // Tap 'Home' tab
        await tester.tap(find.text('Home'));
        await tester.pumpAndSettle();
        expect(find.byType(MobileActionSheet), findsOneWidget);
        expect(find.text('Text Color'), findsOneWidget);
        expect(find.text('Wrap Text'), findsOneWidget);
        expect(find.text('All Borders'), findsOneWidget);

        // Tap 'Formulas' tab
        await tester.tap(find.text('Formulas'));
        await tester.pumpAndSettle();
        expect(find.byType(MobileActionSheet), findsOneWidget);
        expect(find.text('∑ SUM'), findsOneWidget);
        expect(find.text('AVERAGE'), findsOneWidget);
        expect(find.text('Function Assistant (fx)'), findsOneWidget);

        // Tap 'Data' tab
        await tester.tap(find.text('Data'));
        await tester.pumpAndSettle();
        expect(find.byType(MobileActionSheet), findsOneWidget);
        expect(find.text('Sort A to Z'), findsOneWidget);
        expect(find.text('Sort Z to A'), findsOneWidget);
      },
    );

    testWidgets('MobileFormulaBar shows formula helper chips when editing', (
      tester,
    ) async {
      final state = WorkbookState(initialWorkbook: Workbook.createDefault());
      state.startEditing(initialText: '');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: MobileFormulaBar(state: state)),
        ),
      );
      await tester.pumpAndSettle();

      // Check formula shortcut chips
      expect(find.text('='), findsOneWidget);
      expect(find.text('+'), findsOneWidget);
      expect(find.text('-'), findsOneWidget);
      expect(find.text('*'), findsOneWidget);
      expect(find.text('/'), findsOneWidget);
      expect(find.text('('), findsOneWidget);
      expect(find.text(')'), findsOneWidget);
      expect(find.text(':'), findsOneWidget);
      expect(find.text(','), findsOneWidget);
      expect(find.text(r'$'), findsOneWidget);
      expect(find.text('SUM'), findsOneWidget);
      expect(find.text('IF'), findsOneWidget);
      expect(find.text('fx'), findsNWidgets(2));

      // Tapping 'SUM' chip inserts 'SUM(' into cell input
      await tester.tap(find.text('SUM'));
      await tester.pumpAndSettle();
      expect(state.editingText, 'SUM(');
    });
  });
}
