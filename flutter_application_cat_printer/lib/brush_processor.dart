import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import 'dart:math' as math;

class BrushProcessor {
  img.Image? _mask;
  int _width = 0;
  int _height = 0;

  // Текущий штрих (для плавности)
  List<Offset> currentStroke = [];
  
  // Настройки кисти
  bool isEnabled = false;
  bool isLocked = false;
  bool isEraser = false;
  bool colorIsBlack = true;
  double size = 5.0; // В пикселях оригинальной картинки

  // Инициализация маски под размер оригинальной картинки
  void init(int width, int height) {
    if (_width == width && _height == height && _mask != null) return;
    _width = width;
    _height = height;
    _mask = img.Image(width: width, height: height, numChannels: 4);
    img.fill(_mask!, color: img.ColorRgba8(0, 0, 0, 0));
    currentStroke.clear();
  }

  img.Image? get mask => _mask;

  void clear() {
    if (_mask != null) {
      img.fill(_mask!, color: img.ColorRgba8(0, 0, 0, 0));
    }
    currentStroke.clear();
  }

  // Рисование точки на маске (в координатах оригинальной картинки)
  void drawPoint(double cx, double cy, {bool? forceColorIsBlack}) {
    if (_mask == null || isLocked) return;
    
    int colorVal = (forceColorIsBlack ?? colorIsBlack) ? 0 : 255;
    int r = size.round();
    int icx = cx.round();
    int icy = cy.round();

    for (int y = icy - r; y <= icy + r; y++) {
      for (int x = icx - r; x <= icx + r; x++) {
        if (x >= 0 && x < _width && y >= 0 && y < _height) {
          // Формула круга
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
  }

  // Интерполяция линии между двумя точками
  void drawLine(Offset p1, Offset p2, {bool? forceColorIsBlack}) {
    double dx = p2.dx - p1.dx;
    double dy = p2.dy - p1.dy;
    double distance = dx * dx + dy * dy;
    int steps = math.sqrt(distance).round();
    //int steps = distance.sqrt().round();

    if (steps == 0) {
      drawPoint(p1.dx, p1.dy, forceColorIsBlack: forceColorIsBlack);
    } else {
      for (int i = 0; i <= steps; i++) {
        double t = i / steps;
        drawPoint(p1.dx + dx * t, p1.dy + dy * t, forceColorIsBlack: forceColorIsBlack);
      }
    }
  }
}