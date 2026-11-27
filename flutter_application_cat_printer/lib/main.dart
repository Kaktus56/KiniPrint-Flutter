import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/foundation.dart';

import 'package:flutter/services.dart'; // ДЛЯ КЛАВИАТУРЫ 
import 'package:flutter/gestures.dart'; // ДЛЯ МЫШИ 

import 'dart:math' as math;

// Импортируем наши новые модули
import 'app_state.dart';
import 'app_settings.dart';
import 'app_scope.dart';
import 'printer_manager.dart';
import 'brush_processor.dart';
import 'widgets/common.dart';
import 'widgets/print_button.dart';
import 'widgets/bluetooth_bar.dart';
import 'widgets/filters_panel.dart';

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
    ui.Image? get _previewImage => _state.previewImage;
    Uint8List? get _packedData => _state.packedData;
    bool get _isProcessing => _state.isProcessing;
    img.Image? get _cachedOriginal => _state.cachedOriginal;
    img.Image? get activeSourceImage => _state.activeSourceImage;

    int get _currentMode => _state.currentMode;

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

  void _saveSettings() => _state.saveSettings();
  Future<void> _loadSettings() => _state.loadSettings();
  Future<void> _retrieveLostData() => _state.retrieveLostData();
  Future<void> _updatePreview() => _state.updatePreview();
  void _commitStroke(Size widgetSize) => _state.commitStroke(widgetSize);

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
          const BluetoothBar(),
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
                            const Expanded(
                              child: SingleChildScrollView(
                                padding: EdgeInsets.all(8),
                                child: FiltersPanel(),
                              ),
                            ), // <-- ВЕРНУЛИ ФИЛЬТРЫ
                            // Блок кнопки печати и прогресс-бара (изменен)
                            Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: PrintButton(onPrint: _startPrint),
                            ),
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
                              const FiltersPanel(),  // ← без вложенного скролла
                              // Блок кнопки печати и прогресс-бара для телефона (аналогичен)
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 16.0),
                                child: PrintButton(onPrint: _startPrint),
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