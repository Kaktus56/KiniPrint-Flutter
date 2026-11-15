import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:flutter/services.dart'; // ДЛЯ КЛАВИАТУРЫ 
import 'package:flutter/gestures.dart'; // ДЛЯ МЫШИ 

import 'dart:math' as math;

// Импортируем наши новые модули
import 'printer_manager.dart';
import 'image_processor.dart';
import 'text_processor.dart';
import 'brush_processor.dart';
import 'widgets.dart';
import 'app_defaults.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cat Printer',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const MainScreen(),
    );
  }
}

// ==========================================
// ПОЛЬЗОВАТЕЛЬСКИЙ ИНТЕРФЕЙС
// ==========================================
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});
  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with WidgetsBindingObserver {
  final PrinterManager _printer = PrinterManager();
  final ImagePicker _picker = ImagePicker();
  
  final BrushProcessor _brush = BrushProcessor();
  Offset? _hoverPos; // Для курсора мыши
  bool _isDrawing = false;
  
  File? _originalFile;
  ui.Image? _previewImage;
  List<int>? _packedData;
  
  bool _isProcessing = false;

  bool _confirmCancel = false;

  // Настройки фильтров
  double _brightness = AppDefaults.brightness;
  double _contrast = AppDefaults.contrast;
  int _threshold = AppDefaults.threshold;
  bool _useDithering = AppDefaults.useDithering;
  bool _isWhiteBackground = AppDefaults.isWhiteBackground;
  double _rotation = AppDefaults.rotation;
  double _scale = AppDefaults.scale;
  bool _invert = AppDefaults.invert;
  double _blur = AppDefaults.blur;
  double _sobel = AppDefaults.sobel;
  bool _edgeEnhance = AppDefaults.edgeEnhance;

  double _offsetX = AppDefaults.offsetX;
  double _offsetY = AppDefaults.offsetY;
  double _cropLeft = AppDefaults.cropLeft;
  double _cropRight = AppDefaults.cropRight;
  double _cropTop = AppDefaults.cropTop;
  double _cropBottom = AppDefaults.cropBottom;
  bool _flipH = AppDefaults.flipHorizontal;
  bool _flipV = AppDefaults.flipVertical;
  bool _isCropEnabled = false;

  bool _isPatternEnabled = AppDefaults.isPatternEnabled;
  int _patternCols = AppDefaults.patternCols;
  int _patternRows = AppDefaults.patternRows;
  double _patternSpacing = AppDefaults.patternSpacing;

  double _fontSize = AppDefaults.fontSize;

  bool _isTransformEnabled = true;
  bool _isFiltersEnabled = true;
  bool _isBinarizeEnabled = true;
  TextAlign _textAlign = TextAlign.left;

  // Кэш для текста
  String _lastText = "";
  double _lastFontSize = 0.0;
  TextAlign _lastAlign = TextAlign.left;
  img.Image? _cachedTextImage;
  
  int _currentMode = 0; 
  final TextEditingController _textController = TextEditingController(text: "Привет, Cat Printer!\nЭто тестовый чек.");

  img.Image? _cachedOriginal;
  Timer? _previewDebounce;

  Future<void> _pickImage() async {
    final XFile? file = await _picker.pickImage(source: ImageSource.gallery);
    if (file != null) {
      final bytes = await file.readAsBytes();
      // Декодируем ОДИН раз и кэшируем
      _cachedOriginal = img.decodeImage(bytes);
      if (!mounted) return;
      setState(() {
        _originalFile = File(file.path);
      });

      if (_cachedOriginal != null) {
        _brush.init(_cachedOriginal!.width, _cachedOriginal!.height);
      }
      _updatePreview();
    }
  }
  
  void _resetFilters() {
    setState(() {
      _brightness = AppDefaults.brightness;
      _contrast = AppDefaults.contrast;
      _threshold = AppDefaults.threshold;
      _useDithering = AppDefaults.useDithering;
      _isWhiteBackground = AppDefaults.isWhiteBackground;
      _rotation = AppDefaults.rotation;
      _scale = AppDefaults.scale;
      _invert = AppDefaults.invert;
      _blur = AppDefaults.blur;
      _sobel = AppDefaults.sobel;
      _edgeEnhance = AppDefaults.edgeEnhance;

      _offsetX = AppDefaults.offsetX;
      _offsetY = AppDefaults.offsetY;
      _cropLeft = AppDefaults.cropLeft;
      _cropRight = AppDefaults.cropRight;
      _cropTop = AppDefaults.cropTop;
      _cropBottom = AppDefaults.cropBottom;
      _flipH = AppDefaults.flipHorizontal;
      _flipV = AppDefaults.flipVertical;

      _patternCols = AppDefaults.patternCols;
      _patternRows = AppDefaults.patternRows;
      _patternSpacing = AppDefaults.patternSpacing;
    });
    _schedulePreviewUpdate();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _requestPermissions();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _retrieveLostData();
    });
    HardwareKeyboard.instance.addHandler((event) {
      if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.keyE) {
        setState(() => _brush.isEraser = !_brush.isEraser);
        return true;
      }
      return false;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this); // <-- ОТКЛЮЧАЕМ ПРИ ЗАКРЫТИИ
    _previewDebounce?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Когда приложение возвращается на экран, принудительно обновляем UI
    if (state == AppLifecycleState.resumed) {
      debugPrint("App resumed, refreshing UI...");
      if (mounted && _cachedOriginal != null && _currentMode == 0) {
        _updatePreview(); // Принудительный пересчет и перерисовка
      }
    }
  }

  Offset _screenToImageCoords(Offset localPos, Size widgetSize) {
    if (_previewImage == null) return Offset.zero;

    // Вычисляем размеры отрисованной картинки на экране (BoxFit.contain)
    final imageWidth = _previewImage!.width.toDouble();
    final imageHeight = _previewImage!.height.toDouble();

    final scale = math.min(widgetSize.width / imageWidth, widgetSize.height / imageHeight);

    // Смещение картинки в виджете (черные поля)
    final dx = (widgetSize.width - imageWidth * scale) / 2;
    final dy = (widgetSize.height - imageHeight * scale) / 2;

    // 3. Координаты внутри _previewImage
    double px = (localPos.dx - dx) / scale - (_isTransformEnabled ? _offsetX : 0.0);
    double py = (localPos.dy - dy) / scale - (_isTransformEnabled ? _offsetY : 0.0);

    // Инвертируем поворот (вращаем точку вокруг центра картинки)
    // ВНИМАНИЕ: _previewImage уже содержит все трансформации.
    // Чтобы нарисовать на маске (которая в оригинале), нужно отменить масштаб и поворот
    double currentRotation = _isTransformEnabled ? _rotation : 0.0;
    //double currentScale = _isTransformEnabled ? _scale : 1.0;

    // Центр картинки на экране
    double cx = imageWidth / 2;
    double cy = imageHeight / 2;

    // Вращаем точку на -rotation
    double rad = -currentRotation * math.pi / 180;
    double rx = math.cos(rad) * (px - cx) - math.sin(rad) * (py - cy) + cx;
    double ry = math.sin(rad) * (px - cx) + math.cos(rad) * (py - cy) + cy;

    // Вычисляем размеры сетки и ячейки
    double originalW = _cachedOriginal!.width.toDouble();
    double originalH = _cachedOriginal!.height.toDouble();

    double cropL = _isCropEnabled ? _cropLeft * originalW : 0.0;
    double cropR = _isCropEnabled ? _cropRight * originalW : 0.0;
    double cropT = _isCropEnabled ? _cropTop * originalH : 0.0;
    double cropB = _isCropEnabled ? _cropBottom * originalH : 0.0;
    
    double cellW = originalW - cropL - cropR;
    double cellH = originalH - cropT - cropB;
    if (cellW < 10) cellW = 10;
    if (cellH < 10) cellH = 10;

    int cols = _isPatternEnabled ? _patternCols : 1;
    int rows = _isPatternEnabled ? _patternRows : 1;
    double spacing = _isPatternEnabled ? _patternSpacing : 0.0;

    double gridW = cellW * cols + spacing * (cols - 1);
    double gridH = cellH * rows + spacing * (rows - 1);

    // Переносим в координаты сетки (до масштабирования)
    double gridX = (rx / imageWidth) * gridW;
    double gridY = (ry / imageHeight) * gridH;

    // Отменяем паттерн (получаем координаты внутри одной ячейки)
    double cellX = gridX % (cellW + spacing);
    double cellY = gridY % (cellH + spacing);

    // Если попали в отступ между ячейками, возвращаем невалидные координаты
    if (cellX > cellW || cellY > cellH) {
      return const Offset(-1000, -1000);
    }

    // 6. Добавляем смещение кропа (возвращаемся в координаты оригинальной картинки)
    double finalX = cellX + cropL;
    double finalY = cellY + cropT;

    return Offset(finalX, finalY);
  }

  void _commitStroke(Size widgetSize) {
    if (_brush.currentStroke.length < 2) {
      _brush.currentStroke.clear();
      setState(() {});
      return;
    }

    // Переводим все точки с экрана в координаты маски
    List<Offset> imagePoints = _brush.currentStroke.map((p) => _screenToImageCoords(p, widgetSize)).toList();

    // Рисуем линии на маске
    for (int i = 0; i < imagePoints.length - 1; i++) {
      // Пропускаем, если попали в отступ паттерна
      if (imagePoints[i].dx < -500 || imagePoints[i + 1].dx < -500) continue; 
        _brush.drawLine(imagePoints[i], imagePoints[i + 1], forceColorIsBlack: _brush.colorIsBlack);
    }

    setState(() {
      _brush.currentStroke.clear();
    });
    _updatePreview(); // Пересчитываем
  }

  Future<void> _requestPermissions() async {
    // Запрашиваем разрешения для Bluetooth и геолокации
    Map<Permission, PermissionStatus> statuses = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.location,
      //Permission.storage, // Может понадобиться для image_picker на Android 11
    ].request();

    // Можно вывести результат в консоль для отладки
    statuses.forEach((permission, status) {
      debugPrint('$permission: $status');
    });

    // Если разрешения не даны, можно показать пользователю сообщение
    if (statuses[Permission.location]?.isDenied ?? true) {
      // Пользователь отказал в доступе к геолокации
      // Это критично для сканирования Bluetooth
    }
  }

  Future<void> _retrieveLostData() async {
    final LostDataResponse response = await ImagePicker().retrieveLostData();
    if (response.isEmpty) return;
    
    if (response.file != null) {
      debugPrint('Восстановлено потерянное фото: ${response.file!.path}');
      final bytes = await response.file!.readAsBytes();
      _cachedOriginal = img.decodeImage(bytes);

      if (!mounted) return;
      setState(() {
        _originalFile = File(response.file!.path);
        _currentMode = 0;
      });
      
      if (_cachedOriginal != null) {
        _brush.init(_cachedOriginal!.width, _cachedOriginal!.height);
      }
      _updatePreview();
    }
  }

  void _schedulePreviewUpdate() {
    _previewDebounce?.cancel();
    _previewDebounce = Timer(const Duration(milliseconds: 150), () {
    _updatePreview();
  });
  }
  
  Future<void> _updatePreview() async {
    if (_currentMode == 0 && _originalFile == null) return;
    
    // Проверка mounted важна при работе с асинхронными вызовами
    if (!mounted) return;
    setState(() => _isProcessing = true);

    try {
      img.Image? sourceImage;

      if (_currentMode == 0) {
        // Режим картинки  
        sourceImage = _cachedOriginal;  
      } else {
        // Режим текста
        if (_textController.text == _lastText && 
            _fontSize == _lastFontSize && 
            _textAlign == _lastAlign && 
            _cachedTextImage != null) {
          // Если настройки текста не менялись, берем из кэша
          sourceImage = _cachedTextImage;
        } else {
          // Иначе генерируем новую картинку и сохраняем в кэш
          sourceImage = await TextProcessor.generateFromText(_textController.text, _fontSize, _textAlign);
          _lastText = _textController.text;
          _lastFontSize = _fontSize;
          _lastAlign = _textAlign;
          _cachedTextImage = sourceImage;
        }
      }

      if (sourceImage == null) {
        if (mounted) setState(() => _isProcessing = false);
        return;
      }
      
      final processed = await ImageProcessor.processForPreview(
        sourceImage,
        _isFiltersEnabled ? _brightness : 1.0, 
        _isFiltersEnabled ? _contrast : 1.0, 
        _isBinarizeEnabled ? _threshold : 128, 
        _isBinarizeEnabled ? _useDithering : false, 
        _isWhiteBackground, 
        _isTransformEnabled ? _rotation : 0.0, 
        _isTransformEnabled ? _scale : 1.0, 
        _isFiltersEnabled ? _invert : false, 
        _isFiltersEnabled ? _blur : 0.0, 
        _isFiltersEnabled ? _sobel : 0.0,
        _isFiltersEnabled ? _edgeEnhance : false,
        _isTransformEnabled ? _offsetX : 0.0,
        _isTransformEnabled ? _offsetY : 0.0,
        _isCropEnabled ? _cropLeft : 0.0,
        _isCropEnabled ? _cropRight : 0.0,
        _isCropEnabled ? _cropTop : 0.0,
        _isCropEnabled ? _cropBottom : 0.0,
        _isTransformEnabled ? _flipH : false,
        _isTransformEnabled ? _flipV : false,
        _isPatternEnabled ? _patternCols : 1,
        _isPatternEnabled ? _patternRows : 1,
        _isPatternEnabled ? _patternSpacing : 0.0,
        _brush.isEnabled ? _brush.mask : null
        );
      final packed = await ImageProcessor.getPackedData(processed, _useDithering ? 128 : _threshold);

      final uiImage = await ImageProcessor.toUiImage(processed);

      if (mounted) {
        setState(() {
          _previewImage?.dispose();
          _previewImage = uiImage; // <-- Теперь храним ui.Image
          _packedData = packed;
        });
      }

    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _showFeedDialog() {
    final TextEditingController feedController = TextEditingController(text: "20");
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Прокрутить бумагу'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Введите высоту прокрутки в миллиметрах (10 - 50 мм)."),
            const SizedBox(height: 16),
            TextField(
              controller: feedController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Длина (мм)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
          FilledButton(
            onPressed: () {
              int mm = int.tryParse(feedController.text) ?? 20;
              // 1 мм примерно равен 8 "строкам" (пикселям) для термопринтера
              int lines = (mm * 8).clamp(10, 400); 
              _printer.feedPaper(lines);
              Navigator.pop(ctx);
            }, 
            child: const Text('Выдвинуть')
          ),
        ],
      ),
    );
  }

  void _startPrint() async {
    if (_packedData == null || !_printer.isConnected) return;
    
    // Окно подтверждения
    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Начать печать?'),
        content: Text('Будет отправлено ${_packedData!.length ~/ 48} строк.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Печать')),
        ],
      ),
    );

    if (confirm != true) return;

    // Используем уже готовые данные, которые были получены при обработке предпросмотра
    await _printer.printImageData(_packedData!, 48,);
    
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Печать завершена!')));
  }

  // --- Строители UI ---

  Widget _buildBluetoothBar() {
    return ListenableBuilder(
      listenable: _printer,
      builder: (context, child) {
        Color bgColor = Colors.grey[300]!;
        Color textColor = Colors.black;
        IconData icon = Icons.bluetooth_disabled;
        String status = "Bluetooth выключен";
        bool showBattery = false;

        if (_printer.btState == BluetoothAdapterState.on) {
          if (_printer.isConnected) {
            bgColor = _printer.batteryLevel < 20 ? Colors.orange[100]! : Colors.green[100]!;
            icon = Icons.print;
            status = "Подключен: ${_printer.deviceName}";
            showBattery = true;
          } else {
            bgColor = Colors.blue[100]!;
            icon = Icons.bluetooth_searching;
            status = "Bluetooth ON - Выберите принтер";
          }
        }

        return InkWell(
          onTap: () => _showDeviceListDialog(),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: bgColor,
            child: Row(
              children: [
                Icon(icon, size: 20, color: _printer.isConnected ? Colors.green[800] : Colors.grey[700]),
                const SizedBox(width: 12),
                Expanded(child: Text(status, style: TextStyle(color: textColor, fontWeight: FontWeight.bold))),
                if (showBattery)
                  Row(
                    children: [
                      Icon(Icons.battery_std, color: _printer.batteryLevel < 20 ? Colors.red : Colors.green[800]),
                      Text("${_printer.batteryLevel}%", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    ],
                  )
                else if (_printer.btState == BluetoothAdapterState.on)
                  IconButton(
                    icon: const Icon(Icons.refresh, size: 20), 
                    onPressed: () => _printer.reconnect(),
                    tooltip: 'Переподключиться',
                  )
                else
                  const Icon(Icons.arrow_forward_ios, size: 16),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFiltersPanel() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Row(
              children: [
                Expanded(
                  child: SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 0, label: Text('Фото'), icon: Icon(Icons.image)),
                      ButtonSegment(value: 1, label: Text('Текст'), icon: Icon(Icons.text_fields)),
                    ],
                    selected: {_currentMode},
                    onSelectionChanged: (Set<int> newSelection) {
                      setState(() {
                        _currentMode = newSelection.first;
                      });
                      _updatePreview();
                    },
                  ),
                ),
                const SizedBox(width: 8),
                // Кнопка прокрутки
                IconButton.filledTonal(
                  onPressed: _printer.isConnected ? _showFeedDialog : null,
                  icon: const Icon(Icons.south),
                  tooltip: 'Выдвинуть бумагу',
                ),
              ],
            ),
            /*
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Фото'), icon: Icon(Icons.image)),
                ButtonSegment(value: 1, label: Text('Текст'), icon: Icon(Icons.text_fields)),
              ],
              selected: {_currentMode},
              onSelectionChanged: (Set<int> newSelection) {
                setState(() {
                  _currentMode = newSelection.first;
                });
                _updatePreview();
              },
            ),
            */
          ),
          // Если текстовый режим, показываем настройки текста
          if (_currentMode == 1)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Column(
                  children: [
                    TextField(
                      controller: _textController,
                      maxLines: null,
                      keyboardType: TextInputType.multiline,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        hintText: 'Введите текст...',
                        isDense: true,
                      ),
                      onChanged: (val) => _schedulePreviewUpdate(),
                    ),

                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        SegmentedButton<TextAlign>(
                          segments: const [
                            ButtonSegment(value: TextAlign.left, icon: Icon(Icons.format_align_left)),
                            ButtonSegment(value: TextAlign.center, icon: Icon(Icons.format_align_center)),
                            ButtonSegment(value: TextAlign.right, icon: Icon(Icons.format_align_right)),
                          ],
                          selected: {_textAlign},
                          onSelectionChanged: (Set<TextAlign> newSelection) {
                            setState(() => _textAlign = newSelection.first);
                            _updatePreview();
                          },
                        ),
                      ],
                    ),
                    _buildSlider("Размер шрифта", _fontSize, 10.0, 80.0, AppDefaults.fontSize, (v) { setState(() => _fontSize = v); _schedulePreviewUpdate(); }, decimals: 0),
                  ],
                ),
              ),
            ),

          // СЕКЦИЯ: Трансформация
          ExpandableSection(
            title: "Трансформация",
            isEnabled: _isTransformEnabled,
            onToggle: (v) { setState(() => _isTransformEnabled = v); _updatePreview(); },
            onReset: () { setState(() { _rotation = 0.0; _scale = 1.0; }); _updatePreview(); },
            children: [
              _buildSlider("Поворот", _rotation, -180, 180, AppDefaults.rotation, (v) { setState(() => _rotation = v); _schedulePreviewUpdate(); }, decimals: 0),
              _buildSlider("Масштаб", _scale, 0.1, 3.0, AppDefaults.scale, (v) { setState(() => _scale = v); _schedulePreviewUpdate(); }, decimals: 2),
            ],
          ),

          // СЕКЦИЯ: Кроп, Сдвиг и Отражение
          ExpandableSection(
            title: "Кроп и Позиция",
            isEnabled: _isCropEnabled,
            onToggle: (v) { setState(() => _isCropEnabled = v); _updatePreview(); },
            onReset: () { 
              setState(() { 
                _cropLeft = 0.0; _cropRight = 0.0; _cropTop = 0.0; _cropBottom = 0.0; 
                _offsetX = 0.0; _offsetY = 0.0; 
                _flipH = false; _flipV = false; 
              }); 
              _updatePreview(); 
            },
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ElevatedButton.icon(
                    onPressed: () { setState(() => _flipH = !_flipH); _updatePreview(); },
                    icon: const Icon(Icons.flip, size: 16),
                    label: const Text("По гориз."),
                    style: ElevatedButton.styleFrom(backgroundColor: _flipH ? Colors.blue[100] : null),
                  ),
                  ElevatedButton.icon(
                    onPressed: () { setState(() => _flipV = !_flipV); _updatePreview(); },
                    icon: Transform(
                      transform: Matrix4.rotationZ(1.5708), // 90 градусов
                      alignment: Alignment.center,
                      child: const Icon(Icons.flip, size: 16),
                    ),
                    label: const Text("По верт."),
                    style: ElevatedButton.styleFrom(backgroundColor: _flipV ? Colors.blue[100] : null),
                  ),
                ],
              ),
              const Divider(),
              _buildSlider("Сдвиг X", _offsetX, -200, 200, AppDefaults.offsetX, (v) { setState(() => _offsetX = v); _schedulePreviewUpdate(); }, decimals: 0),
              _buildSlider("Сдвиг Y", _offsetY, -200, 200, AppDefaults.offsetY, (v) { setState(() => _offsetY = v); _schedulePreviewUpdate(); }, decimals: 0),
              const Divider(),
              _buildSlider("Обрезка Слева", _cropLeft, 0.0, 0.8, AppDefaults.cropLeft, (v) { setState(() => _cropLeft = v); _schedulePreviewUpdate(); }, decimals: 2),
              _buildSlider("Обрезка Справа", _cropRight, 0.0, 0.8, AppDefaults.cropRight, (v) { setState(() => _cropRight = v); _schedulePreviewUpdate(); }, decimals: 2),
              _buildSlider("Обрезка Сверху", _cropTop, 0.0, 0.8, AppDefaults.cropTop, (v) { setState(() => _cropTop = v); _schedulePreviewUpdate(); }, decimals: 2),
              _buildSlider("Обрезка Снизу", _cropBottom, 0.0, 0.8, AppDefaults.cropBottom, (v) { setState(() => _cropBottom = v); _schedulePreviewUpdate(); }, decimals: 2),
            ],
          ),

          // СЕКЦИЯ: Паттерн (Сетка)
          ExpandableSection(
            title: "Паттерн (Сетка)",
            isEnabled: _isPatternEnabled,
            onToggle: (v) { setState(() => _isPatternEnabled = v); _updatePreview(); },
            onReset: () { 
              setState(() { 
                _patternCols = 1; _patternRows = 1; _patternSpacing = 0.0; 
              }); 
              _updatePreview(); 
            },
            children: [
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // const Text("Матрица:  ", style: TextStyle(fontWeight: FontWeight.bold)),
                  SizedBox(
                    width: 45,
                    height: 35,
                    child: TextFormField(
                      // Используем Key, чтобы поле обновлялось при сбросе настроек
                      key: ValueKey('cols_$_patternCols'), 
                      initialValue: _patternCols.toString(),
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      decoration: const InputDecoration(
                        contentPadding: EdgeInsets.zero,
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onFieldSubmitted: (val) {
                        int? newVal = int.tryParse(val);
                        if (newVal != null && newVal >= 1 && newVal <= 10) {
                          setState(() => _patternCols = newVal);
                          _schedulePreviewUpdate();
                        }
                      },
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8.0),
                    child: Text("x", style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  SizedBox(
                    width: 45,
                    height: 35,
                    child: TextFormField(
                      key: ValueKey('rows_$_patternRows'),
                      initialValue: _patternRows.toString(),
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      decoration: const InputDecoration(
                        contentPadding: EdgeInsets.zero,
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onFieldSubmitted: (val) {
                        int? newVal = int.tryParse(val);
                        if (newVal != null && newVal >= 1 && newVal <= 10) {
                          setState(() => _patternRows = newVal);
                          _schedulePreviewUpdate();
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _buildSlider("Отступ (px)", _patternSpacing, 0.0, 100.0, 0.0, (v) { setState(() => _patternSpacing = v); _schedulePreviewUpdate(); }, decimals: 0),
            ],
          ),

          // СЕКЦИЯ: Фильтры и Цвет
          ExpandableSection(
            title: "Цвет и Фильтры",
            isEnabled: _isFiltersEnabled,
            onToggle: (v) { setState(() => _isFiltersEnabled = v); _updatePreview(); },
            onReset: () { setState(() { _brightness = 1.0; _contrast = 1.0; _blur = 0.0; _sobel = 0.0; _invert = false; }); _updatePreview(); },
            children: [
              _buildSlider("Яркость", _brightness, 0.0, 2.0, AppDefaults.brightness, (v) { setState(() => _brightness = v); _schedulePreviewUpdate(); }, decimals: 2),
              _buildSlider("Контраст", _contrast, 0.0, 2.0, AppDefaults.contrast, (v) { setState(() => _contrast = v); _schedulePreviewUpdate(); }, decimals: 2),
              _buildSlider("Размытие", _blur, 0.0, 5.0, AppDefaults.blur, (v) { setState(() => _blur = v); _schedulePreviewUpdate(); }, decimals: 1),
              _buildSlider("Контуры (Sobel)", _sobel, 0.0, 1.0, AppDefaults.sobel, (v) { setState(() => _sobel = v); _schedulePreviewUpdate(); }, decimals: 2),
              SwitchListTile(
                title: const Text("Усилить края (Sharpen)"),
                value: _edgeEnhance,
                onChanged: (v) { setState(() => _edgeEnhance = v); _updatePreview(); },
              ),
              SwitchListTile(
                title: const Text("Инверсия цветов"),
                value: _invert,
                onChanged: (v) { setState(() => _invert = v); _updatePreview(); },
              ),
              SwitchListTile(
                title: const Text("Белый фон (для PNG)"),
                value: _isWhiteBackground,
                onChanged: (v) { setState(() => _isWhiteBackground = v); _updatePreview(); },
              ),
            ],
          ),

          // СЕКЦИЯ: Кисть
          ExpandableSection(
            title: "Кисть (Редактор)",
            isEnabled: _brush.isEnabled,
            onToggle: (v) { 
              setState(() => _brush.isEnabled = v); 
              if (!v) _brush.currentStroke.clear();
              _updatePreview(); 
            },
            onReset: () { 
              setState(() { 
                _brush.size = 5.0; _brush.colorIsBlack = true; _brush.isEraser = false; _brush.isLocked = false;
                _brush.clear(); 
              }); 
              _updatePreview(); 
            },
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("Блокировка рисования", style: TextStyle(fontWeight: FontWeight.bold)),
                  Switch(
                    value: _brush.isLocked, 
                    onChanged: (v) => setState(() => _brush.isLocked = v),
                  ),
                ],
              ),
              _buildSlider("Размер кисти", _brush.size, 1.0, 30.0, 5.0, (v) { setState(() => _brush.size = v); _updatePreview(); }, decimals: 0),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('Черный')),
                      ButtonSegment(value: false, label: Text('Белый')),
                    ],
                    selected: {_brush.colorIsBlack},
                    onSelectionChanged: (Set<bool> newSelection) {
                      setState(() => _brush.colorIsBlack = newSelection.first);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ElevatedButton.icon(
                    onPressed: () { setState(() => _brush.isEraser = !_brush.isEraser); },
                    icon: const Icon(Icons.cleaning_services, size: 16),
                    label: const Text("Ластик"),
                    style: ElevatedButton.styleFrom(backgroundColor: _brush.isEraser ? Colors.orange[100] : null),
                  ),
                  ElevatedButton.icon(
                    onPressed: () { 
                      setState(() { _brush.clear(); }); 
                      _updatePreview(); 
                    },
                    icon: const Icon(Icons.delete_sweep, size: 16),
                    label: const Text("Очистить"),
                  ),
                ],
              ),
              if (_brush.isEnabled) const Padding(
                padding: EdgeInsets.only(top: 8.0),
                child: Text(
                  "ПК: ЛКМ - Белый, ПКМ - Черный, 'E' - Ластик",
                  style: TextStyle(fontSize: 11, color: Colors.grey),
                  textAlign: TextAlign.center,
                ),
              )
            ],
          ),

          // СЕКЦИЯ: Бинаризация (Порог и Дизеринг)
          ExpandableSection(
            title: "Бинаризация (Печать)",
            isEnabled: _isBinarizeEnabled,
            onToggle: (v) { setState(() => _isBinarizeEnabled = v); _updatePreview(); },
            onReset: () { setState(() { _threshold = 128; _useDithering = false; }); _updatePreview(); },
            children: [
              _buildSlider("Порог", _threshold.toDouble(), 0, 255, AppDefaults.threshold.toDouble(), (v) { setState(() => _threshold = v.toInt()); _schedulePreviewUpdate(); }, decimals: 0),
              SwitchListTile(
                title: const Text("Дизеринг (Floyd-Steinberg)"),
                value: _useDithering,
                onChanged: (v) { setState(() => _useDithering = v); _updatePreview(); },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSlider(String label, double value, double min, double max, double defaultValue, Function(double) onChanged, {int decimals = 1}) {
    return PreciseSlider(
      label: label,
      value: value,
      min: min,
      max: max,
      defaultValue: defaultValue,
      decimals: decimals,
      onChanged: onChanged,
    );
  }

  Widget _buildImageArea() {
    // Если мы в режиме КАРТИНКИ и картинки нет - показываем кнопку выбора.
    // Если мы в режиме ТЕКСТА - кнопка выбора картинки не нужна.
    if (_currentMode == 0 && _cachedOriginal == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.image, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _pickImage,
              icon: const Icon(Icons.folder_open),
              label: const Text("Выбрать изображение"),
            )
          ],
        ),
      );
    }

      return LayoutBuilder(
      builder: (context, constraints) {
        return Listener(
          onPointerDown: (event) {
            if (!_brush.isEnabled || _brush.isLocked) return;
            bool isBlack = _brush.colorIsBlack;
            if (event.kind == PointerDeviceKind.mouse) {
              if (event.buttons == kSecondaryMouseButton) isBlack = true;
              if (event.buttons == kPrimaryMouseButton) isBlack = false;
            }
            _isDrawing = true;
            setState(() => _brush.currentStroke = [event.localPosition]);
          },
          onPointerMove: (event) {
            if (event.kind == PointerDeviceKind.mouse) {
              setState(() => _hoverPos = event.localPosition);
            }
            if (_isDrawing && _brush.isEnabled && !_brush.isLocked) {
              setState(() => _brush.currentStroke.add(event.localPosition));
            }
          },
          onPointerUp: (event) {
            if (_isDrawing) {
              _isDrawing = false;
              _commitStroke(constraints.biggest);
            }
          },
          child: GestureDetector(
            onPanStart: (details) {
              if (!_brush.isEnabled || _brush.isLocked) return;
              _isDrawing = true;
              setState(() => _brush.currentStroke = [details.localPosition]);
            },
            onPanUpdate: (details) {
              if (_isDrawing && _brush.isEnabled && !_brush.isLocked) {
                setState(() => _brush.currentStroke.add(details.localPosition));
              }
            },
            onPanEnd: (details) {
              if (_isDrawing) {
                _isDrawing = false;
                _commitStroke(constraints.biggest);
              }
            },
            child: Stack(
              children: [
                Positioned.fill(
                  child: _isProcessing 
                    ? const Center(child: CircularProgressIndicator())
                    : _previewImage != null
                      ? PixelImageWidget(image: _previewImage)
                      : const SizedBox(),
                ),
                
                // Оверлей для плавного рисования
                if (_brush.isEnabled)
                  Positioned.fill(
                    child: CustomPaint(
                      painter: BrushOverlayPainter(
                        stroke: _brush.currentStroke,
                        previewSize: _previewImage != null ? Size(_previewImage!.width.toDouble(), _previewImage!.height.toDouble()) : Size.zero,
                        brushSize: _brush.size,
                        originalWidth: _cachedOriginal != null ? _cachedOriginal!.width.toDouble() : 1.0,
                        color: _brush.colorIsBlack ? Colors.black : Colors.white,
                        isEraser: _brush.isEraser,
                        hoverPos: _hoverPos,
                      ),
                    ),
                  ),
                  
                if (_currentMode == 0)
                  Positioned(
                    top: 8, right: 8,
                    child: FloatingActionButton.small(
                      onPressed: _pickImage,
                      child: const Icon(Icons.edit),
                    ),
                  )
              ],
            ),
          ),
        );
      }
    );
  }

  void _showDeviceListDialog() async {
    if (_printer.btState != BluetoothAdapterState.on) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Включите Bluetooth!')));
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) {
        return ListenableBuilder(
          listenable: _printer,
          builder: (context, _) {
            return AlertDialog(
              title: const Text('Выбор принтера'),
              content: SizedBox(
                width: double.maxFinite,
                height: 400,
                child: Column(
                  children: [
                    if (!_printer.isConnected)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: ElevatedButton.icon(
                          onPressed: _printer.isScanning ? null : () => _printer.startScan(),
                          icon: _printer.isScanning ? const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2)) : const Icon(Icons.search),
                          label: Text(_printer.isScanning ? "Поиск..." : "Сканировать"),
                        ),
                      ),
                    Expanded(
                      child: _printer.scanResults.isEmpty
                          ? const Center(child: Text("Нет устройств. Нажмите Сканировать."))
                          : ListView.builder(
                              itemCount: _printer.scanResults.length,
                              itemBuilder: (c, i) {
                                final res = _printer.scanResults[i];
                                final name = res.advertisementData.advName.isNotEmpty 
                                    ? res.advertisementData.advName 
                                    : "Неизвестно";
                                final isPrinter = name.toLowerCase().contains('mxw01');

                                return Material(
                                  color: Colors.transparent,
                                  child: ListTile(
                                  leading: Icon(isPrinter ? Icons.print : Icons.devices, 
                                      color: isPrinter ? Colors.green : Colors.grey),
                                  title: Text(name),
                                  subtitle: Text("RSSI: ${res.rssi} dBm"),
                                  onTap: isPrinter ? () async {
                                    Navigator.pop(ctx);
                                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Подключение...')));
                                    await _printer.connect(res.device);
                                  } : null,
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Закрыть')),
              ],
            );
          }
        );
      }
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 20,
        title: const Center(
          child: Text('CatPrinter', 
          style: TextStyle(
            fontWeight: FontWeight.bold, 
            fontSize: 12
            )
          )
        ),
      backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          _buildBluetoothBar(),  
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWideScreen = constraints.maxWidth > 700 || (constraints.maxWidth > constraints.maxHeight && constraints.maxWidth > 500);
                
                if (isWideScreen) {
                  // Вид для ПК: Слева картинка, справа настройки
                  return Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Container(
                          color: Colors.grey[200],
                          padding: const EdgeInsets.all(16),
                          child: _buildImageArea(), // <-- ВЕРНУЛИ КАРТИНКУ
                        ),
                      ),
                      Container(
                        width: 350,
                        decoration: BoxDecoration(
                          border: Border(left: BorderSide(color: Colors.grey[300]!)),
                          color: Colors.white,
                        ),
                        child: Column(
                          children: [
                            Expanded(child: _buildFiltersPanel()), // <-- ВЕРНУЛИ ФИЛЬТРЫ
                            
                            // Блок кнопки печати и прогресс-бара
                            Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: ListenableBuilder(
                                listenable: _printer,
                                builder: (context, _) {
                                  // ЕСЛИ ИДЕТ ОТПРАВКА (Можно отменить)
                                  if (_printer.isTransmitting) {
                                    return SizedBox(
                                      width: double.infinity,
                                      height: 50,
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.red,
                                          side: const BorderSide(color: Colors.red, width: 2),
                                          padding: EdgeInsets.zero,
                                        ),
                                        onPressed: () {
                                          _printer.cancelPrint();
                                        },
                                        // МАГИЯ ПЛАВНОСТИ
                                        child: TweenAnimationBuilder<double>(
                                          tween: Tween<double>(begin: 0.0, end: _printer.printProgress),
                                          duration: const Duration(milliseconds: 300), // 300мс на плавное заполнение
                                          curve: Curves.easeOut,
                                          builder: (context, value, child) {
                                            return Stack(
                                              alignment: Alignment.center,
                                              children: [
                                                FractionallySizedBox(
                                                  widthFactor: value.clamp(0.0, 1.0),
                                                  child: Container(
                                                    decoration: BoxDecoration(
                                                      color: Colors.red[100],
                                                      borderRadius: BorderRadius.circular(5),
                                                    ),
                                                  ),
                                                ),
                                                Text(
                                                  "ОТПРАВКА: ${(value * 100).toInt()}% (СТОП)",
                                                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red, fontSize: 16),
                                                ),
                                              ],
                                            );
                                          },
                                        ),
                                      ),
                                    );
                                  } 
                                  
                                  // ЕСЛИ ПРИНТЕР ФИЗИЧЕСКИ ПЕЧАТАЕТ
                                  else if (_printer.isPrinterPrinting) {
                                    return SizedBox(
                                      width: double.infinity,
                                      height: 50,
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.blue,
                                          side: const BorderSide(color: Colors.blue, width: 2),
                                          padding: EdgeInsets.zero,
                                        ),
                                        onPressed: () {
                                          // Игнорируем нажатия
                                        },
                                        child: TweenAnimationBuilder<double>(
                                          tween: Tween<double>(begin: 0.0, end: _printer.printProgress),
                                          duration: const Duration(milliseconds: 100), // Чуть быстрее для таймера
                                          curve: Curves.linear,
                                          builder: (context, value, child) {
                                            return Stack(
                                              alignment: Alignment.center,
                                              children: [
                                                FractionallySizedBox(
                                                  widthFactor: value.clamp(0.0, 1.0),
                                                  child: Container(
                                                    decoration: BoxDecoration(
                                                      color: Colors.blue[100],
                                                      borderRadius: BorderRadius.circular(5),
                                                    ),
                                                  ),
                                                ),
                                                Text(
                                                  "ПЕЧАТЬ: ${(value * 100).toInt()}% (ЖДИТЕ...)",
                                                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue, fontSize: 16),
                                                ),
                                              ],
                                            );
                                          },
                                        ),
                                      ),
                                    );
                                  }
                                  // Обычная кнопка
                                  return SizedBox(
                                    width: double.infinity,
                                    height: 50,
                                    child: FilledButton.icon(
                                      onPressed: (_packedData == null || !_printer.isConnected) ? null : _startPrint,
                                      icon: const Icon(Icons.print),
                                      label: const Text("РАСПЕЧАТАТЬ"),
                                    ),
                                  );
                                },
                              ),
                            )
                          ],
                        ),
                      ),
                    ],
                  );
                } else {
                  // Вид для телефона: Вертикальный скролл
                  return SingleChildScrollView(
                    child: Column(
                      children: [
                        Container(
                          height: 300,
                          color: Colors.grey[200],
                          child: _buildImageArea(), // <-- ВЕРНУЛИ КАРТИНКУ
                        ),
                        
                        _buildFiltersPanel(), // <-- ВЕРНУЛИ ФИЛЬТРЫ
                        
                        Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: ListenableBuilder(
                            listenable: _printer,
                            builder: (context, _) {
                              // ЕСЛИ ИДЕТ ОТПРАВКА (Можно отменить)
                              if (_printer.isTransmitting) {
                                    return SizedBox(
                                      width: double.infinity,
                                      height: 50,
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.red,
                                          side: const BorderSide(color: Colors.red, width: 2),
                                          padding: EdgeInsets.zero,
                                        ),
                                        onPressed: () {
                                          _printer.cancelPrint();
                                        },
                                        // ВОТ ОНА, МАГИЯ ПЛАВНОСТИ
                                        child: TweenAnimationBuilder<double>(
                                          tween: Tween<double>(begin: 0.0, end: _printer.printProgress),
                                          duration: const Duration(milliseconds: 300), // 300мс на плавное заполнение
                                          curve: Curves.easeOut,
                                          builder: (context, value, child) {
                                            return Stack(
                                              alignment: Alignment.center,
                                              children: [
                                                FractionallySizedBox(
                                                  widthFactor: value.clamp(0.0, 1.0),
                                                  child: Container(
                                                    decoration: BoxDecoration(
                                                      color: Colors.red[100],
                                                      borderRadius: BorderRadius.circular(5),
                                                    ),
                                                  ),
                                                ),
                                                Text(
                                                  "ОТПРАВКА: ${(value * 100).toInt()}% (СТОП)",
                                                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red, fontSize: 16),
                                                ),
                                              ],
                                            );
                                          },
                                        ),
                                      ),
                                    );
                                  } 
                                  
                                  // ЕСЛИ ПРИНТЕР ФИЗИЧЕСКИ ПЕЧАТАЕТ
                                  else if (_printer.isPrinterPrinting) {
                                    return SizedBox(
                                      width: double.infinity,
                                      height: 50,
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.blue,
                                          side: const BorderSide(color: Colors.blue, width: 2),
                                          padding: EdgeInsets.zero,
                                        ),
                                        onPressed: () {
                                          // Игнорируем нажатия
                                        },
                                        child: TweenAnimationBuilder<double>(
                                          tween: Tween<double>(begin: 0.0, end: _printer.printProgress),
                                          duration: const Duration(milliseconds: 100), // Чуть быстрее для таймера
                                          curve: Curves.linear,
                                          builder: (context, value, child) {
                                            return Stack(
                                              alignment: Alignment.center,
                                              children: [
                                                FractionallySizedBox(
                                                  widthFactor: value.clamp(0.0, 1.0),
                                                  child: Container(
                                                    decoration: BoxDecoration(
                                                      color: Colors.blue[100],
                                                      borderRadius: BorderRadius.circular(5),
                                                    ),
                                                  ),
                                                ),
                                                Text(
                                                  "ПЕЧАТЬ: ${(value * 100).toInt()}% (ЖДИТЕ...)",
                                                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue, fontSize: 16),
                                                ),
                                              ],
                                            );
                                          },
                                        ),
                                      ),
                                    );
                                  }
                              // Обычная кнопка
                              return SizedBox(
                                width: double.infinity,
                                height: 50,
                                child: FilledButton.icon(
                                  onPressed: (_packedData == null || !_printer.isConnected) ? null : _startPrint,
                                  icon: const Icon(Icons.print),
                                  label: const Text("РАСПЕЧАТАТЬ"),
                                ),
                              );
                            },
                          ),
                        )
                      ],
                    ),
                  );
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}