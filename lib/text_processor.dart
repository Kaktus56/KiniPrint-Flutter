import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

class TextProcessor {
  static Future<img.Image?> generateFromText(String text, double fontSize, TextAlign align, {required int widthPx}) async {
    if (text.isEmpty) return null;

    final TextPainter textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: Colors.black,
          fontSize: fontSize,
          fontFamily: 'Roboto',
        ),
      ),
      textAlign: align,
      textDirection: TextDirection.ltr,
    );

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Canvas is always the full raster width, so alignment works
    const double padding = 8; // typographic margin (~1 mm at 203 dpi), not protocol-derived
    final int canvasWidth = widthPx;
    final double contentWidth = canvasWidth - padding * 2;

    // Canvas width comes from the protocol; small margin for looks
    textPainter.layout(minWidth: contentWidth, maxWidth: contentWidth);
    final int canvasHeight = (textPainter.height + padding * 2).ceil();
    
    // White background: the filter pipeline expects it
    canvas.drawRect(
      Rect.fromLTWH(0, 0, canvasWidth.toDouble(), canvasHeight.toDouble()), 
      Paint()..color = Colors.white
    );
    
    textPainter.paint(canvas, Offset(padding, padding)); 

    final picture = recorder.endRecording();
    final uiImage = await picture.toImage(canvasWidth, canvasHeight);    
    final byteData = await uiImage.toByteData(format: ui.ImageByteFormat.rawRgba);

    uiImage.dispose(); 
    picture.dispose();

    if (byteData == null) return null;

    // Build img.Image directly from the pixel bytes
    return img.Image.fromBytes(
      width: canvasWidth, 
      height: canvasHeight, 
      bytes: byteData.buffer, 
      numChannels: 4,
    );
  }
}