import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:grid_sheet/core/commands/commands.dart';
import 'package:grid_sheet/data/serialization/workbook_serializer.dart';
import 'package:grid_sheet/domain/domain.dart';

void main() {
  // Minimal valid 1x1 RGBA PNG
  final samplePngBytes = Uint8List.fromList(const [
    137,
    80,
    78,
    71,
    13,
    10,
    26,
    10,
    0,
    0,
    0,
    13,
    73,
    72,
    68,
    82, // PNG header + IHDR
    0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137, // 1x1, 8-bit RGBA
    0,
    0,
    0,
    10,
    73,
    68,
    65,
    84,
    120,
    156,
    99,
    0,
    1,
    0,
    0,
    5,
    0,
    1, // IDAT chunk
    13, 10, 45, 180, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130, // IEND chunk
  ]);

  group('SheetPicture Domain & Geometry', () {
    test('Calculates aspect ratio correctly', () {
      final pic = SheetPicture(
        id: 'pic_1',
        bytes: samplePngBytes,
        format: 'png',
        name: 'test.png',
        left: 50.0,
        top: 60.0,
        width: 400.0,
        height: 200.0,
        originalWidth: 800.0,
        originalHeight: 400.0,
      );

      expect(pic.aspectRatio, 2.0);
      expect(pic.width, 400.0);
      expect(pic.height, 200.0);
      expect(pic.name, 'test.png');
    });

    test('copyWith updates properties cleanly', () {
      final original = SheetPicture(
        id: 'pic_1',
        bytes: samplePngBytes,
        format: 'png',
        left: 10.0,
        top: 20.0,
        width: 100.0,
        height: 100.0,
        originalWidth: 100.0,
        originalHeight: 100.0,
      );

      final modified = original.copyWith(
        left: 85.0,
        top: 95.0,
        width: 250.0,
        height: 250.0,
      );

      expect(modified.id, 'pic_1');
      expect(modified.left, 85.0);
      expect(modified.top, 95.0);
      expect(modified.width, 250.0);
      expect(modified.height, 250.0);
      expect(modified.bytes, samplePngBytes);
    });
  });

  group('SheetPicture Commands & Undo/Redo', () {
    late Worksheet sheet;
    late CommandStack commandStack;

    setUp(() {
      sheet = Worksheet(id: 'sheet1', name: 'Sheet1');
      commandStack = CommandStack();
    });

    test(
      'InsertPictureCommand adds picture, undo removes it, redo restores it',
      () {
        final picture = SheetPicture(
          id: 'pic_insert',
          bytes: samplePngBytes,
          format: 'png',
          name: 'logo.png',
          left: 20.0,
          top: 30.0,
          width: 200.0,
          height: 150.0,
          originalWidth: 400.0,
          originalHeight: 300.0,
        );

        final insertCmd = InsertPictureCommand(
          worksheet: sheet,
          picture: picture,
        );
        commandStack.execute(insertCmd);

        expect(sheet.pictures.length, 1);
        expect(sheet.pictures.first.id, 'pic_insert');
        expect(sheet.pictures.first.name, 'logo.png');

        // Undo
        commandStack.undo();
        expect(sheet.pictures.isEmpty, isTrue);

        // Redo
        commandStack.redo();
        expect(sheet.pictures.length, 1);
        expect(sheet.pictures.first.id, 'pic_insert');
      },
    );

    test(
      'DeletePictureCommand deletes picture, undo restores it, redo deletes it',
      () {
        final picture = SheetPicture(
          id: 'pic_del',
          bytes: samplePngBytes,
          format: 'png',
          name: 'to_delete.png',
          left: 40.0,
          top: 40.0,
          width: 180.0,
          height: 120.0,
          originalWidth: 180.0,
          originalHeight: 120.0,
        );

        sheet.addPicture(picture);
        expect(sheet.pictures.length, 1);

        final deleteCmd = DeletePictureCommand(
          worksheet: sheet,
          picture: picture,
        );
        commandStack.execute(deleteCmd);

        expect(sheet.pictures.isEmpty, isTrue);

        // Undo restores picture with full data
        commandStack.undo();
        expect(sheet.pictures.length, 1);
        expect(sheet.pictures.first.id, 'pic_del');
        expect(sheet.pictures.first.bytes, samplePngBytes);

        // Redo re-deletes
        commandStack.redo();
        expect(sheet.pictures.isEmpty, isTrue);
      },
    );

    test('UpdatePictureCommand moves/resizes picture and restores original on undo', () {
      final initial = SheetPicture(
        id: 'pic_upd',
        bytes: samplePngBytes,
        format: 'png',
        left: 10.0,
        top: 10.0,
        width: 100.0,
        height: 100.0,
        originalWidth: 200.0,
        originalHeight: 200.0,
      );

      sheet.addPicture(initial);

      final updated = initial.copyWith(
        left: 150.0,
        top: 200.0,
        width: 300.0,
        height: 300.0,
      );

      final updateCmd = UpdatePictureCommand(
        worksheet: sheet,
        oldPicture: initial,
        newPicture: updated,
      );
      commandStack.execute(updateCmd);

      var current = sheet.getPicture('pic_upd')!;
      expect(current.left, 150.0);
      expect(current.top, 200.0);
      expect(current.width, 300.0);
      expect(current.height, 300.0);

      // Undo restores position & dimensions
      commandStack.undo();
      current = sheet.getPicture('pic_upd')!;
      expect(current.left, 10.0);
      expect(current.top, 10.0);
      expect(current.width, 100.0);
      expect(current.height, 100.0);

      // Redo reapplies
      commandStack.redo();
      current = sheet.getPicture('pic_upd')!;
      expect(current.left, 150.0);
      expect(current.top, 200.0);
    });

    test('Picture operations preserve unrelated cells, tables, and charts', () {
      // Cell
      sheet.setCell(
        Cell.fromInput(const CellCoordinate(0, 0), 'Unrelated Cell'),
      );

      // Chart
      final chart = SheetChart(
        id: 'chart_1',
        type: ChartType.column,
        sourceRange: CellRange.fromBounds(
          topRow: 0,
          bottomRow: 1,
          leftCol: 0,
          rightCol: 1,
        ),
        left: 300.0,
        top: 100.0,
        width: 400.0,
        height: 250.0,
        title: 'Sales',
      );
      sheet.addChart(chart);

      // Picture
      final picture = SheetPicture(
        id: 'pic_preserve',
        bytes: samplePngBytes,
        left: 20.0,
        top: 20.0,
        width: 150.0,
        height: 100.0,
        originalWidth: 150.0,
        originalHeight: 100.0,
      );

      commandStack.execute(
        InsertPictureCommand(worksheet: sheet, picture: picture),
      );
      commandStack.execute(
        UpdatePictureCommand(
          worksheet: sheet,
          oldPicture: picture,
          newPicture: picture.copyWith(left: 50.0),
        ),
      );
      commandStack.execute(
        DeletePictureCommand(worksheet: sheet, picture: picture),
      );
      commandStack.undo();
      commandStack.undo();
      commandStack.undo();

      // Cell untouched
      expect(
        sheet.getCell(const CellCoordinate(0, 0))?.formattedText,
        'Unrelated Cell',
      );
      // Chart untouched
      expect(sheet.charts.length, 1);
      expect(sheet.charts.first.id, 'chart_1');
    });

    test('Multiple pictures coexist on the same worksheet', () {
      final pic1 = SheetPicture(
        id: 'pic_1',
        bytes: samplePngBytes,
        left: 10.0,
        top: 10.0,
        width: 100.0,
        height: 80.0,
        originalWidth: 100.0,
        originalHeight: 80.0,
      );
      final pic2 = SheetPicture(
        id: 'pic_2',
        bytes: samplePngBytes,
        left: 200.0,
        top: 10.0,
        width: 120.0,
        height: 90.0,
        originalWidth: 120.0,
        originalHeight: 90.0,
      );

      sheet.addPicture(pic1);
      sheet.addPicture(pic2);

      expect(sheet.pictures.length, 2);
      expect(sheet.getPicture('pic_1')?.width, 100.0);
      expect(sheet.getPicture('pic_2')?.width, 120.0);

      sheet.removePicture('pic_1');
      expect(sheet.pictures.length, 1);
      expect(sheet.pictures.first.id, 'pic_2');
    });
  });

  group('SheetPicture Persistence (.gsheet round-trip)', () {
    test('Serializes and deserializes pictures in workbook JSON', () {
      final workbook = Workbook.createDefault(title: 'PictureTest.xlsx');
      final sheet = workbook.sheets.first;

      sheet.setCell(Cell.fromInput(const CellCoordinate(0, 0), 'Header'));

      final pic1 = SheetPicture(
        id: 'pic_saved_1',
        bytes: samplePngBytes,
        format: 'png',
        name: 'company_logo.png',
        left: 50.0,
        top: 75.0,
        width: 240.0,
        height: 180.0,
        originalWidth: 480.0,
        originalHeight: 360.0,
      );

      final pic2 = SheetPicture(
        id: 'pic_saved_2',
        bytes: Uint8List.fromList([1, 2, 3, 4, 5]),
        format: 'jpeg',
        name: 'photo.jpg',
        left: 320.0,
        top: 75.0,
        width: 150.0,
        height: 150.0,
        originalWidth: 300.0,
        originalHeight: 300.0,
      );

      sheet.addPicture(pic1);
      sheet.addPicture(pic2);

      // Serialize
      const serializer = WorkbookSerializer();
      final jsonStr = serializer.encode(workbook);

      expect(jsonStr, contains('pic_saved_1'));
      expect(jsonStr, contains('company_logo.png'));
      expect(jsonStr, contains('pic_saved_2'));
      expect(jsonStr, contains('photo.jpg'));

      // Deserialize
      final restored = serializer.decode(jsonStr);
      final restoredSheet = restored.sheets.first;

      expect(restoredSheet.pictures.length, 2);

      final restoredPic1 = restoredSheet.getPicture('pic_saved_1')!;
      expect(restoredPic1.name, 'company_logo.png');
      expect(restoredPic1.format, 'png');
      expect(restoredPic1.left, 50.0);
      expect(restoredPic1.top, 75.0);
      expect(restoredPic1.width, 240.0);
      expect(restoredPic1.height, 180.0);
      expect(restoredPic1.originalWidth, 480.0);
      expect(restoredPic1.originalHeight, 360.0);
      expect(restoredPic1.bytes, samplePngBytes);

      final restoredPic2 = restoredSheet.getPicture('pic_saved_2')!;
      expect(restoredPic2.name, 'photo.jpg');
      expect(restoredPic2.format, 'jpeg');
      expect(restoredPic2.bytes, Uint8List.fromList([1, 2, 3, 4, 5]));
    });
  });
}
