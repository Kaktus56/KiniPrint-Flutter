import 'dart:ui' as ui;
import 'package:flutter/material.dart';

class PixelImageWidget extends StatelessWidget {
  final ui.Image? image;
  const PixelImageWidget({super.key, required this.image});

  @override
  Widget build(BuildContext context) {
    if (image == null) return const SizedBox();
    return CustomPaint(
      painter: PixelImagePainter(image!),
      size: Size.infinite, // Занимает всё доступное пространство
    );
  }
}

class PixelImagePainter extends CustomPainter {
  final ui.Image image;
  PixelImagePainter(this.image);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..filterQuality = FilterQuality.none // Важно! Четкие пиксели без размытия
      ..isAntiAlias = false;

    // Вычисляем пропорции для правильного отображения (как BoxFit.contain)
    final imageAspect = image.width / image.height;
    final canvasAspect = size.width / size.height;

    Rect src, dst;
    if (imageAspect > canvasAspect) {
      final scale = size.width / image.width;
      final scaledHeight = image.height * scale;
      dst = Rect.fromLTWH(0, (size.height - scaledHeight) / 2, size.width, scaledHeight);
      src = Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
    } else {
      final scale = size.height / image.height;
      final scaledWidth = image.width * scale;
      dst = Rect.fromLTWH((size.width - scaledWidth) / 2, 0, scaledWidth, size.height);
      src = Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
    }
    canvas.drawImageRect(image, src, dst, paint);
  }

  @override
  bool shouldRepaint(covariant PixelImagePainter oldDelegate) {
    return oldDelegate.image != image;
  }
}