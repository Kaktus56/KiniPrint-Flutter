import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

class TextProcessor {
  static Future<img.Image?> generateFromText(String text, double fontSize, TextAlign align) async {
    if (text.isEmpty) return null;

    final TextPainter textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: Colors.black, // Текст всегда черный, фон сделаем сами
          fontSize: fontSize,
          fontFamily: 'Roboto', // Стандартный шрифт
        ),
      ),
      textAlign: align,
      textDirection: TextDirection.ltr,
    );

    // Ширина печати 384px. Оставляем отступы по 8px для красоты.
    textPainter.layout(maxWidth: 368); 

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    
    // Заливаем фон белым (чтобы наши фильтры потом правильно работали)
    canvas.drawRect(
      Rect.fromLTWH(0, 0, 384, textPainter.height + 16), 
      Paint()..color = Colors.white
    );
    
    // Рисуем текст с небольшим отступом
    textPainter.paint(canvas, const Offset(8, 8)); 

    final picture = recorder.endRecording();
    final uiImage = await picture.toImage(384, (textPainter.height + 16).toInt());
    final byteData = await uiImage.toByteData(format: ui.ImageByteFormat.png);
    
    return img.decodeImage(byteData!.buffer.asUint8List());
  }
}