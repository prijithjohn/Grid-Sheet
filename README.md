# Grid Sheet (GridX)

A high-performance, calculation-intensive, multi-platform spreadsheet application built with Flutter for Windows Desktop, Android Mobile & Tablet, and Modern Web Browsers.

Designed with corporate desktop functionalism, pixel-crisp borders, sub-millisecond formula evaluation, offline local-first data sovereignty, and touch-optimized mobile responsiveness.

---

## Core Capabilities

- **High-Density Canvas Viewport**: Custom-painted virtualized grid supporting up to 1,000,000 rows by 16,384 columns (`A`–`XFD`) with smooth 60 FPS scrolling and low memory overhead.
- **Deterministic Formula Engine**: Lexer, Pratt AST parser, Directed Acyclic Graph (DAG) dependency tracking, topological evaluation, and circular reference detection.
- **Extensive Formula Library**: 30+ built-in spreadsheet functions across Logical (`IF`, `AND`, `OR`, `NOT`), Math & Trig (`SUM`, `PRODUCT`, `ROUND`, `ABS`, `MOD`, `POWER`, `SQRT`), Statistical (`AVERAGE`, `COUNT`, `COUNTA`, `COUNTBLANK`, `MIN`, `MAX`), Text (`CONCATENATE`, `LEFT`, `RIGHT`, `MID`, `LEN`, `UPPER`, `LOWER`, `TRIM`), and Aggregate (`SUBTOTAL`).
- **Comprehensive Cell Styling**: Rich font families, typography scale, foreground & background palettes, cell borders, alignments, text wrap, merge & center, and number formatting (Currency, Percentage, Date, Time, Scientific).
- **Multi-Sheet Management**: Dynamic worksheet strip with add, rename, duplicate, color coding, reorder, and cross-sheet formula references.
- **Universal Tabular I/O**: Native `.gsheet` JSON persistence, RFC 4180 CSV/TSV preview/import/export, and OpenXML Microsoft Excel `.xlsx` bidirectional import/export.
- **Adaptive Responsive Layout**: Seamless transition across Desktop (1366×768+), Tablet (600×960, 800×1280), and Smartphone viewports (360×800, 390×844, 430×932, 844×390 landscape) featuring mobile action sheets, compact formula bar, cell context menus, quick zoom controls, and mobile Backstage file management.

---

## Master Feature Roadmap (13 Feature Areas Across 4 Stages)

### Stage 1 — Productivity & Document Export
1. **Advanced Paste Special**: Modal and quick dropdown for granular pasting: Formulas, Values, Formats, Column Widths, Comments/Notes, Mathematical Operations (Add, Subtract, Multiply, Divide), Transpose matrix rotation, and Skip Blanks.
2. **Direct PDF Export & Print Report Designer**: Multi-page PDF generation, pagination engine, printable range selection, paper size presets (A3, A4, A5, Letter, Legal), orientation controls, margin presets, custom scaling (Fit to Page, Fit All Columns), headers, footers, and live print preview.
3. **Spreadsheet Template System**: Built-in professional templates (Monthly Personal Budget, Commercial Invoice & Billing, Agile Sprint Tracker, Student Attendance Roster, 5-Year Financial Model) with dynamic schema instantiation.
4. **Custom Keyboard Shortcut Customizer**: Visual shortcut manager with search, category filtering (File, Edit, Navigation, Formatting, Data), conflict detection, key sequence capture, and reset-to-defaults capabilities.

### Stage 2 — Analytics & Data Management
5. **Pivot Table & Dynamic Aggregation Engine**: Interactive field selector, drag-and-drop row/column/value/filter zones, multi-function aggregations (`SUM`, `COUNT`, `AVERAGE`, `MIN`, `MAX`), and dynamic pivot table grid rendering.
6. **Advanced Chart Types**: High-fidelity custom canvas charts supporting Column, Bar, Line, Pie, Area, Doughnut, Scatter, and Combo types, interactive floating selection overlays, resize handles, and configuration dialogs.
7. **Data Form & Column Profiling Inspector**: Automated column data profiling, statistical distribution calculations (mean, median, standard deviation, quartiles), missing value detection, outlier flagging, and structured record inspection.
8. **Dynamic Subtotals & Outline Grouping**: Multi-level hierarchical row and column grouping, expandable/collapsible outline bars, group levels (1, 2, 3+), and automatic subtotal generation with `SUBTOTAL` formula integration.

### Stage 3 — Automation & Calculation Intelligence
9. **Version History & Point-in-Time Restore**: Automatic change journal snapshots, manual named version creation, visual timeline browser, cell-level diff inspection, and non-destructive version restoration.
10. **Goal Seek & What-If Analysis**: Numerical root-finding equation solver (bisection/secant) allowing users to back-calculate an input cell required to reach a specific target value in a dependent formula cell.
11. **Flash Fill & Pattern Recognition**: Heuristic text pattern recognizer that infers transformations from user examples: email splitting, name rearrangement, casing transforms, and telephone/ID mask formatting.

### Stage 4 — Collaboration Readiness & Security
12. **Cell Comments, Threaded Notes & Review Proofing**: Visual sticky notes, corner indicator markers, spell-checking service with personal dictionary, customizable autocorrect replacement rules, and accessibility audit dialog.
13. **Advanced Cell Protection & Password Locking**: Granular cell locking (`isLocked`, `isHidden`), worksheet protection with password verification, permission toggles (select locked, select unlocked, format cells), and workbook structural protection.

---

## Project Structure

