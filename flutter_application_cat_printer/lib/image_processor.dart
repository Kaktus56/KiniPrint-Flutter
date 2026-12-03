import 'package:image/image.dart' as img;
import 'dart:async';
import 'dart:ui' as ui;
import 'dart:math' as math;
import 'package:flutter/foundation.dart';

class ProcessedResult {
  final ui.Image? image;
  final Uint8List? packedData;
  ProcessedResult({this.image, this.packedData});
}

class ImageProcessor {
  // --- ISOLATE WRAPPER ---
  static Future<ProcessedResult> processForPreviewIsolate(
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
      Uint8List? maskBytes,
      int maskW,
      int maskH,
      {required int widthPx} 
      ) async {
    
    Uint8List originalBytes = original.getBytes(order: img.ChannelOrder.rgba);

    Map<String, dynamic> params = {
      'originalBytes': originalBytes,
      'origW': original.width,
      'origH': original.height,
      'maskBytes': maskBytes,
      'maskW': maskW,
      'maskH': maskH,
      'brightness': brightness,
      'contrast': contrast,
      'threshold': useDithering ? 128 : threshold, // Dithering always uses threshold 128
      'useDithering': useDithering,
      'isWhiteBg': isWhiteBg,
      'rotation': rotation,
      'scale': scale,
      'invert': invert,
      'blurRadius': blurRadius,
      'sobelWeight': sobelWeight,
      'edgeEnhance': edgeEnhance,
      'offsetX': offsetX,
      'offsetY': offsetY,
      'cropLeft': cropLeft,
      'cropRight': cropRight,
      'cropTop': cropTop,
      'cropBottom': cropBottom,
      'flipH': flipH,
      'flipV': flipV,
      'patternCols': patternCols,
      'patternRows': patternRows,
      'patternSpacing': patternSpacing,
      'widthPx': widthPx,
    };

    // Run off the UI thread
    Map<String, dynamic> result = await compute(_runIsolate, params);

    // Convert packed bytes to ui.Image for display
    ui.Image? uiImage;
    if (result['bytes'] != null) {
      final completer = Completer<ui.Image>();
      ui.decodeImageFromPixels(
        result['bytes'],
        result['width'],
        result['height'],
        ui.PixelFormat.rgba8888,
        completer.complete,
      );
      uiImage = await completer.future;
    }

    return ProcessedResult(
      image: uiImage,
      packedData: result['packedData'],
    );
  }

  // --- ISOLATE ENTRY POINT ---
  static Map<String, dynamic> _runIsolate(Map<String, dynamic> params) {
    img.Image original = img.Image.fromBytes(
      width: params['origW'], 
      height: params['origH'], 
      bytes: params['originalBytes'].buffer, 
      numChannels: 4,
    );

    img.Image? brushMask;
    if (params['maskBytes'] != null) {
      brushMask = img.Image.fromBytes(
        width: params['maskW'], 
        height: params['maskH'], 
        bytes: params['maskBytes'].buffer, 
        numChannels: 4,
      );
    }

    img.Image processed = _processSync(
      original,
      params['brightness'], params['contrast'], params['threshold'],
      params['useDithering'], params['isWhiteBg'], params['rotation'], params['scale'],
      params['invert'], params['blurRadius'], params['sobelWeight'], params['edgeEnhance'],
      params['offsetX'], params['offsetY'],
      params['cropLeft'], params['cropRight'], params['cropTop'], params['cropBottom'],
      params['flipH'], params['flipV'],
      params['patternCols'], params['patternRows'], params['patternSpacing'], 
      brushMask,
      params['widthPx']
    );

    // Pack printer bytes here, off the UI thread
    int bytesPerRow = (processed.width + 7) ~/ 8;
    Uint8List packedBytes = Uint8List(bytesPerRow * processed.height);
    int index = 0;
    for (int y = 0; y < processed.height; y++) {
      for (int x = 0; x < processed.width; x += 8) {
        int byte = 0;
        for (int bit = 0; bit < 8; bit++) {
          if (x + bit < processed.width) {
            final pixel = processed.getPixel(x + bit, y);
            // 128: the image is already binary (0 or 255)
            if (pixel.r < 128) byte |= (1 << bit);
          }
        }
        packedBytes[index++] = byte;
      }
    } 

    return {
      'bytes': processed.getBytes(order: img.ChannelOrder.rgba),
      'width': processed.width,
      'height': processed.height,
      'packedData': packedBytes,
    };
  }

