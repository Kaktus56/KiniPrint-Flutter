import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;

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

  void _schedulePreviewUpdate() {
    _previewDebounce?.cancel();
    _previewDebounce = Timer(const Duration(milliseconds: 150), () {
    _updatePreview();
  });
  }

  Future<void> _updatePreview() async {
    if (_originalFile == null) return;
    setState(() => _isProcessing = true);

    try {
      final bytes = await _originalFile!.readAsBytes();
      if (_cachedOriginal == null) return;

      // Обрабатываем в фоне, чтобы не вешать UI (через compute в будущем, пока просто await)
      final processed = await ImageProcessor.processForPreview(
        _cachedOriginal!, _brightness, _contrast, _threshold, _useDithering, _isWhiteBackground);
      
      //final packed = await ImageProcessor.getPackedData(processed, _threshold);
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
          const Text("Настройки изображения", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          SwitchListTile(
            title: const Text("Белый фон (для PNG)"),
            value: _isWhiteBackground,
            onChanged: (v) { setState(() => _isWhiteBackground = v); _updatePreview(); },
          ),
          const SizedBox(height: 16),
          _buildSlider("Порог", _threshold.toDouble(), 0, 255, (v) { setState(() => _threshold = v.toInt()); _schedulePreviewUpdate(); }),
          _buildSlider("Яркость", _brightness, 0.0, 2.0, (v) { setState(() => _brightness = v); _updatePreview(); }),
          _buildSlider("Контраст", _contrast, 0.0, 2.0, (v) { setState(() => _contrast = v); _updatePreview(); }),
          SwitchListTile(
            title: const Text("Дизеринг (Floyd-Steinberg)"),
            value: _useDithering,
            onChanged: (v) { setState(() => _useDithering = v); _updatePreview(); },
          ),
        ],
      ),
    );
  }

  Widget _buildSlider(String label, double value, double min, double max, Function(double) onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("$label: ${value.toStringAsFixed(1)}"),
        Slider(value: value, min: min, max: max, onChanged: onChanged),
      ],
    );
  }

  Widget _buildImageArea() {
    if (_originalFile == null) {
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

    return Stack(
      children: [
        // Показываем предпросмотр (черно-белый)
        Positioned.fill(
          child: _isProcessing 
            ? const Center(child: CircularProgressIndicator())
            : _processedPreview != null
              ? Image.memory(
                  Uint8List.fromList(img.encodePng(_processedPreview!)),
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.none, // Чтобы пиксели были четкими
                  gaplessPlayback: true,
                )
              : const SizedBox(),
        ),
        // Кнопка перевыбора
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