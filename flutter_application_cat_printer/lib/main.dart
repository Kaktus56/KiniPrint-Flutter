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
import 'package:flutter/foundation.dart';

import 'package:flutter/services.dart'; // ДЛЯ КЛАВИАТУРЫ 
import 'package:flutter/gestures.dart'; // ДЛЯ МЫШИ 

import 'dart:math' as math;

// Импортируем наши новые модули
import 'app_defaults.dart';
import 'settings_manager.dart';
import 'printer_manager.dart';
import 'image_processor.dart';
import 'text_processor.dart';
import 'brush_processor.dart';
import 'widgets.dart';
import 'app_state.dart';
import 'app_settings.dart';
import 'app_scope.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final settings = AppSettings();
  await settings.load();

  final state = AppState();
  final printer = PrinterManager();

  runApp(
    AppSettingsScope(
      settings: settings,
      child: AppStateScope(
        state: state,
        child: PrinterScope(
          printer: printer,
          child: const MyApp(),
        ),
      ),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = AppSettingsScope.of(context);
    return MaterialApp(
      title: 'Cat Printer',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: settings.seedColor),
        useMaterial3: true,
      ),
      // darkTheme is intentionally omitted: hardcoded panel colors would break it.
      themeMode: settings.themeMode,
      locale: settings.locale,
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
    // App-level services live above MaterialApp (see app_scope.dart).
    // Cached here so dispose() can use them without touching BuildContext.
    late final AppState _state;
    late final PrinterManager _printer;
    bool _scopesBound = false;

    // Локальное состояние UI (остаётся в виджете)
    Offset? _hoverPos;
    bool _isDrawing = false;
    late final bool Function(KeyEvent) _eraserKeyHandler;

    // --- Переходные аксессоры: состояние теперь в AppState.
    // Исчезнут на шаге 2 при выносе виджетов. Тело UI не меняется. ---
    BrushProcessor get _brush => _state.brush;
    TextEditingController get _textController => _state.textController;
    ui.Image? get _previewImage => _state.previewImage;
    Uint8List? get _packedData => _state.packedData;
    bool get _isProcessing => _state.isProcessing;
    img.Image? get _cachedOriginal => _state.cachedOriginal;
    img.Image? get activeSourceImage => _state.activeSourceImage;

    Map<String, bool> get _expandedStates => _state.expandedStates;
    set _expandedStates(Map<String, bool> v) => _state.expandedStates = v;
    int get _currentMode => _state.currentMode;
    set _currentMode(int v) => _state.currentMode = v;
    TextAlign get _textAlign => _state.textAlign;
    set _textAlign(TextAlign v) => _state.textAlign = v;

    double get _brightness => _state.brightness;
    set _brightness(double v) => _state.brightness = v;
    double get _contrast => _state.contrast;
    set _contrast(double v) => _state.contrast = v;
    int get _threshold => _state.threshold;
    set _threshold(int v) => _state.threshold = v;
    bool get _useDithering => _state.useDithering;
    set _useDithering(bool v) => _state.useDithering = v;
    bool get _isWhiteBackground => _state.isWhiteBackground;
    set _isWhiteBackground(bool v) => _state.isWhiteBackground = v;
    double get _rotation => _state.rotation;
    set _rotation(double v) => _state.rotation = v;
    double get _scale => _state.scale;
    set _scale(double v) => _state.scale = v;
    bool get _invert => _state.invert;
    set _invert(bool v) => _state.invert = v;
    double get _blur => _state.blur;
    set _blur(double v) => _state.blur = v;
    double get _sobel => _state.sobel;
    set _sobel(double v) => _state.sobel = v;
    bool get _edgeEnhance => _state.edgeEnhance;
    set _edgeEnhance(bool v) => _state.edgeEnhance = v;
    double get _offsetX => _state.offsetX;
    set _offsetX(double v) => _state.offsetX = v;
    double get _offsetY => _state.offsetY;
    set _offsetY(double v) => _state.offsetY = v;
    double get _cropLeft => _state.cropLeft;
    set _cropLeft(double v) => _state.cropLeft = v;
    double get _cropRight => _state.cropRight;
    set _cropRight(double v) => _state.cropRight = v;
    double get _cropTop => _state.cropTop;
    set _cropTop(double v) => _state.cropTop = v;
    double get _cropBottom => _state.cropBottom;
    set _cropBottom(double v) => _state.cropBottom = v;
    bool get _flipH => _state.flipH;
    set _flipH(bool v) => _state.flipH = v;
    bool get _flipV => _state.flipV;
    set _flipV(bool v) => _state.flipV = v;
    bool get _isPatternEnabled => _state.isPatternEnabled;
    set _isPatternEnabled(bool v) => _state.isPatternEnabled = v;
    int get _patternCols => _state.patternCols;
    set _patternCols(int v) => _state.patternCols = v;
    int get _patternRows => _state.patternRows;
    set _patternRows(int v) => _state.patternRows = v;
    double get _patternSpacing => _state.patternSpacing;
    set _patternSpacing(double v) => _state.patternSpacing = v;
    double get _fontSize => _state.fontSize;
    set _fontSize(double v) => _state.fontSize = v;
    bool get _isCropEnabled => _state.isCropEnabled;
    set _isCropEnabled(bool v) => _state.isCropEnabled = v;
    bool get _isTransformEnabled => _state.isTransformEnabled;
    set _isTransformEnabled(bool v) => _state.isTransformEnabled = v;
    bool get _isFiltersEnabled => _state.isFiltersEnabled;
    set _isFiltersEnabled(bool v) => _state.isFiltersEnabled = v;
    bool get _isBinarizeEnabled => _state.isBinarizeEnabled;
    set _isBinarizeEnabled(bool v) => _state.isBinarizeEnabled = v;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_scopesBound) {
      // Subscribes the screen to AppState — same effect as the manual listener.
      _state = AppStateScope.of(context);
      // Non-subscribing: keeps printer progress ticks out of the whole screen.
      _printer = PrinterScope.read(context);
      _scopesBound = true;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _requestPermissions();

    // Загружаем настройки, потом восстанавливаем изображение
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initAsync();
    });

    _eraserKeyHandler = (event) {
    if (event is KeyDownEvent &&
      event.logicalKey == LogicalKeyboardKey.keyE &&
      _currentMode == 0 &&
      _brush.isEnabled) {
        setState(() => _brush.isEraser = !_brush.isEraser);
        return true;
      }
    return false;
    };
    HardwareKeyboard.instance.addHandler(_eraserKeyHandler);
  }

  Future<void> _initAsync() async {
    await _loadSettings();
    await _retrieveLostData();
  }

  @override
  void dispose() {
    // Flush pending changes. AppState/PrinterManager outlive this screen,
    // so they are not disposed here.
    _state.saveSettings();
    WidgetsBinding.instance.removeObserver(this);
    HardwareKeyboard.instance.removeHandler(_eraserKeyHandler);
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
    } else if (state == AppLifecycleState.paused) {
      // Пользователь уходит в другое приложение (например, в галерею)
      _saveSettings();
    }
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

  Future<void> _pickImage() async {
    final ok = await _state.pickImage();
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ошибка загрузки. Попробуйте другое фото.')),
      );
    }
  }

  void _resetAll() => _state.resetAll();
  void _saveSettingsDeferred() => _state.saveSettingsDeferred();
  void _saveSettings() => _state.saveSettings();
  Future<void> _loadSettings() => _state.loadSettings();
  Future<void> _retrieveLostData() => _state.retrieveLostData();
  void _schedulePreviewUpdate() => _state.schedulePreviewUpdate();
  Future<void> _updatePreview() => _state.updatePreview();
  void _commitStroke(Size widgetSize) => _state.commitStroke(widgetSize);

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

  Widget _buildFiltersContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ... весь существующий Column, который был внутри _buildFiltersPanel ...
        // (SegmentedButton, TextField, ExpandableSection-ы и т.д.)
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
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert),
                  tooltip: 'Меню',
                  onSelected: (value) {
                    if (value == 'reset_all') {
                      _resetAll();
                    } else if (value == 'about') {
                      showAboutDialog(
                        context: context,
                        applicationName: 'Cat Printer',
                        applicationVersion: 'v1.0.0',
                        applicationLegalese: 'Сделано с любовью для чековых принтеров.',
                      );
                    }
                  },
                  itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                    const PopupMenuItem<String>(
                      value: 'reset_all',
                      child: ListTile(
                        leading: Icon(Icons.restart_alt, color: Colors.red),
                        title: Text('Сбросить всё'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                    const PopupMenuItem<String>(
                      value: 'about',
                      child: ListTile(
                        leading: Icon(Icons.info_outline),
                        title: Text('О программе'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ],
                ),
              ],
            ),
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
            initiallyExpanded: _expandedStates['Трансформация'] ?? true,
            onExpandChanged: (v) { 
              _expandedStates['Трансформация'] = v;
              _saveSettingsDeferred();
            },
            isEnabled: _isTransformEnabled,
            onToggle: (v) { setState(() => _isTransformEnabled = v); _updatePreview(); },
            onReset: () { setState(() { 
                _rotation = AppDefaults.rotation; 
                _scale = AppDefaults.scale; 
                _offsetX = AppDefaults.offsetX; 
                _offsetY = AppDefaults.offsetY; 
                _flipH = AppDefaults.flipHorizontal; 
                _flipV = AppDefaults.flipVertical;
              }); _updatePreview(); },
            children: [
              _buildSlider("Поворот", _rotation, -180, 180, AppDefaults.rotation, (v) { setState(() => _rotation = v); _schedulePreviewUpdate(); }, decimals: 0),
              const Divider(),
              _buildSlider("Масштаб", _scale, 0.1, 3.0, AppDefaults.scale, (v) { setState(() => _scale = v); _schedulePreviewUpdate(); }, decimals: 2),
              const Divider(),
              _buildSlider("Сдвиг X", _offsetX, -200, 200, AppDefaults.offsetX, (v) { setState(() => _offsetX = v); _schedulePreviewUpdate(); }, decimals: 0),
              _buildSlider("Сдвиг Y", _offsetY, -200, 200, AppDefaults.offsetY, (v) { setState(() => _offsetY = v); _schedulePreviewUpdate(); }, decimals: 0),
              const Divider(),
              FlipControl(
                flipH: _flipH,
                flipV: _flipV,
                onFlipH: () { setState(() => _flipH = !_flipH); _updatePreview(); },
                onFlipV: () { setState(() => _flipV = !_flipV); _updatePreview(); },
              ),
              const Divider(),
            ],
          ),

          // СЕКЦИЯ: Кроп, Сдвиг и Отражение
          ExpandableSection(
            title: "Обрезать",
            initiallyExpanded: _expandedStates['Обрезать'] ?? true, // <-- ДОБАВИТЬ
            onExpandChanged: (v) {
              _expandedStates['Обрезать'] = v;
              _saveSettingsDeferred();
            },
            isEnabled: _isCropEnabled,
            onToggle: (v) { setState(() => _isCropEnabled = v); _updatePreview(); },
            onReset: () { 
              setState(() { 
                _cropLeft = AppDefaults.cropLeft; 
                _cropRight = AppDefaults.cropRight; 
                _cropTop = AppDefaults.cropTop; 
                _cropBottom = AppDefaults.cropBottom;  
              }); 
              _updatePreview(); 
            },
            children: [
              _buildSlider("Обрезка Слева", _cropLeft, 0.0, 0.8, AppDefaults.cropLeft, (v) { setState(() => _cropLeft = v); _schedulePreviewUpdate(); }, decimals: 2),
              _buildSlider("Обрезка Справа", _cropRight, 0.0, 0.8, AppDefaults.cropRight, (v) { setState(() => _cropRight = v); _schedulePreviewUpdate(); }, decimals: 2),
              _buildSlider("Обрезка Сверху", _cropTop, 0.0, 0.8, AppDefaults.cropTop, (v) { setState(() => _cropTop = v); _schedulePreviewUpdate(); }, decimals: 2),
              _buildSlider("Обрезка Снизу", _cropBottom, 0.0, 0.8, AppDefaults.cropBottom, (v) { setState(() => _cropBottom = v); _schedulePreviewUpdate(); }, decimals: 2),
            ],
          ),

          // СЕКЦИЯ: Паттерн (Сетка)
          ExpandableSection(
            title: "Паттерн (Сетка)",
            initiallyExpanded: _expandedStates['Паттерн (Сетка)'] ?? true, // <-- ДОБАВИТЬ
            onExpandChanged: (v) {
              _expandedStates['Паттерн (Сетка)'] = v;
              _saveSettingsDeferred();
            },
            isEnabled: _isPatternEnabled,
            onToggle: (v) { setState(() => _isPatternEnabled = v); _updatePreview(); },
            onReset: () { 
              setState(() { 
                _patternCols = AppDefaults.patternCols; 
                _patternRows = AppDefaults.patternRows; 
                _patternSpacing = AppDefaults.patternSpacing; 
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
            initiallyExpanded: _expandedStates['Цвет и Фильтры'] ?? true, // <-- ДОБАВИТЬ
            onExpandChanged: (v) {
              _expandedStates['Цвет и Фильтры'] = v;
              _saveSettingsDeferred();
            },
            isEnabled: _isFiltersEnabled,
            onToggle: (v) { setState(() => _isFiltersEnabled = v); _updatePreview(); },
            onReset: () { setState(() { 
              _brightness = AppDefaults.brightness; 
              _contrast = AppDefaults.contrast; 
              _blur = AppDefaults.blur; 
              _sobel = AppDefaults.sobel; 
              _invert = AppDefaults.invert; 
              }); _updatePreview(); },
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
            initiallyExpanded: _expandedStates['Кисть (Редактор)'] ?? true, // <-- ДОБАВИТЬ
            onExpandChanged: (v) {
              _expandedStates['Кисть (Редактор)'] = v;
              _saveSettingsDeferred();
            },
            isEnabled: _brush.isEnabled,
            onToggle: (v) { 
              setState(() => _brush.isEnabled = v); 
              if (!v) _brush.currentStroke.clear();
              _updatePreview(); 
            },
            onReset: () { 
              setState(() { 
                _brush.size = AppDefaults.brushSize; 
                _brush.colorIsBlack = AppDefaults.brushColorIsBlack; 
                _brush.isEraser = AppDefaults.brushIsEraser; 
                _brush.isLocked = AppDefaults.brushIsLocked;
                _brush.clear(); 
              }); 
              _updatePreview(); 
            },
            children: [         
              LockControl(
                isLocked: _brush.isLocked,
                onToggle: (v) => setState(() => _brush.isLocked = v),
              ),
              _buildSlider("Размер кисти", _brush.size, AppDefaults.brushMinSize, AppDefaults.brushMaxSize, AppDefaults.brushSize, (v) { setState(() => _brush.size = v); }, decimals: 0),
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
            initiallyExpanded: _expandedStates['Бинаризация (Печать)'] ?? true, // <-- ДОБАВИТЬ
            onExpandChanged: (v) {
              _expandedStates['Бинаризация (Печать)'] = v;
              _saveSettingsDeferred();
            },
            isEnabled: _isBinarizeEnabled,
            onToggle: (v) { setState(() => _isBinarizeEnabled = v); _updatePreview(); },
            onReset: () { setState(() { 
              _threshold = AppDefaults.threshold; 
              _useDithering = AppDefaults.useDithering; 
              }); _updatePreview(); },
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
    );
  }

  Widget _buildFiltersPanel() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(8),
      child: _buildFiltersContent(),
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
                  child: RepaintBoundary(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (_previewImage != null) PixelImageWidget(image: _previewImage),
                        if (_isProcessing)
                          const ExcludeSemantics(
                            child: Center(child: CircularProgressIndicator()),
                          ),
                      ],
                    ),
                  ),
                ),
                
                // Оверлей для плавного рисования
                if (_brush.isEnabled)
                  Positioned.fill(
                    child: CustomPaint(
                      painter: BrushOverlayPainter(
                        stroke: _brush.currentStroke,
                        previewSize: _previewImage != null ? Size(_previewImage!.width.toDouble(), _previewImage!.height.toDouble()) : Size.zero,
                        brushSize: _brush.size,
                        originalWidth: activeSourceImage != null ? activeSourceImage!.width.toDouble() : 1.0,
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
                  // Вид для телефона: предпросмотр закреплён сверху, остальное прокручивается
                  final previewHeight = math.min(300.0, constraints.maxHeight * 0.45);
                  
                  return Column(
                    children: [
                      // 1. ЗАКРЕПЛЁННЫЙ ПРЕДПРОСМОТР
                      SizedBox(
                        height: previewHeight,
                        child: Container(
                          color: Colors.grey[200],
                          child: _buildImageArea(),
                        ),
                      ),

                      const Divider(height: 1, thickness: 1, color: Colors.black12),

                      // 2. ПРОКРУЧИВАЕМЫЕ НАСТРОЙКИ + КНОПКА
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            children: [
                              _buildFiltersContent(),  // ← без вложенного скролла
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 16.0),
                                child: ListenableBuilder(
                                  listenable: _printer,
                                  builder: (context, _) {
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
                                          onPressed: () => _printer.cancelPrint(),
                                          child: TweenAnimationBuilder<double>(
                                            tween: Tween<double>(begin: 0.0, end: _printer.printProgress),
                                            duration: const Duration(milliseconds: 300),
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
                                    } else if (_printer.isPrinterPrinting) {
                                      return SizedBox(
                                        width: double.infinity,
                                        height: 50,
                                        child: OutlinedButton(
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: Colors.blue,
                                            side: const BorderSide(color: Colors.blue, width: 2),
                                            padding: EdgeInsets.zero,
                                          ),
                                          onPressed: () {},
                                          child: TweenAnimationBuilder<double>(
                                            tween: Tween<double>(begin: 0.0, end: _printer.printProgress),
                                            duration: const Duration(milliseconds: 100),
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
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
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