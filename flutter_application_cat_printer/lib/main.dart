import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';

// Импортируем наши новые модули
import 'printer_manager.dart';
import 'image_processor.dart';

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
// КТОМНЫЙ ВИДЖЕТ
// ==========================================
class PreciseSlider extends StatefulWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final int decimals;
  final ValueChanged<double> onChanged;

  const PreciseSlider({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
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
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(widget.label, style: const TextStyle(fontWeight: FontWeight.w500)),
              SizedBox(
                width: 60,
                height: 30,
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

// ==========================================
// ПОЛЬЗОВАТЕЛЬСКИЙ ИНТЕРФЕЙС
// ==========================================
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});
  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  final PrinterManager _printer = PrinterManager();
  final ImagePicker _picker = ImagePicker();
  
  File? _originalFile;
  img.Image? _processedPreview;
  List<int>? _packedData;
  
  bool _isProcessing = false;
  bool _isPrinting = false;

  // Настройки фильтров
  double _brightness = 1.0;
  double _contrast = 1.0;
  int _threshold = 128;
  bool _useDithering = false;
  bool _isWhiteBackground = true; // true = белый фон, false = черный
  double _rotation = 0.0; // От -180 до 180
  double _scale = 1.0; // От 0.1 до 3.0
  bool _invert = false;
  double _blur = 0.0;
  double _sobel = 0.0;

  int _currentMode = 0; 
  final TextEditingController _textController = TextEditingController(text: "Привет, Cat Printer!\nЭто тестовый чек.");
  double _fontSize = 24.0;

  img.Image? _cachedOriginal;
  Timer? _previewDebounce;

  Future<void> _pickImage() async {
    final XFile? file = await _picker.pickImage(source: ImageSource.gallery);
    if (file != null) {
      final bytes = await file.readAsBytes();
      // Декодируем ОДИН раз и кэшируем
      _cachedOriginal = img.decodeImage(bytes);
      _originalFile = File(file.path);
      _updatePreview(); // Первый вызов без задержки
    }
  }

  Future<img.Image?> _generateTextImage(String text, double fontSize) async {
    if (text.isEmpty) return null;

    final TextPainter textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: Colors.black, // Текст всегда черный, фон мы сделаем отдельно
          fontSize: fontSize,
          fontFamily: 'Roboto', // Стандартный шрифт, можно будет поменять
        ),
      ),
      textDirection: TextDirection.ltr,
    );

    // 1. Вычисляем ширину. Принтер печатает 384px. 
    // Оставляем отступы по 8px с каждой стороны для красоты.
    textPainter.layout(maxWidth: 368); 

    // 2. Создаем холст нужного размера (высота зависит от кол-ва строк)
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    
    // Заливаем фон белым (чтобы наши фильтры потом правильно работали)
    canvas.drawRect(Rect.fromLTWH(0, 0, 384, textPainter.height + 16), Paint()..color = Colors.white);
    
    // Рисуем текст
    textPainter.paint(canvas, const Offset(8, 8)); // Небольшой отступ сверху и слева

    // 3. Превращаем холст в картинку
    final picture = recorder.endRecording();
    final uiImage = await picture.toImage(384, (textPainter.height + 16).toInt());
    final byteData = await uiImage.toByteData(format: ui.ImageByteFormat.png);
    
    // 4. Декодируем в формат библиотеки 'image'
    return img.decodeImage(byteData!.buffer.asUint8List());
  }

  void _resetFilters() {
    setState(() {
      _brightness = 1.0;
      _contrast = 1.0;
      _threshold = 128;
      _useDithering = false;
      _isWhiteBackground = true;
      _rotation = 0.0;
      _scale = 1.0;
      _invert = false;
      _blur = 0.0;
      _sobel = 0.0;
    });
    _schedulePreviewUpdate();
  }

  void _schedulePreviewUpdate() {
    _previewDebounce?.cancel();
    _previewDebounce = Timer(const Duration(milliseconds: 150), () {
    _updatePreview();
  });
  }

  Future<void> _updatePreview() async {
    if (_currentMode == 0 && _originalFile == null) return;
    setState(() => _isProcessing = true);

    try {
      img.Image? sourceImage;

      if (_currentMode == 0) {
        // Режим картинки
        if (_originalFile != null) {
           final bytes = await _originalFile!.readAsBytes();
           sourceImage = img.decodeImage(bytes);
        }
      } else {
        // Режим текста
        sourceImage = await _generateTextImage(_textController.text, _fontSize);
      }

      if (sourceImage == null) {
        setState(() => _isProcessing = false);
        return;
      }

      final processed = await ImageProcessor.processForPreview(
        sourceImage, _brightness, _contrast, _threshold, _useDithering, 
        _isWhiteBackground, _rotation, _scale, _invert, _blur, _sobel);
      
      final packed = await ImageProcessor.getPackedData(processed, _useDithering ? 128 : _threshold);

      setState(() {
        _processedPreview = processed;
        _packedData = packed;
      });
    } finally {
      setState(() => _isProcessing = false);
    }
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

    setState(() => _isPrinting = true);

    // Используем уже готовые данные, которые были получены при обработке предпросмотра
    await _printer.printImageData(_packedData!, 48);
    setState(() => _isPrinting = false);
    
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Готово!')));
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
            padding: const EdgeInsets.all(16),
            color: bgColor,
            child: Row(
              children: [
                Icon(icon, color: _printer.isConnected ? Colors.green[800] : Colors.grey[700]),
                const SizedBox(width: 12),
                Expanded(child: Text(status, style: TextStyle(color: textColor, fontWeight: FontWeight.bold))),
                if (showBattery)
                  Row(
                    children: [
                      Icon(Icons.battery_std, color: _printer.batteryLevel < 20 ? Colors.red : Colors.green[800]),
                      Text("${_printer.batteryLevel}%", style: const TextStyle(fontWeight: FontWeight.bold)),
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
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text("Настройки изображения", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              TextButton.icon(
                onPressed: _resetFilters,
                icon: const Icon(Icons.restart_alt, size: 18),
                label: const Text("Сброс"),
                style: TextButton.styleFrom(foregroundColor: Colors.red),
              )
            ],
          ),
          
          if (_currentMode == 1) // Показываем только в текстовом режиме
            _buildSlider("Размер шрифта", _fontSize, 10.0, 80.0, (v) { setState(() => _fontSize = v); _schedulePreviewUpdate(); }, decimals: 0),
          
          const SizedBox(height: 8),
          _buildSlider("Поворот", _rotation, -180, 180, (v) { setState(() => _rotation = v); _schedulePreviewUpdate(); }, decimals: 0),
          _buildSlider("Масштаб", _scale, 0.1, 3.0, (v) { setState(() => _scale = v); _schedulePreviewUpdate(); }, decimals: 2),
          _buildSlider("Порог", _threshold.toDouble(), 0, 255, (v) { setState(() => _threshold = v.toInt()); _schedulePreviewUpdate(); }, decimals: 0),
          _buildSlider("Яркость", _brightness, 0.0, 2.0, (v) { setState(() => _brightness = v); _schedulePreviewUpdate(); }, decimals: 2),
          _buildSlider("Контраст", _contrast, 0.0, 2.0, (v) { setState(() => _contrast = v); _schedulePreviewUpdate(); }, decimals: 2),
          _buildSlider("Размытие", _blur, 0.0, 5.0, (v) { setState(() => _blur = v); _schedulePreviewUpdate(); }, decimals: 1),
          _buildSlider("Контуры (Sobel)", _sobel, 0.0, 1.0, (v) { setState(() => _sobel = v); _schedulePreviewUpdate(); }, decimals: 2),
          SwitchListTile(
            title: const Text("Дизеринг (Floyd-Steinberg)"),
            value: _useDithering,
            onChanged: (v) { setState(() => _useDithering = v); _updatePreview(); },
          ),
          SwitchListTile(
            title: const Text("Инверсия цветов"),
            value: _invert,
            onChanged: (v) { setState(() => _invert = v); _updatePreview(); },
          ),
          SwitchListTile(
            title: const Text("Белый фон (иначе черный)"),
            value: _isWhiteBackground,
            onChanged: (v) { setState(() => _isWhiteBackground = v); _updatePreview(); },
          ),
        ],
      ),
    );
  }

  Widget _buildSlider(String label, double value, double min, double max, Function(double) onChanged, {int decimals = 1}) {
    return PreciseSlider(
      label: label,
      value: value,
      min: min,
      max: max,
      decimals: decimals,
      onChanged: onChanged,
    );
  }

    Widget _buildImageArea() {
    if (_currentMode == 1) {
      // === ТЕКСТОВЫЙ РЕЖИМ ===
      return Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            TextField(
              controller: _textController,
              maxLines: null, // Бесконечное количество строк
              keyboardType: TextInputType.multiline,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Введите текст для печати...',
                labelText: 'Текст чека',
              ),
              onChanged: (val) => _schedulePreviewUpdate(),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Container(
                color: Colors.grey[200],
                width: double.infinity,
                child: _isProcessing
                    ? const Center(child: CircularProgressIndicator())
                    : _processedPreview != null
                        ? Image.memory(
                            Uint8List.fromList(img.encodePng(_processedPreview!)),
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.none,
                            gaplessPlayback: true,
                          )
                        : const Center(child: Text("Введите текст для предпросмотра")),
              ),
            )
          ],
        ),
      );
    }

    // === РЕЖИМ КАРТИНКИ ===
    if (_originalFile == null) {
      return Center(
        // ... ваш старый код для пустой картинки ...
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

    return Stack(
      children: [
        // ... ваш старый код отображения картинки (Positioned.fill) ...
        Positioned.fill(
          child: _isProcessing 
            ? const Center(child: CircularProgressIndicator())
            : _processedPreview != null
              ? Image.memory(
                  Uint8List.fromList(img.encodePng(_processedPreview!)),
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.none,
                  gaplessPlayback: true,
                )
              : const SizedBox(),
        ),
        // ... кнопка перевыбора ...
        Positioned(
          top: 8, right: 8,
          child: FloatingActionButton.small(
            onPressed: _pickImage,
            child: const Icon(Icons.edit),
          ),
        )
      ],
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
      appBar: AppBar(title: const Text('Cat Printer')),
      body: Column(
        children: [
          _buildBluetoothBar(),

          // НОВАЯ ПАНЕЛЬ ВКЛАДОК
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Изображение'), icon: Icon(Icons.image)),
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

          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isDesktop = constraints.maxWidth > 800;
                
                if (isDesktop) {
                  // Вид для ПК: Слева картинка, справа настройки
                  return Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Container(
                          color: Colors.grey[200],
                          padding: const EdgeInsets.all(16),
                          child: _buildImageArea(),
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
                            Expanded(child: _buildFiltersPanel()),
                            Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: SizedBox(
                                width: double.infinity,
                                height: 50,
                                child: FilledButton.icon(
                                  onPressed: (_packedData == null || !_printer.isConnected || _isPrinting) ? null : _startPrint,
                                  icon: _isPrinting ? const CircularProgressIndicator(color: Colors.white) : const Icon(Icons.print),
                                  label: Text(_isPrinting ? "Печать..." : "РАСПЕЧАТАТЬ"),
                                ),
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
                          child: _buildImageArea(),
                        ),
                        _buildFiltersPanel(),
                        Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: FilledButton.icon(
                              onPressed: (_packedData == null || !_printer.isConnected || _isPrinting) ? null : _startPrint,
                              icon: _isPrinting ? const CircularProgressIndicator(color: Colors.white) : const Icon(Icons.print),
                              label: Text(_isPrinting ? "Печать..." : "РАСПЕЧАТАТЬ"),
                            ),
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