  // --- SYNCHRONOUS PIPELINE ---
  static img.Image _processSync(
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
      img.Image? brushMask,
      int widthPx) {
      
    img.Image rgbaOriginal = original.convert(numChannels: 4);

    // --- CROP ---
    int cLeft = (rgbaOriginal.width * cropLeft).round();
    int cRight = (rgbaOriginal.width * cropRight).round();
    int cTop = (rgbaOriginal.height * cropTop).round();
    int cBottom = (rgbaOriginal.height * cropBottom).round();
    
    int cropW = rgbaOriginal.width - cLeft - cRight;
    int cropH = rgbaOriginal.height - cTop - cBottom;
    
    if (cropW < 10) cropW = 10; 
    if (cropH < 10) cropH = 10;

    if (cLeft > 0 || cRight > 0 || cTop > 0 || cBottom > 0) {
      rgbaOriginal = img.copyCrop(rgbaOriginal, x: cLeft, y: cTop, width: cropW, height: cropH);
    }

    // --- MIRROR ---
    if (flipH) rgbaOriginal = img.flipHorizontal(rgbaOriginal);
    if (flipV) rgbaOriginal = img.flipVertical(rgbaOriginal);

    // --- PATTERN ---
    if (patternCols > 1 || patternRows > 1 || patternSpacing > 0.0) {
      int safeCols = patternCols > 0 ? patternCols : 1;
      int safeRows = patternRows > 0 ? patternRows : 1;
      int spacingPx = patternSpacing.round();

      int gridWidth = (rgbaOriginal.width * safeCols) + (spacingPx * (safeCols - 1));
      int gridHeight = (rgbaOriginal.height * safeRows) + (spacingPx * (safeRows - 1));

      img.Image gridCanvas = img.Image(width: gridWidth, height: gridHeight, numChannels: 4);
      img.fill(gridCanvas, color: img.ColorRgba8(0, 0, 0, 0));

      for (int r = 0; r < safeRows; r++) {
        for (int c = 0; c < safeCols; c++) {
          int posX = c * (rgbaOriginal.width + spacingPx);
          int posY = r * (rgbaOriginal.height + spacingPx);
          img.compositeImage(gridCanvas, rgbaOriginal, dstX: posX, dstY: posY);
        }
      }
      rgbaOriginal = gridCanvas; 
    }

    // --- SCALE ---
    double baseScale = widthPx / rgbaOriginal.width;
    if (baseScale > 1.0) baseScale = 1.0; 

    int targetWidth = (rgbaOriginal.width * baseScale * scale).round();
    int targetHeight = (rgbaOriginal.height * baseScale * scale).round();
    img.Image resized = img.copyResize(rgbaOriginal, width: targetWidth, height: targetHeight);

    // --- ROTATION ---
    img.Image rotated = resized;
    if (rotation != 0) {
      rotated = img.copyRotate(resized, angle: rotation);
    }

    // --- FILTERS ---
    img.Image processed = rotated;
    processed = img.adjustColor(processed, brightness: brightness, contrast: contrast);

    if (blurRadius > 0.1) {
      processed = img.gaussianBlur(processed, radius: blurRadius.toInt());
    }  

    if (edgeEnhance) {
      processed = _applyEdgeEnhance(processed);
    }

    if (sobelWeight > 0.01) {
      // Bitmaper treats HIGH values as ink; we treat LOW (dark) values as ink.
      // Its blend toward a bright-edge map adds ink at edges, which in our
      // polarity means blending toward an INVERTED magnitude. Keep the invert.
      final img.Image edges = _sobelEdgeMask(processed);
      for (int y = 0; y < processed.height; y++) {
        for (int x = 0; x < processed.width; x++) {
          final p = processed.getPixel(x, y);
          final e = edges.getPixel(x, y);
          final int r = (p.r * (1 - sobelWeight) + e.r * sobelWeight).round().clamp(0, 255);
          final int g = (p.g * (1 - sobelWeight) + e.g * sobelWeight).round().clamp(0, 255);
          final int b = (p.b * (1 - sobelWeight) + e.b * sobelWeight).round().clamp(0, 255);
          processed.setPixelRgb(x, y, r, g, b);
        }
      }
    }

    // --- CANVAS ---
    final int bgColor = isWhiteBg ? 255 : 0;
    int canvasHeight = processed.height; 
    img.Image canvas = img.Image(width: widthPx, height: canvasHeight);
    img.fill(canvas, color: img.ColorRgb8(bgColor, bgColor, bgColor));

    int dx = ((widthPx - processed.width) ~/ 2) + offsetX.round();
    int dy = offsetY.round();

    _blitClipped(canvas, processed, dx, dy);

    // --- B&W ---
    img.Image finalProcessed = img.grayscale(canvas);
    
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

    if (invert) {
      finalProcessed = img.invert(finalProcessed);
    }

    // --- BRUSH MASK ---
    if (brushMask != null) {
      img.Image transformedMask = brushMask.clone();

      if (transformedMask.width != original.width || transformedMask.height != original.height) {
        transformedMask = img.copyResize(transformedMask, width: original.width, height: original.height);
      }

      if (cLeft > 0 || cRight > 0 || cTop > 0 || cBottom > 0) {
        transformedMask = img.copyCrop(transformedMask, x: cLeft, y: cTop, width: cropW, height: cropH);
      }

      if (flipH) transformedMask = img.flipHorizontal(transformedMask);
      if (flipV) transformedMask = img.flipVertical(transformedMask);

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

      transformedMask = img.copyResize(transformedMask, width: targetWidth, height: targetHeight);
      if (rotation != 0) {
        transformedMask = img.copyRotate(transformedMask, angle: rotation);
      }

      img.Image maskCanvas = img.Image(width: widthPx, height: canvasHeight, numChannels: 4);
      img.fill(maskCanvas, color: img.ColorRgba8(0, 0, 0, 0));
      
      _blitClipped(maskCanvas, transformedMask, dx, dy);

      img.compositeImage(finalProcessed, maskCanvas);
    }

    return finalProcessed;
  }

