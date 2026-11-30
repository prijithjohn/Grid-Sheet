import 'package:flutter_test/flutter_test.dart';
import 'package:grid_sheet/core/commands/commands.dart';
import 'package:grid_sheet/data/serialization/workbook_serializer.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  group('HyperlinkValidator Tests', () {
    test('Valid web URLs with https:// and http:// are accepted', () {
      expect(HyperlinkValidator.isValidWebUrl('https://flutter.dev'), isTrue);
      expect(
        HyperlinkValidator.isValidWebUrl('http://example.com/path?id=12#frag'),
        isTrue,
      );
      expect(
        HyperlinkValidator.isValidWebUrl('https://sub.domain.org:8080/api/v1'),
        isTrue,
      );
      expect(
        HyperlinkValidator.isValidWebUrl(
          'https://github.com/prijithjohn/Grid-Sheet',
        ),
        isTrue,
      );
    });

    test('Empty or whitespace strings are rejected with clear message', () {
      final res1 = HyperlinkValidator.validate('');
      expect(res1.isValid, isFalse);
      expect(res1.errorMessage, contains('cannot be empty'));

      final res2 = HyperlinkValidator.validate('   ');
      expect(res2.isValid, isFalse);
      expect(res2.errorMessage, contains('cannot be empty'));

      final res3 = HyperlinkValidator.validate('https:// flutter.dev');
      expect(res3.isValid, isFalse);
      expect(res3.errorMessage, contains('whitespace'));
    });

    test(
      'Dangerous schemes (javascript, file, data, blob) are strictly rejected',
      () {
        final dangerous = [
          'javascript:alert("XSS")',
          'data:text/html,<script>alert(1)</script>',
          'file:///C:/Windows/System32/calc.exe',
          'file:///etc/passwd',
          'blob:http://example.com/uuid',
          'about:blank',
          'vbscript:msgbox',
        ];

        for (final url in dangerous) {
          final res = HyperlinkValidator.validate(url);
          expect(res.isValid, isFalse, reason: 'Failed for: $url');
          expect(
            res.errorMessage,
            anyOf(contains('forbidden'), contains('Only web links')),
          );
        }
      },
    );

    test(
      'Missing protocol or missing host is rejected with helpful guidance',
      () {
        final res1 = HyperlinkValidator.validate('google.com');
        expect(res1.isValid, isFalse);
        expect(res1.errorMessage, contains('valid web protocol'));

        final res2 = HyperlinkValidator.validate('https://');
        expect(res2.isValid, isFalse);
        expect(res2.errorMessage, contains('domain name or host'));
      },
    );
  });

  group('CellHyperlink Domain Model & Serialization', () {
    test('CellHyperlink initializes, equality checks, and copyWith works', () {
      const link1 = CellHyperlink(
        coordinate: CellCoordinate(2, 3),
        url: 'https://flutter.dev',
        tooltip: 'Flutter Documentation',
      );

      const link2 = CellHyperlink(
        coordinate: CellCoordinate(2, 3),
        url: 'https://flutter.dev',
        tooltip: 'Flutter Documentation',
      );

      expect(link1, equals(link2));
      expect(link1.hashCode, equals(link2.hashCode));

      final updated = link1.copyWith(url: 'https://dart.dev', tooltip: 'Dart');
      expect(updated.url, 'https://dart.dev');
      expect(updated.tooltip, 'Dart');
      expect(updated.coordinate, const CellCoordinate(2, 3));
    });

    test('JSON round-trip preserves all hyperlink properties', () {
      const link = CellHyperlink(
        coordinate: CellCoordinate(4, 1),
        url: 'https://github.com',
        tooltip: 'Grid Sheet Repo',
      );

      final json = link.toJson();
      final decoded = CellHyperlink.fromJson(json);

      expect(decoded.coordinate.row, 4);
      expect(decoded.coordinate.col, 1);
      expect(decoded.url, 'https://github.com');
      expect(decoded.tooltip, 'Grid Sheet Repo');
      expect(decoded, equals(link));
    });

    test('WorkbookSerializer correctly saves and loads hyperlinks with backward compatibility', () {
      final sheet = Worksheet(id: 'sheet1', name: 'Sheet1');
      sheet.setCell(
        Cell.fromInput(const CellCoordinate(0, 0), 'Grid Sheet Home'),
      );
      sheet.setHyperlink(
        const CellHyperlink(
          coordinate: CellCoordinate(0, 0),
          url: 'https://github.com/prijithjohn/Grid-Sheet',
          tooltip: 'Official GitHub Repository',
        ),
      );

      final wb = Workbook(
        id: 'wb1',
        title: 'HyperlinkTest.gsheet',
        initialSheets: [sheet],
      );

      const serializer = WorkbookSerializer();
      final encodedJson = serializer.encode(wb);

      expect(encodedJson, contains('"hyperlinks"'));
      expect(
        encodedJson,
        contains('https://github.com/prijithjohn/Grid-Sheet'),
      );
      expect(encodedJson, contains('Official GitHub Repository'));

      final loadedWb = serializer.decode(encodedJson);
      final loadedSheet = loadedWb.sheets.first;

      expect(loadedSheet.hyperlinks.length, 1);
      final loadedLink = loadedSheet.getHyperlink(const CellCoordinate(0, 0));
      expect(loadedLink, isNotNull);
      expect(loadedLink!.url, 'https://github.com/prijithjohn/Grid-Sheet');
      expect(loadedLink.tooltip, 'Official GitHub Repository');

      // Backward compatibility: loading JSON without 'hyperlinks' parses cleanly
      final legacyJson = '''
      {
        "schemaVersion": 1,
        "version": 1,
        "workbook": {
          "id": "legacy_wb",
          "title": "Legacy.gsheet",
          "activeSheet": 0,
          "sheets": [
            {
              "id": "s1",
              "name": "LegacySheet",
              "cells": [{"r": 0, "c": 0, "v": "Old Data"}]
            }
          ]
        }
      }
      ''';

      final legacyWb = serializer.decode(legacyJson);
      expect(legacyWb.sheets.first.hyperlinks, isEmpty);
    });
  });

  group('Hyperlink Commands & Undo/Redo Workflow', () {
    test('SetHyperlinkCommand inserts, undos, and redos hyperlink with text and style', () {
      final sheet = Worksheet(id: 's1', name: 'Sheet1');
      const coord = CellCoordinate(1, 1);
      final oldCell = Cell.fromInput(coord, 'Click here');
      sheet.setCell(oldCell);

      final newCell = Cell.fromInput(
        coord,
        'Flutter Home',
        style: const CellStyle(textColor: 0xFF0563C1, isUnderline: true),
      );
      const newLink = CellHyperlink(
        coordinate: coord,
        url: 'https://flutter.dev',
        tooltip: 'Go to Flutter',
      );

      final cmd = SetHyperlinkCommand(
        worksheet: sheet,
        coordinate: coord,
        oldCell: oldCell,
        newCell: newCell,
        oldHyperlink: null,
        newHyperlink: newLink,
      );

      // Execute insert
      cmd.execute();
      expect(sheet.getCell(coord)!.rawInput, 'Flutter Home');
      expect(sheet.getCell(coord)!.style.isUnderline, isTrue);
      expect(sheet.getCell(coord)!.style.textColor, 0xFF0563C1);
      expect(sheet.getHyperlink(coord), equals(newLink));

      // Undo insert
      cmd.undo();
      expect(sheet.getCell(coord)!.rawInput, 'Click here');
      expect(sheet.getCell(coord)!.style.isUnderline, isFalse);
      expect(sheet.getHyperlink(coord), isNull);

      // Redo insert
      cmd.execute();
      expect(sheet.getCell(coord)!.rawInput, 'Flutter Home');
      expect(sheet.getHyperlink(coord), equals(newLink));
    });

    test('SetHyperlinkCommand removes hyperlink without losing display text, with undo/redo', () {
      final sheet = Worksheet(id: 's1', name: 'Sheet1');
      const coord = CellCoordinate(0, 0);
      final oldCell = Cell.fromInput(
        coord,
        'Documentation',
        style: const CellStyle(textColor: 0xFF0563C1, isUnderline: true),
      );
      sheet.setCell(oldCell);

      const oldLink = CellHyperlink(coordinate: coord, url: 'https://dart.dev');
      sheet.setHyperlink(oldLink);

      // Remove link: keep "Documentation" text, revert blue/underline style
      final newCell = oldCell.copyWith(
        style: const CellStyle(textColor: 0xFF202124, isUnderline: false),
      );

      final removeCmd = SetHyperlinkCommand(
        worksheet: sheet,
        coordinate: coord,
        oldCell: oldCell,
        newCell: newCell,
        oldHyperlink: oldLink,
        newHyperlink: null,
      );

      // Execute remove
      removeCmd.execute();
      expect(sheet.getCell(coord)!.rawInput, 'Documentation'); // text retained!
      expect(sheet.getCell(coord)!.style.isUnderline, isFalse);
      expect(sheet.getHyperlink(coord), isNull); // link removed!

      // Undo remove
      removeCmd.undo();
      expect(sheet.getCell(coord)!.rawInput, 'Documentation');
      expect(sheet.getCell(coord)!.style.isUnderline, isTrue);
      expect(sheet.getHyperlink(coord), equals(oldLink)); // link restored!

      // Redo remove
      removeCmd.execute();
      expect(sheet.getHyperlink(coord), isNull);
    });
  });
}
