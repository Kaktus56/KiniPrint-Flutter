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
      double sobelWeight,
      bool edgeEnhance,
      double offsetX,
      double offsetY,
      double cropLeft,
      double cropRight,
      double cropTop,
      double cropBottom,
      bool flipH,
      bool flipV,
      int patternCols,
      int patternRows,
      double patternSpacing,
      img.Image? brushMask
      ) async {
      
    img.Image rgbaOriginal = original.convert(numChannels: 4);

    // --- КРОП (Обрезка) ---
    int cLeft = (rgbaOriginal.width * cropLeft).round();
    int cRight = (rgbaOriginal.width * cropRight).round();
    int cTop = (rgbaOriginal.height * cropTop).round();
    int cBottom = (rgbaOriginal.height * cropBottom).round();
    
    int cropW = rgbaOriginal.width - cLeft - cRight;
    int cropH = rgbaOriginal.height - cTop - cBottom;
    
    // Защита от отрицательных размеров
    if (cropW < 10) cropW = 10; 
    if (cropH < 10) cropH = 10;

    if (cLeft > 0 || cRight > 0 || cTop > 0 || cBottom > 0) {
      rgbaOriginal = img.copyCrop(rgbaOriginal, x: cLeft, y: cTop, width: cropW, height: cropH);
    }

    // --- ОТРАЖЕНИЕ (Mirror) ---
    if (flipH) rgbaOriginal = img.flipHorizontal(rgbaOriginal);
    if (flipV) rgbaOriginal = img.flipVertical(rgbaOriginal);

    // --- ПАТТЕРН (СЕТКА) ---
    if (patternCols > 1 || patternRows > 1 || patternSpacing > 0.0) {
      int safeCols = patternCols > 0 ? patternCols : 1;
      int safeRows = patternRows > 0 ? patternRows : 1;
      int spacingPx = patternSpacing.round();

      // Вычисляем размер новой сетки
      int gridWidth = (rgbaOriginal.width * safeCols) + (spacingPx * (safeCols - 1));
      int gridHeight = (rgbaOriginal.height * safeRows) + (spacingPx * (safeRows - 1));

      // Создаем прозрачный холст для сетки
      img.Image gridCanvas = img.Image(width: gridWidth, height: gridHeight, numChannels: 4);
      img.fill(gridCanvas, color: img.ColorRgba8(0, 0, 0, 0)); // Полностью прозрачный

      for (int r = 0; r < safeRows; r++) {
        for (int c = 0; c < safeCols; c++) {
          int posX = c * (rgbaOriginal.width + spacingPx);
          int posY = r * (rgbaOriginal.height + spacingPx);
          // Копируем оригинал в нужную ячейку
          img.compositeImage(gridCanvas, rgbaOriginal, dstX: posX, dstY: posY);
        }
      }
      
      // Заменяем оригинал на нашу сетку. 
      // Дальше алгоритм (скейл, поворот, фильтры) будет работать уже с сеткой целиком.
      rgbaOriginal = gridCanvas; 
    }

    // --- ВЫЧИСЛЯЕМ БАЗОВЫЙ МАСШТАБ ---
    // Нам нужно сжать картинку так, чтобы при scale = 1.0 она влезала в 384 пикселя.
    double baseScale = 384.0 / rgbaOriginal.width;
    // Если картинка изначально маленькая (например, текст 384px), мы её НЕ растягиваем.
    if (baseScale > 1.0) baseScale = 1.0; 

     // Итоговый размер
    int targetWidth = (rgbaOriginal.width * baseScale * scale).round();
    int targetHeight = (rgbaOriginal.height * baseScale * scale).round();

    // --- МАСШТАБИРУЕМ ---
    img.Image resized = img.copyResize(rgbaOriginal, width: targetWidth, height: targetHeight);

    // --- ПОВОРАЧИВАЕМ ---
    img.Image rotated = resized;
    if (rotation != 0) {
      rotated = img.copyRotate(resized, angle: rotation);
    }

    // --- ПРИМЕНЯЕМ ФИЛЬТРЫ К ХОЛСТУ (до наложения) ---
    img.Image processed = rotated;
    
    // Яркость и Контраст
    processed = img.adjustColor(processed, brightness: brightness, contrast: contrast);

    // Размытие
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

    if (edgeEnhance) {
      processed = _applyEdgeEnhance(processed);
    }

    // --- СОЗДАЕМ ХОЛСТ И ЦЕНТРИРУЕМ ---
    final int bgColor = isWhiteBg ? 255 : 0;

    // Высота холста равна высоте повернутой картинки. Ширина всегда 384.
    int canvasHeight = processed.height; 
    img.Image canvas = img.Image(width: 384, height: canvasHeight);
    img.fill(canvas, color: img.ColorRgb8(bgColor, bgColor, bgColor));

    // Вычисляем координаты с учетом сдвига (Moving)
    int dx = ((384 - processed.width) ~/ 2) + offsetX.round();
    int dy = offsetY.round();
    //img.Image finalImage = processed;

    if (processed.width > 384) {
      // Если картинка шире 384px (зум или поворот), аккуратно обрезаем её по центру
      int cropX = (processed.width - 384) ~/ 2;
      processed = img.copyCrop(processed, x: cropX, y: 0, width: 384, height: processed.height);
      dx = 0 + offsetX.round(); // Обрезанная картинка ровно 384px, ставим в 0
    }

    // Накладываем картинку на холст
    img.compositeImage(canvas, processed, dstX: dx, dstY: dy);
    
    // --- ФИНАЛЬНАЯ ОБРАБОТКА (Ч/Б) ---
    // Переводим в оттенки серого
    img.Image finalProcessed = img.grayscale(canvas);
    
    // Бинаризация
    if (useDithering) {
      finalProcessed = _floydSteinbergDither(finalProcessed);
    } else {
      for (int y = 0; y < finalProcessed.height; y++) {
        for (int x = 0; x < finalProcessed.width; x++) {
          final p = finalProcessed.getPixel(x, y);
          if (p.a > 128) { 
            final val = p.r < threshold ? 0 : 255;
            finalProcessed.setPixelRgb(x, y, val, val, val);
          }
        }
      }
    }

    // Инверсия
    if (invert) {
      finalProcessed = img.invert(finalProcessed);
    }

    // --- НАКЛАДЫВАЕМ МАСКУ КИСТИ ---
    if (brushMask != null) {
      img.Image transformedMask = brushMask.clone();

      // Масштабируем до размера оригинала
      if (transformedMask.width != original.width || transformedMask.height != original.height) {
        transformedMask = img.copyResize(transformedMask, width: original.width, height: original.height);
      }

      // Применяем Кроп
      if (cLeft > 0 || cRight > 0 || cTop > 0 || cBottom > 0) {
        transformedMask = img.copyCrop(transformedMask, x: cLeft, y: cTop, width: cropW, height: cropH);
      }

      // Применяем Отражение
      if (flipH) transformedMask = img.flipHorizontal(transformedMask);
      if (flipV) transformedMask = img.flipVertical(transformedMask);

      // Применяем Паттерн
      if (patternCols > 1 || patternRows > 1 || patternSpacing > 0.0) {
        int safeCols = patternCols > 0 ? patternCols : 1;
        int safeRows = patternRows > 0 ? patternRows : 1;
        int spacingPx = patternSpacing.round();
        int gridWidth = (transformedMask.width * safeCols) + (spacingPx * (safeCols - 1));
        int gridHeight = (transformedMask.height * safeRows) + (spacingPx * (safeRows - 1));

        img.Image gridMask = img.Image(width: gridWidth, height: gridHeight, numChannels: 4);
        img.fill(gridMask, color: img.ColorRgba8(0, 0, 0, 0));

        for (int r = 0; r < safeRows; r++) {
          for (int c = 0; c < safeCols; c++) {
            int posX = c * (transformedMask.width + spacingPx);
            int posY = r * (transformedMask.height + spacingPx);
            img.compositeImage(gridMask, transformedMask, dstX: posX, dstY: posY);
          }
        }
        transformedMask = gridMask;
      }

      // Масштабируем и поворачиваем
      transformedMask = img.copyResize(transformedMask, width: targetWidth, height: targetHeight);
      if (rotation != 0) {
        transformedMask = img.copyRotate(transformedMask, angle: rotation);
      }

      // Накладываем на холст 384px (с учетом центрирования)
      img.Image maskCanvas = img.Image(width: 384, height: canvasHeight, numChannels: 4);
      img.fill(maskCanvas, color: img.ColorRgba8(0, 0, 0, 0)); // Прозрачный
      
      img.Image croppedMask = transformedMask;
      if (transformedMask.width > 384) {
        int maskCropX = (transformedMask.width - 384) ~/ 2;
        croppedMask = img.copyCrop(transformedMask, x: maskCropX, y: 0, width: 384, height: transformedMask.height);
      }
      img.compositeImage(maskCanvas, croppedMask, dstX: dx, dstY: dy);

      // Финальный композит: накладываем маску поверх отфильтрованной картинки
      img.compositeImage(finalProcessed, maskCanvas);
    }

    return finalProcessed;
  }

  // Ручная реализация усиления краев (Sharpen)
  static img.Image _applyEdgeEnhance(img.Image image) {
    img.Image result = image.clone();
    int w = image.width;
    int h = image.height;
    final kernel = [
      [-1, -1, -1],
      [-1,  9, -1],
      [-1, -1, -1]
    ];

    for (int y = 1; y < h - 1; y++) {
      for (int x = 1; x < w - 1; x++) {
        final pCenter = image.getPixel(x, y);
        if (pCenter.a < 128) continue; // Пропускаем прозрачные пиксели (для сетки)

        int r = 0, g = 0, b = 0;
        for (int ky = -1; ky <= 1; ky++) {
          for (int kx = -1; kx <= 1; kx++) {
            final p = image.getPixel(x + kx, y + ky);
            int weight = kernel[ky + 1][kx + 1];
            r += p.r.toInt() * weight;
            g += p.g.toInt() * weight;
            b += p.b.toInt() * weight;
          }
        }
        
        result.setPixelRgba(
          x, y, 
          r.clamp(0, 255), 
          g.clamp(0, 255), 
          b.clamp(0, 255), 
          pCenter.a
        );
      }
    }
    return result;
  }

  // Ручная реализация дизеринга Флойда-Стейнберга
  static img.Image _floydSteinbergDither(img.Image image) {
    int w = image.width;
    int h = image.height;
    for (int y = 0; y < h; y++) {
      for (int x = 0; x < w; x++) {
        final p = image.getPixel(x, y);
        if (p.a < 128) continue;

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