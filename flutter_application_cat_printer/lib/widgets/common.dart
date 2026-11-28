import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../theme/app_tokens.dart';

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

// ==========================================
// РИСУЕМ КИСТЬ КАК КИСТЬ
// ==========================================

class BrushOverlayPainter extends CustomPainter {
  final List<Offset> stroke;
  final Size previewSize;
  final double brushSize;
  final double originalWidth;
  final Color color;
  final bool isEraser;
  final Offset? hoverPos;

  BrushOverlayPainter({
    required this.stroke,
    required this.previewSize,
    required this.brushSize,
    required this.originalWidth,
    required this.color,
    required this.isEraser,
    this.hoverPos,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (previewSize.width == 0 || originalWidth == 0) return;

    // Точный масштаб от пикселя оригинальной картинки до пикселя на экране
    double scale = size.width / originalWidth; 
    double onScreenBrushSize = brushSize * scale; 

    // Рисуем текущую линию (пока палец/мышь нажаты)
    if (stroke.isNotEmpty) {
      final paint = Paint()
        ..color = isEraser ? Colors.transparent : color.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = onScreenBrushSize * 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..blendMode = isEraser ? BlendMode.clear : BlendMode.srcOver;

      if (stroke.length == 1) {
        canvas.drawCircle(stroke.first, onScreenBrushSize, paint..style = PaintingStyle.fill);
      } else {
        final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
        for (int i = 1; i < stroke.length; i++) {
          path.lineTo(stroke[i].dx, stroke[i].dy);
        }
        canvas.drawPath(path, paint);
      }
    }

    // Рисуем курсор (кружок), где сейчас находится мышь/палец
    if (hoverPos != null) {
      final cursorPaint = Paint()
        ..color = Colors.blueAccent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawCircle(hoverPos!, onScreenBrushSize, cursorPaint);
    }
  }

  @override
  bool shouldRepaint(covariant BrushOverlayPainter oldDelegate) {
    return true; // Всегда перерисовываем, чтобы линия была плавной
  }
}

// ==========================================
// УПРАВЛЕНИЕ ОТРАЖЕНИЕМ (FLIP)
// ==========================================
class FlipControl extends StatelessWidget {
  final bool flipH;
  final bool flipV;
  final VoidCallback onFlipH;
  final VoidCallback onFlipV;

