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
    textPainter.layout(minWidth: 368, maxWidth: 368);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // ВАЖНО: Холст ВСЕГДА 384 пикселя в ширину, чтобы выравнивание работало корректно
    int canvasWidth = 384; 
    int canvasHeight = (textPainter.height + 16).toInt();
    
    // Заливаем фон белым (чтобы наши фильтры потом правильно работали)
    canvas.drawRect(
      Rect.fromLTWH(0, 0, canvasWidth.toDouble(), canvasHeight.toDouble()), 
      Paint()..color = Colors.white
    );
    
    // Рисуем текст с небольшим отступом
    textPainter.paint(canvas, const Offset(8, 8)); 

    final picture = recorder.endRecording();
    final uiImage = await picture.toImage(canvasWidth, canvasHeight);    
    final byteData = await uiImage.toByteData(format: ui.ImageByteFormat.rawRgba);

    uiImage.dispose(); 
    picture.dispose();

    if (byteData == null) return null;

    //return img.decodeImage(byteData!.buffer.asUint8List());
    // Собираем img.Image напрямую из байтов памяти
    return img.Image.fromBytes(
      width: canvasWidth, 
      height: canvasHeight, 
      bytes: byteData.buffer, 
      numChannels: 4,
    );
  }
}