```text
GridSheet/
├── android/                           # Native Android platform host (Gradle Kotlin DSL)
│   └── app/
│       ├── build.gradle.kts           # App-level build configuration
│       └── src/main/AndroidManifest.xml
├── web/                               # Modern Web platform host
│   ├── index.html                     # CanvasKit / HTML Web entry point
│   └── manifest.json                  # PWA manifest
├── windows/                           # Native Windows C++/CMake platform runner
├── assets/
│   ├── fonts/                         # Offline bundled typography
│   ├── icons/                         # Application icons and SVG glyphs
│   └── images/                        # Visual branding assets
├── lib/
│   ├── app/                           # App initialization, routes, and themes
│   ├── core/
│   │   ├── commands/                  # Undo/Redo Command pattern implementation
│   │   ├── errors/                    # Spreadsheet error definitions (#DIV/0!, #REF!)
│   │   ├── keyboard/                  # Desktop & custom shortcut dispatcher
│   │   ├── responsive/                # Responsive layout breakpoints and builders
│   │   └── sizing/                    # Dynamic coordinate math & sizing
│   ├── domain/
│   │   ├── analysis/                  # Data profiler & Goal Seek solvers
│   │   ├── chart/                     # Chart models & series extractors
│   │   ├── conditional_format/        # Conditional formatting rule evaluators
│   │   ├── data_tools/                # Flash Fill & data cleaning engines
│   │   ├── formula/                   # Lexer, Pratt parser, DAG, and Evaluator
│   │   ├── history/                   # Version history snapshot models
│   │   ├── outline/                   # Subtotal & outline grouping models
│   │   ├── pivot/                     # Pivot table calculation engine
│   │   ├── print/                     # Page setup & print slice models
│   │   ├── protection/                # Cell & workbook protection models
│   │   ├── workbook/                  # Workbook aggregate model & defined names
│   │   └── worksheet/                 # Worksheet sparse matrix model
│   ├── data/
│   │   ├── persistence/               # Native .gsheet JSON & crash recovery services
│   │   ├── serialization/             # DTO mapping and schema versions
│   │   └── import_export/             # CSV, TSV, and XLSX engines
│   ├── features/
│   │   ├── charts/                    # Chart rendering and configuration dialogs
│   │   ├── conditional_formatting/    # Conditional formatting manager
│   │   ├── data_tools/                # Data cleaning, text-to-columns, goal seek
│   │   ├── file_management/           # Backstage screen, Save As, download dialogs
│   │   ├── formula/                   # In-grid autocomplete and argument helper
│   │   ├── grid/                      # Viewport, CustomPainter, and selection
│   │   ├── history/                   # Version history timeline dialog
│   │   ├── mobile/                    # Mobile app bar, action sheets, bottom navigation
│   │   ├── notes/                     # Cell sticky notes dialogs
│   │   ├── pivot/                     # Pivot table creator and field list dialogs
│   │   ├── print/                     # PDF export and print preview dialogs
│   │   ├── review/                    # Spell check, autocorrect, protection dialogs
│   │   ├── shortcuts/                 # Shortcut customization dialog
│   │   ├── symbols/                   # Unicode symbol picker dialog
│   │   ├── tables/                    # Structured table insertion and styling
│   │   ├── templates/                 # Template gallery modal
│   │   ├── validation/                # Data validation dialogs and rules
│   │   └── workbook/                  # Active workbook screen & ribbon bar
│   └── main.dart                      # Multi-platform entry point
└── test/
    ├── unit/                          # Pure Dart domain, formula & command unit tests
    └── widget/                        # Component, dialog, workflow & responsive tests
```

---

## Getting Started

### Prerequisites

- **Flutter SDK**: 3.47.5+ (channel stable)
- **Dart SDK**: 3.13.4+
- **Android SDK**: 36.0.0+ (for Android builds)
- **Web Browser**: Google Chrome or Microsoft Edge (for Web target)
- **Desktop C++**: Visual Studio 2022 with "Desktop development with C++" workload (for Windows native builds)

### Installation & Setup

1. Install project dependencies:
   ```powershell
   flutter pub get
   ```

2. Verify code formatting and static analysis:
   ```powershell
   dart format --output=none --set-exit-if-changed lib test
   flutter analyze
   ```

3. Run the automated test suite (1,146 passing tests):
   ```powershell
   flutter test
   ```

---

## Multi-Platform Build & Execution

### 1. Android Release Build
Compile an optimized, standalone release APK for mobile devices and tablets:
```powershell
flutter build apk --release
```
- **Output Artifact**: `build/app/outputs/flutter-apk/app-release.apk`
- **Integrity Check**: SHA-1 digest generated alongside in `app-release.apk.sha1`.
- **Permissions**: Clean manifest adhering to least-privilege standards; zero microphone, camera, or sensitive audio permissions.

### 2. Web Release Build
Compile an optimized CanvasKit release bundle for modern browsers:
```powershell
flutter build web --release
```
- **Output Artifact**: `build/web/`
- **Local Testing**:
  ```powershell
  flutter run -d chrome --release
  ```

### 3. Windows Desktop
Run or build natively for Windows:
```powershell
flutter run -d windows
```

---

## Verification & Quality Assurance Summary

- **Automated Tests**: **1,146 / 1,146 passed (100% pass rate)** across pure unit tests, formula engine benchmarks, dialog workflows, and responsive widget test suites.
- **Static Analysis**: `flutter analyze` reports **0 issues** (clean).
- **Code Style**: 100% compliant with standard `dart format`.
- **Responsive Audit**: Validated across 7 standard viewport dimensions (360×800, 390×844, 430×932, 844×390 landscape, 600×960 tablet, 800×1280 tablet, 1366×768 desktop).
- **Security Audit**: Zero hardcoded secrets, API tokens, or hardcoded host paths in production code. Clean Android manifest without microphone or audio permissions.
