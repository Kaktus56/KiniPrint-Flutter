import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'dart:typed_data';
import 'dart:math' as math;

class BrushProcessor {
  img.Image? _mask;
  Uint8List? _cachedBytes;

  int _width = 0;
  int _height = 0;

  List<Offset> currentStroke = [];
  
  bool isEnabled = false;
  bool isLocked = false;
  bool isEraser = false;
  bool colorIsBlack = true;
  double size = 5.0; 

  void init(int width, int height) {
    // Только запоминаем размеры. Маску создадим при первом штрихе.
    if (_width != width || _height != height) {
      _width = width;
      _height = height;
      _mask = null;
      _cachedBytes = null;
      currentStroke.clear();
    }
    /*if (_width == width && _height == height && _mask != null) return;
    _width = width;
    _height = height;
    _mask = img.Image(width: width, height: height, numChannels: 4);
    img.fill(_mask!, color: img.ColorRgba8(0, 0, 0, 0));
    _cachedBytes = null;
    currentStroke.clear();
    */
  }

  // Убедимся, что маска существует
  void _ensureMask() {
    if (_mask == null) {
      _mask = img.Image(width: _width, height: _height, numChannels: 4);
      img.fill(_mask!, color: img.ColorRgba8(0, 0, 0, 0));
    }
  }

  //img.Image? get mask => _mask;

  img.Image? get mask {
    _ensureMask();
    return _mask;
  }

  void clear() {
    if (_mask != null) {
      img.fill(_mask!, color: img.ColorRgba8(0, 0, 0, 0));
    }
    _cachedBytes = null;
    currentStroke.clear();
  }

  // Получаем байты ТОЛЬКО если они изменились
  Uint8List? getMaskBytes() {
    if (_mask == null) return null;
      _cachedBytes ??= _mask!.getBytes(order: img.ChannelOrder.rgba);
    return _cachedBytes;
  }

  void drawPoint(double cx, double cy, {bool? forceColorIsBlack}) {
    //if (_mask == null || isLocked) return;
    if (isLocked) return;
    // Создаём маску при первом штрихе
    _ensureMask();
    
    int colorVal = (forceColorIsBlack ?? colorIsBlack) ? 0 : 255;
    int r = size.round();
    int icx = cx.round();
    int icy = cy.round();

    for (int y = icy - r; y <= icy + r; y++) {
      for (int x = icx - r; x <= icx + r; x++) {
        if (x >= 0 && x < _width && y >= 0 && y < _height) {
          if ((x - icx) * (x - icx) + (y - icy) * (y - icy) <= r * r) {
            if (isEraser) {
              _mask!.setPixelRgba(x, y, 0, 0, 0, 0);
            } else {
              _mask!.setPixelRgba(x, y, colorVal, colorVal, colorVal, 255);
            }
          }
        }
      }
    }
    _cachedBytes = null;
  }

  void drawLine(Offset p1, Offset p2, {bool? forceColorIsBlack}) {
    double dx = p2.dx - p1.dx;
    double dy = p2.dy - p1.dy;
    double distance = dx * dx + dy * dy;
    int steps = math.sqrt(distance).round();

    if (steps == 0) {
      drawPoint(p1.dx, p1.dy, forceColorIsBlack: forceColorIsBlack);
    } else {
      for (int i = 0; i <= steps; i++) {
        double t = i / steps;
        drawPoint(p1.dx + dx * t, p1.dy + dy * t, forceColorIsBlack: forceColorIsBlack);
      }
    }
  }

