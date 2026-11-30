import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../../../app/state/workbook_state.dart';
import '../../../domain/domain.dart';

/// Service responsible for picking, validating, dimensioning, and inserting pictures.
class PictureService {
  const PictureService._();

  /// Prompts user to pick an image file (PNG, JPG, JPEG, WEBP) using a cross-platform picker,
  /// validates the binary image data, and inserts it onto the active worksheet near the active cell.
  static Future<SheetPicture?> pickAndInsertPicture(WorkbookState state) async {
    try {
      List<PlatformFile> picked = [];
      try {
        picked = await FilePicker.pickFiles(
          dialogTitle: 'Insert Picture',
          type: FileType.custom,
          allowedExtensions: ['png', 'jpg', 'jpeg', 'webp'],
        );
      } catch (e) {
        debugPrint('PictureService: picker exception: $e');
      }

      if (picked.isEmpty) {
        // User cancelled picker
        return null;
      }

      final file = picked.first;
      final bytes = await file.xFile.readAsBytes();
      if (bytes.isEmpty) {
        debugPrint('PictureService: selected file had empty bytes');
        return null;
      }

      return await insertPictureFromBytes(
        state: state,
        bytes: bytes,
        fileName: file.name,
        format: file.extension?.toLowerCase() ?? 'png',
      );
    } catch (e, stack) {
      debugPrint('PictureService: error picking picture: $e\n$stack');
      return null;
    }
  }

  /// Validates [bytes], measures its intrinsic dimensions, calculates layout, and inserts picture.
  static Future<SheetPicture?> insertPictureFromBytes({
    required WorkbookState state,
    required Uint8List bytes,
    String fileName = 'Picture',
    String format = 'png',
  }) async {
    // 1. Measure intrinsic dimensions safely
    double naturalWidth = 200.0;
    double naturalHeight = 150.0;

    try {
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final image = frame.image;
      naturalWidth = image.width.toDouble();
      naturalHeight = image.height.toDouble();
    } catch (e) {
      debugPrint('PictureService: could not decode image dimensions: $e');
      // If image decoding fails, but bytes exist, fall back to default dimensions
    }

    // 2. Compute sensible placement near active cell
    final sheet = state.activeWorksheet;
    final primaryCell = state.selection.primaryCell;

    final cellLeft = sheet.getColumnOffset(primaryCell.col);
    final cellTop = sheet.getRowOffset(primaryCell.row);

    final left = math.max(10.0, cellLeft + 4.0);
    final top = math.max(10.0, cellTop + 4.0);

    // 3. Compute sensible scaled size (default max width 360, maintaining aspect ratio)
    final aspect = naturalHeight > 0 ? naturalWidth / naturalHeight : 1.33;
    final targetWidth = naturalWidth > 360.0
        ? 360.0
        : math.max(60.0, naturalWidth);
    final targetHeight = targetWidth / aspect;

    final picture = SheetPicture(
      id: 'picture_${DateTime.now().microsecondsSinceEpoch}',
      bytes: bytes,
      format: format,
      name: fileName,
      left: left,
      top: top,
      width: targetWidth,
      height: targetHeight,
      originalWidth: naturalWidth,
      originalHeight: naturalHeight,
    );

    state.insertPicture(picture);
    return picture;
  }
}