  // --- HELPERS ---
  static img.Image _applyEdgeEnhance(img.Image image) {
    img.Image result = image.clone();
    int w = image.width;
    int h = image.height;
    final kernel = [[-1, -1, -1], [-1,  9, -1], [-1, -1, -1]];

    for (int y = 1; y < h - 1; y++) {
      for (int x = 1; x < w - 1; x++) {
        final pCenter = image.getPixel(x, y);
        if (pCenter.a < 128) continue;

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
        result.setPixelRgba(x, y, r.clamp(0, 255), g.clamp(0, 255), b.clamp(0, 255), pCenter.a);
      }
    }
    return result;
  }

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

  static Future<img.Image?> decodeAndResize(Uint8List bytes, {int maxSize = 1024}) async {
    ui.Codec? codec;
    try {
      // Native decoder: fast, handles GIF/PNG/JPEG/WebP/BMP
      // allowUpscaling: false — never enlarge small images
      codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: maxSize,
        allowUpscaling: false,
      );
      final frameInfo = await codec.getNextFrame();
      final uiImage = frameInfo.image;

      final byteData = await uiImage.toByteData(format: ui.ImageByteFormat.rawRgba);
      final w = uiImage.width;
      final h = uiImage.height;

      uiImage.dispose();

      if (byteData == null) return null;

      img.Image decoded = img.Image.fromBytes(
        width: w,
        height: h,
        bytes: byteData.buffer,
        numChannels: 4,
      );

      // Portrait check: shrink again if height still exceeds maxSize
      if (h > maxSize) {
        return img.copyResize(decoded, height: maxSize);
      }

      return decoded;

    } catch (e) {
      debugPrint('Native decoder failed: $e. Falling back to Dart...');

      // Fallback for exotic formats (TIFF, TGA, ...)
      try {
        final decoded = img.decodeImage(bytes);
        if (decoded == null) return null;

        if (decoded.width > maxSize || decoded.height > maxSize) {
          return decoded.width >= decoded.height
              ? img.copyResize(decoded, width: maxSize)
              : img.copyResize(decoded, height: maxSize);
        }
        return decoded;
      } catch (e2) {
        debugPrint('Dart декодер тоже не справился: $e2');
        return null;
      }
    } finally {
      // Release resources even on failure
      codec?.dispose();
    }
  }

  /// Composite [src] onto [dst] at ([dx], [dy]), cropping the overflow AFTER the
  /// offset is applied: panning then reveals previously hidden parts instead of
  /// moving an already centre-cropped strip.
  /// Keeps dstX/dstY non-negative and the source within bounds — compositeImage is
  /// only dependable in that range, which is why the crop must stay.
  static void _blitClipped(img.Image dst, img.Image src, int dx, int dy) {
    final int sx = dx < 0 ? -dx : 0;
    final int sy = dy < 0 ? -dy : 0;
    final int ox = dx < 0 ? 0 : dx;
    final int oy = dy < 0 ? 0 : dy;

    int w = src.width - sx;
    if (w > dst.width - ox) w = dst.width - ox;
    int h = src.height - sy;
    if (h > dst.height - oy) h = dst.height - oy;
    if (w <= 0 || h <= 0) return;

    final img.Image strip = img.copyCrop(src, x: sx, y: sy, width: w, height: h);
    img.compositeImage(dst, strip, dstX: ox, dstY: oy);
  }

  /// Sobel magnitude with Bitmaper's kernels, sqrt and clamp, then INVERTED:
  /// Bitmaper's ink is a high value, ours is a dark one, so an edge must be dark
  /// here to add ink at that pixel. Border pixels keep their original value,
  /// exactly as in Bitmaper.
  static img.Image _sobelEdgeMask(img.Image src) {
    const List<List<int>> gx = [[-1, 0, 1], [-2, 0, 2], [-1, 0, 1]];
    const List<List<int>> gy = [[-1, -2, -1], [0, 0, 0], [1, 2, 1]];
    final img.Image out = src.clone();
    for (int y = 1; y < src.height - 1; y++) {
      for (int x = 1; x < src.width - 1; x++) {
        int sx = 0, sy = 0;
        for (int ky = -1; ky <= 1; ky++) {
          for (int kx = -1; kx <= 1; kx++) {
            final p = src.getPixel(x + kx, y + ky);
            // Luma: Bitmaper works on a single-channel grayscale matrix.
            final int v = (0.299 * p.r + 0.587 * p.g + 0.114 * p.b).round();
            sx += gx[ky + 1][kx + 1] * v;
            sy += gy[ky + 1][kx + 1] * v;
          }
        }
        final int m = math.sqrt(sx * sx + sy * sy).round().clamp(0, 255);
        final int inv = 255 - m;
        out.setPixelRgb(x, y, inv, inv, inv);
      }
    }
    return out;
  }
}