  // --- МАТЕМАТИКА КООРДИНАТ (Screen -> Image) ---
  Offset? screenToImageCoords(
      Offset localPos,
      Size widgetSize,
      Size previewSize,
      int origWidth,
      int origHeight,
      bool isTransformEnabled, double rotation, double scale,
      double offsetX, double offsetY,
      bool isCropEnabled, double cropLeft, double cropRight, double cropTop, double cropBottom,
      bool isPatternEnabled, int patternCols, int patternRows, double patternSpacing,
      bool flipH, bool flipV) {
    
    if (previewSize.width == 0) return null;

    // Координаты в пикселях превью (BoxFit.contain)
    double imageWidth = previewSize.width;
    double imageHeight = previewSize.height;
    double scaleFit = math.min(widgetSize.width / imageWidth, widgetSize.height / imageHeight);
    double dxFit = (widgetSize.width - imageWidth * scaleFit) / 2;
    double dyFit = (widgetSize.height - imageHeight * scaleFit) / 2;

    double px = (localPos.dx - dxFit) / scaleFit;
    double py = (localPos.dy - dyFit) / scaleFit;

    // Проверка, что мы кликнули именно по холсту
    if (px < 0 || px >= imageWidth || py < 0 || py >= imageHeight) return null;

    // Отменяем Offset
    double offX = isTransformEnabled ? offsetX : 0.0;
    double offY = isTransformEnabled ? offsetY : 0.0;
    px -= offX;
    py -= offY;

    // Вычисляем размеры сетки и ячейки для Base Scale
    double cL = isCropEnabled ? cropLeft * origWidth : 0.0;
    double cR = isCropEnabled ? cropRight * origWidth : 0.0;
    double cT = isCropEnabled ? cropTop * origHeight : 0.0;
    double cB = isCropEnabled ? cropBottom * origHeight : 0.0;
    
    double cellW = origWidth - cL - cR;
    double cellH = origHeight - cT - cB;
    if (cellW < 10) cellW = 10;
    if (cellH < 10) cellH = 10;

    int cols = isPatternEnabled ? patternCols : 1;
    int rows = isPatternEnabled ? patternRows : 1;
    double spacing = isPatternEnabled ? patternSpacing : 0.0;

    double gridW = cellW * cols + spacing * (cols - 1);
    double gridH = cellH * rows + spacing * (rows - 1);

    double baseScale = 384.0 / gridW;
    if (baseScale > 1.0) baseScale = 1.0;

    double scl = isTransformEnabled ? scale : 1.0;

    // Размеры картинки ДО поворота
    double resizedW = gridW * baseScale * scl;
    double resizedH = gridH * baseScale * scl;

    // Отменяем Поворот (вокруг центра холста)
    double cx = imageWidth / 2;
    double cy = imageHeight / 2;
    
    double rot = isTransformEnabled ? rotation : 0.0;
    double rad = rot * math.pi / 180;
    
    double rx = (px - cx) * math.cos(rad) + (py - cy) * math.sin(rad) + cx;
    double ry = -(px - cx) * math.sin(rad) + (py - cy) * math.cos(rad) + cy;

    // Переводим в координаты ДО поворота
    double resizedX = rx - cx + resizedW / 2;
    double resizedY = ry - cy + resizedH / 2;

    // Отменяем Масштаб
    double unscaledX = resizedX / (baseScale * scl);
    double unscaledY = resizedY / (baseScale * scl);

    // Отменяем Паттерн
    double cellSpacingW = cellW + spacing;
    double cellSpacingH = cellH + spacing;
    
    double localX = unscaledX % cellSpacingW;
    if (localX < 0) localX += cellSpacingW;
    double localY = unscaledY % cellSpacingH;
    if (localY < 0) localY += cellSpacingH;

    if (localX > cellW || localY > cellH) return null;

    // Отменяем Отражение (Mirror)
    double flipX = (isTransformEnabled && flipH) ? cellW - localX : localX;
    double flipY = (isTransformEnabled && flipV) ? cellH - localY : localY;

    // Отменяем Кроп
    double finalX = flipX + cL;
    double finalY = flipY + cT;

    if (finalX < 0 || finalX >= origWidth || finalY < 0 || finalY >= origHeight) return null;

    return Offset(finalX, finalY);
  }
}