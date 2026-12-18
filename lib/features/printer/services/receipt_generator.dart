import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

class ReceiptLine {
  final String text;
  final bool isUrdu;
  final bool bold;
  final double fontSize;
  final TextAlign alignment;

  const ReceiptLine({
    required this.text,
    this.isUrdu = false,
    this.bold = false,
    this.fontSize = 24,
    this.alignment = TextAlign.left,
  });
}

class ReceiptGenerator {
  ReceiptGenerator._();

  static const int width58mm = 384;
  static const int width80mm = 576;

  /// Generates ESC/POS raster image bytes for a receipt.
  ///
  /// [paperWidthMm] must be 58 or 80.
  /// Set [isUrdu] on individual lines that need RTL Urdu rendering.
  static Future<Uint8List> generate({
    required List<ReceiptLine> lines,
    required int paperWidthMm,
  }) async {
    if (paperWidthMm != 58 && paperWidthMm != 80) {
      throw ArgumentError('Paper width must be 58mm or 80mm.');
    }

    if (lines.isEmpty) {
      throw ArgumentError('Receipt cannot be empty.');
    }

    final width = paperWidthMm == 58 ? width58mm : width80mm;
    const horizontalPadding = 12.0;
    final contentWidth = width - (horizontalPadding * 2);

    final painters = <TextPainter>[];
    var totalHeight = 12.0;

    for (final line in lines) {
      final painter = TextPainter(
        text: TextSpan(
          text: line.text,
          style: TextStyle(
            fontFamily: line.isUrdu ? 'NotoNaskhArabic' : null,
            fontSize: line.fontSize,
            fontWeight: line.bold ? FontWeight.bold : FontWeight.normal,
            color: const ui.Color(0xFF000000),
            height: 1.25,
          ),
        ),
        textDirection: line.isUrdu ? TextDirection.rtl : TextDirection.ltr,
        textAlign: line.alignment,
      );

      painter.layout(maxWidth: contentWidth);

      painters.add(painter);
      totalHeight += painter.height + 5;
    }

    totalHeight += 12;

    final height = totalHeight.ceil();

    if (height > 65535) {
      throw ArgumentError('Receipt is too long to print.');
    }

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);

    final backgroundPaint = ui.Paint()..color = const ui.Color(0xFFFFFFFF);

    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      backgroundPaint,
    );

    var currentY = 12.0;

    for (final painter in painters) {
      painter.paint(canvas, ui.Offset(horizontalPadding, currentY));

      currentY += painter.height + 5;
    }

    final picture = recorder.endRecording();

    final renderedImage = await picture.toImage(width, height);

    final imageData = await renderedImage.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );

    if (imageData == null) {
      renderedImage.dispose();
      throw StateError('Could not render receipt image.');
    }

    final pixels = imageData.buffer.asUint8List();
    final widthBytes = (width + 7) ~/ 8;

    final rasterData = Uint8List(widthBytes * height);

    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final pixelIndex = (y * width + x) * 4;

        final red = pixels[pixelIndex];
        final green = pixels[pixelIndex + 1];
        final blue = pixels[pixelIndex + 2];

        final luminance = (red * 299 + green * 587 + blue * 114) ~/ 1000;

        if (luminance < 160) {
          final byteIndex = y * widthBytes + (x ~/ 8);
          final bitPosition = 7 - (x % 8);

          rasterData[byteIndex] |= 1 << bitPosition;
        }
      }
    }

    renderedImage.dispose();

    final output = BytesBuilder();

    // Initialize printer.
    output.add([0x1B, 0x40]);

    // Center the raster image.
    output.add([0x1B, 0x61, 0x01]);

    // GS v 0 - Print raster bit image.
    output.add([
      0x1D,
      0x76,
      0x30,
      0x00,
      widthBytes & 0xFF,
      (widthBytes >> 8) & 0xFF,
      height & 0xFF,
      (height >> 8) & 0xFF,
    ]);

    output.add(rasterData);

    // Feed paper after receipt.
    output.add([0x0A, 0x0A, 0x0A]);

    return output.takeBytes();
  }
}
