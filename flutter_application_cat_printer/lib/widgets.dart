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

class ExpandableSection extends StatefulWidget {
  final String title;
  final bool isEnabled;
  final ValueChanged<bool> onToggle;
  final VoidCallback onReset;
  final List<Widget> children;

  const ExpandableSection({
    super.key,
    required this.title,
    required this.isEnabled,
    required this.onToggle,
    required this.onReset,
    required this.children,
  });

  @override
  State<ExpandableSection> createState() => _ExpandableSectionState();
}

class _ExpandableSectionState extends State<ExpandableSection> {
  bool _isExpanded = true;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Заголовок секции
          InkWell(
            onTap: () => setState(() => _isExpanded = !_isExpanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
              child: Row(
                children: [
                  // Тумблер включения всей секции
                  Switch(
                    value: widget.isEnabled,
                    onChanged: widget.onToggle,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                  ),
                  // Кнопка сброса
                  IconButton(
                    icon: const Icon(Icons.restart_alt, color: Colors.redAccent),
                    onPressed: widget.onReset,
                    tooltip: 'Сбросить',
                  ),
                  // Стрелочка вверх/вниз
                  Icon(_isExpanded ? Icons.expand_less : Icons.expand_more),
                ],
              ),
            ),
          ),
          // Содержимое секции (ползунки)
          if (_isExpanded && widget.isEnabled)
            Padding(
              padding: const EdgeInsets.only(left: 16.0, right: 16.0, bottom: 16.0),
              child: Column(children: widget.children),
            ),
        ],
      ),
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