  const FlipControl({
    super.key,
    required this.flipH,
    required this.flipV,
    required this.onFlipH,
    required this.onFlipV,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Отразить", style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton.filledTonal(
              iconSize: 32, // Крупная иконка
              onPressed: onFlipH,
              icon: const Icon(Icons.flip),
              style: IconButton.styleFrom(
                backgroundColor: flipH ? cs.secondaryContainer : cs.surfaceContainerHighest,
                foregroundColor: flipH ? cs.onSecondaryContainer : cs.onSurfaceVariant,
                //backgroundColor: flipH ? Colors.blue[100] : Colors.grey[200],
                //foregroundColor: flipH ? Colors.blue[800] : Colors.black87,
              ),
            ),
            IconButton.filledTonal(
              iconSize: 32,
              onPressed: onFlipV,
              icon: Transform(
                transform: Matrix4.rotationZ(1.5708), // 90 градусов
                alignment: Alignment.center,
                child: Icon(Icons.flip),
              ),
              style: IconButton.styleFrom(
                backgroundColor: flipH ? cs.secondaryContainer : cs.surfaceContainerHighest,
                foregroundColor: flipH ? cs.onSecondaryContainer : cs.onSurfaceVariant,
                //backgroundColor: flipV ? Colors.blue[100] : Colors.grey[200],
                //foregroundColor: flipV ? Colors.blue[800] : Colors.black87,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ==========================================
// КНОПКА БЛОКИРОВКИ РИСОВАНИЯ
// ==========================================
class LockControl extends StatelessWidget {
  final bool isLocked;
  final ValueChanged<bool> onToggle;

  const LockControl({
    super.key,
    required this.isLocked,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text("Блокировка", style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
        IconButton.filledTonal(
          onPressed: () => onToggle(!isLocked),
          icon: Icon(isLocked ? Icons.lock : Icons.lock_open),
          iconSize: 24,
          style: IconButton.styleFrom(
            backgroundColor: isLocked ? context.tokens.lockedContainer : cs.surfaceContainerHighest,
            foregroundColor: isLocked ? context.tokens.onLockedContainer : cs.onSurfaceVariant,
            //backgroundColor: isLocked ? Colors.red[100] : Colors.grey[200],
            //foregroundColor: isLocked ? Colors.red[800] : Colors.black87,
          ),
        ),
      ],
    );
  }
}

// ==========================================
// ОБНОВЛЕННЫЙ СЛАЙДЕР С КНОПКОЙ СБРОСА
// ==========================================
class PreciseSlider extends StatefulWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final double defaultValue; // <-- Добавили значение по умолчанию
  final int decimals;
  final ValueChanged<double> onChanged;

  const PreciseSlider({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.defaultValue,
    this.decimals = 1,
    required this.onChanged,
  });

  @override
  State<PreciseSlider> createState() => _PreciseSliderState();
}

class _PreciseSliderState extends State<PreciseSlider> {
  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value.toStringAsFixed(widget.decimals));
  }

  @override
  void didUpdateWidget(covariant PreciseSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Если значение изменилось извне (например, сброс), обновляем текст
    if (widget.value != oldWidget.value && !_controller.text.contains(RegExp(r'[^0-9.,-]'))) {
      final val = double.tryParse(_controller.text.replaceAll(',', '.'));
      if (val != widget.value) {
         _controller.text = widget.value.toStringAsFixed(widget.decimals);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submitText(String text) {
    final val = double.tryParse(text.replaceAll(',', '.'));
    if (val != null) {
      final clamped = val.clamp(widget.min, widget.max);
      widget.onChanged(clamped);
      _controller.text = clamped.toStringAsFixed(widget.decimals);
    } else {
      _controller.text = widget.value.toStringAsFixed(widget.decimals);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: Text(widget.label, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14))),
              SizedBox(
                width: 50,
                height: 26,
                child: TextField(
                  controller: _controller,
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 14),
                  decoration: const InputDecoration(
                    contentPadding: EdgeInsets.only(bottom: 8, right: 4),
                    isDense: true,
                  ),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  onSubmitted: _submitText,
                  onTapOutside: (event) {
                    FocusScope.of(context).unfocus();
                    _submitText(_controller.text);
                  },
                ),
              ),
              IconButton(
                icon: Icon(Icons.restart_alt, size: 18, color: context.tokens.hint),
                //icon: const Icon(Icons.restart_alt, size: 18, color: Colors.grey),
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  widget.onChanged(widget.defaultValue); // Сброс к дефолту
                  _controller.text = widget.defaultValue.toStringAsFixed(widget.decimals);
                },
                tooltip: 'Сбросить',
              ),
            ],
          ),
          Slider(
            value: widget.value.clamp(widget.min, widget.max),
            min: widget.min,
            max: widget.max,
            onChanged: (v) {
              widget.onChanged(v);
              // Обновляем текст, пока двигаем ползунок
              _controller.text = v.toStringAsFixed(widget.decimals);
            },
          ),
        ],
      ),
    );
  }
}

class ExpandableSection extends StatefulWidget {
  final String title;
  final bool? isEnabled; // Если null, тумблер не показывается
  final ValueChanged<bool>? onToggle;
  final VoidCallback onReset;
  final List<Widget> children;
  final bool initiallyExpanded;
  final ValueChanged<bool>? onExpandChanged;

  const ExpandableSection({
    super.key,
    required this.title,
    this.isEnabled,
    this.onToggle,
    required this.onReset,
    required this.children,
    this.initiallyExpanded = true,
    this.onExpandChanged,
  });

  @override
  State<ExpandableSection> createState() => _ExpandableSectionState();
}

class _ExpandableSectionState extends State<ExpandableSection> {
  bool _isExpanded = true;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.initiallyExpanded;
  }

  @override
  void didUpdateWidget(covariant ExpandableSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initiallyExpanded != oldWidget.initiallyExpanded) {
      _isExpanded = widget.initiallyExpanded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6.0),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Заголовок секции
          InkWell(
            onTap: () {
              setState(() => _isExpanded = !_isExpanded);
              widget.onExpandChanged?.call(_isExpanded);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
              child: Row(
                children: [
                  // Тумблер включения всей секции
                  if (widget.isEnabled != null && widget.onToggle != null)
                    Switch(
                      value: widget.isEnabled!,
                      onChanged: widget.onToggle,
                    ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                  ),
                  // Кнопка сброса
                  IconButton(
                    icon: Icon(Icons.restart_alt, color: context.tokens.iconDestructive),
                    //icon: const Icon(Icons.restart_alt, color: Colors.redAccent),
                    onPressed: widget.onReset,
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Сбросить',
                  ),
                  // Стрелочка вверх/вниз
                  Icon(_isExpanded ? Icons.expand_less : Icons.expand_more),
                ],
              ),
            ),
          ),
          // Содержимое секции (ползунки)
          if (_isExpanded && (widget.isEnabled ?? true))
            Padding(
              padding: const EdgeInsets.only(left: 8.0, right: 8.0, bottom: 8.0),
              child: Column(children: widget.children),
            ),
        ],
      ),
    );
  }
}
