import 'dart:async';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import 'dart:math' as math;
import 'l10n/app_localizations.dart';
// Импортируем наши новые модули
import 'app_state.dart';
import 'app_settings.dart';
import 'app_scope.dart';
import 'app_defaults.dart';
import 'printer/printer_manager.dart';
import 'widgets/print_button.dart';
import 'widgets/bluetooth_bar.dart';
import 'widgets/filters_panel.dart';
import 'widgets/preview_area.dart';
import 'theme/app_theme.dart';
import 'theme/app_tokens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final settings = AppSettings();
  await settings.load();

  final state = AppState();
  final printer = PrinterManager(settings);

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
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: settings.locale,

      title: AppDefaults.appName,
            theme: AppTheme.light(
        settings.seedColor,
        surfaceSeed: settings.surfaceSeedColor,
        previewBackground: settings.previewBackground,
        exactAccent: settings.exactAccent,
      ),
      darkTheme: AppTheme.dark(
        settings.seedColor,
        surfaceSeed: settings.surfaceSeedColor,
        previewBackground: settings.previewBackground,
        exactAccent: settings.exactAccent,
      ),
      themeMode: settings.themeMode,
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
  }

  Future<void> _initAsync() async {
    _state.seedSampleText(
      AppLocalizations.of(context).sampleText(AppDefaults.appName),
    );
    await _loadSettings();
    await _retrieveLostData();
  }

  @override
  void dispose() {
    // Flush pending changes. AppState/PrinterManager outlive this screen,
    // so they are not disposed here.
    _state.saveSettings();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Когда приложение возвращается на экран, принудительно обновляем UI
    if (state == AppLifecycleState.resumed) {
      debugPrint("App resumed, refreshing UI...");

      if (mounted && _state.cachedOriginal != null && _state.currentMode == 0) {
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

  void _saveSettings() => _state.saveSettings();
  Future<void> _loadSettings() => _state.loadSettings();
  Future<void> _retrieveLostData() => _state.retrieveLostData();
  Future<void> _updatePreview() => _state.updatePreview();

  void _startPrint() async {
    final l = AppLocalizations.of(context);

    if (_state.packedData == null || !_printer.isConnected) return;
    
    // Окно подтверждения
    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.printConfirmTitle),
        content: Text(
          l.printConfirmRows(
            _state.packedData!.length ~/ _printer.widthBytes,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.printConfirmAction),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    // Используем уже готовые данные, которые были получены при обработке предпросмотра
    await _printer.printImageData(_state.packedData!);
    
    if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).printDone)),
        );
      }
  }

  @override
  Widget build(BuildContext context) {

    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 20,
        title: const Center(
          child: Text(AppDefaults.appName, 
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))
        ),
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
                          color: context.tokens.previewBackground,
                          padding: const EdgeInsets.all(16),
                          child: const PreviewArea(), // <-- ВЕРНУЛИ КАРТИНКУ
                        ),
                      ),
                      Container(
                        width: 350,
                        decoration: BoxDecoration(
                          border: Border(left: BorderSide(color: cs.outlineVariant)),
                          color: cs.surface,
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
                          color: context.tokens.previewBackground,
                          child: const PreviewArea(),
                        ),
                      ),

                      const Divider(height: 1, thickness: 1),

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