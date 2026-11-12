import 'package:image/image.dart' as img;
import 'dart:async';
import 'dart:ui' as ui;

class ImageProcessor {
  static Future<List<int>> getPackedData(img.Image image, int threshold) async {
    List<int> packedBytes = [];
    for (int y = 0; y < image.height; y++) {
      for (int x = 0; x < image.width; x += 8) {
        int byte = 0;
        for (int bit = 0; bit < 8; bit++) {
          if (x + bit < image.width) {
            final pixel = image.getPixel(x + bit, y);
            // LSB first (как мы выяснили, для этого принтера это работает)
            if (pixel.r < threshold) byte |= (1 << bit);
          }
        }
        packedBytes.add(byte);
      }
    }
    return packedBytes;
  }

  static Future<img.Image> processForPreview(
      img.Image original, 
      double brightness, 
      double contrast, 
      int threshold, 
      bool useDithering, 
      bool isWhiteBg, 
      double rotation, 
      double scale,
      bool invert,
      double blurRadius,
      double sobelWeight) async {
      
    img.Image rgbaOriginal = original.convert(numChannels: 4);

    // Поворот
    img.Image rotated = rgbaOriginal;
    if (rotation != 0) {
      rotated = img.copyRotate(rgbaOriginal, angle: rotation);
    }

    // Масштабирование
    int targetWidth = (384 * scale).round();
    int targetHeight = (rotated.height * targetWidth / rotated.width).round();
    img.Image resized = img.copyResize(rotated, width: targetWidth, height: targetHeight);
    
    // Обрезаем картинку если она больше 384px.
    int cropX = 0;
    int cropWidth = targetWidth;
    if (targetWidth > 384) {
      cropX = (targetWidth - 384) ~/ 2;
      cropWidth = 384;
    }
    img.Image cropped = img.copyCrop(resized, x: cropX, y: 0, width: cropWidth, height: targetHeight);

    // --- ПРИМЕНЯЕМ ФИЛЬТРЫ К САМОЙ КАРТИНКЕ (до наложения на фон) ---
    img.Image processed = cropped;
    
    // Инверсия (до яркости и контраста)
    if (invert) {
      processed = img.invert(processed);
    }
    
    // Яркость и Контраст
    processed = img.adjustColor(processed, brightness: brightness, contrast: contrast);
    
    // Размытие (Gaussian Blur)
    if (blurRadius > 0.1) {
      processed = img.gaussianBlur(processed, radius: blurRadius.toInt());
    }  

    // Контуры (Sobel)
    if (sobelWeight > 0.01) {
      img.Image edges = img.sobel(processed);

      // ИНВЕРТИРУЕМ контуры, чтобы линии были черными, а фон белым
      edges = img.invert(edges); 

      // Смешиваем оригинал и контуры
      for (int y = 0; y < processed.height; y++) {
        for (int x = 0; x < processed.width; x++) {
          final p = processed.getPixel(x, y);
          final e = edges.getPixel(x, y);
          int r = (p.r * (1 - sobelWeight) + e.r * sobelWeight).round().clamp(0, 255);
          int g = (p.g * (1 - sobelWeight) + e.g * sobelWeight).round().clamp(0, 255);
          int b = (p.b * (1 - sobelWeight) + e.b * sobelWeight).round().clamp(0, 255);
          processed.setPixelRgb(x, y, r, g, b);
        }
      }
    }

    // Создаем холст 384px и накладываем на него изображение
    final int bgColor = isWhiteBg ? 255 : 0;

    int canvasHeight = targetHeight;
    img.Image canvas = img.Image(width: 384, height: canvasHeight);
    // Заливаем фон (белым или черным)
    img.fill(canvas, color: img.ColorRgb8(bgColor, bgColor, bgColor));

    // Центрируем изображение на холсте (по горизонтали и вертикали)
    int dx = (384 - cropWidth) ~/ 2;
    int dy = 0;
        // Накладываем картинку с учетом прозрачности
    img.compositeImage(canvas, processed, dstX: dx, dstY: dy);
    
    // --- ФИНАЛЬНАЯ ОБРАБОТКА ХОЛСТА ---
    img.Image finalProcessed = canvas;

    // В оттенки серого
    finalProcessed = img.grayscale(finalProcessed);
    
    // Бинаризация (Дизеринг или Порог)
    if (useDithering) {
      // Используем наш собственный надежный алгоритм
      finalProcessed = _floydSteinbergDither(finalProcessed);
    } else {
      for (int y = 0; y < finalProcessed.height; y++) {
        for (int x = 0; x < finalProcessed.width; x++) {
          final p = finalProcessed.getPixel(x, y);
          final val = p.r < threshold ? 0 : 255;
          finalProcessed.setPixelRgb(x, y, val, val, val);
        }
      }
    }
    return finalProcessed;
  }

  // Ручная реализация дизеринга Флойда-Стейнберга
  static img.Image _floydSteinbergDither(img.Image image) {
    int w = image.width;
    int h = image.height;
    for (int y = 0; y < h; y++) {
      for (int x = 0; x < w; x++) {
        final p = image.getPixel(x, y);
        int oldPixel = p.r.toInt();
        int newPixel = oldPixel < 128 ? 0 : 255;
        int error = oldPixel - newPixel;
        
        image.setPixelRgb(x, y, newPixel, newPixel, newPixel);

        // Распределяем ошибку на соседние пиксели
        if (x + 1 < w) {
          final q = image.getPixel(x + 1, y);
          int val = (q.r + error * 7 / 16).round().clamp(0, 255);
          image.setPixelRgb(x + 1, y, val, val, val);
        }
        if (x - 1 >= 0 && y + 1 < h) {
          final q = image.getPixel(x - 1, y + 1);
          int val = (q.r + error * 3 / 16).round().clamp(0, 255);
          image.setPixelRgb(x - 1, y + 1, val, val, val);
        }
        if (y + 1 < h) {
          final q = image.getPixel(x, y + 1);
          int val = (q.r + error * 5 / 16).round().clamp(0, 255);
          image.setPixelRgb(x, y + 1, val, val, val);
        }
        if (x + 1 < w && y + 1 < h) {
          final q = image.getPixel(x + 1, y + 1);
          int val = (q.r + error * 1 / 16).round().clamp(0, 255);
          image.setPixelRgb(x + 1, y + 1, val, val, val);
        }
      }
    }
    return image;
  }

  static Future<ui.Image> toUiImage(img.Image image) {
    final completer = Completer<ui.Image>();
    // Берем сырые RGBA пиксели и отдаем движку Flutter
    final bytes = image.getBytes(order: img.ChannelOrder.rgba);
    ui.decodeImageFromPixels(
      bytes,
      image.width,
      image.height,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    return completer.future;
  }

}