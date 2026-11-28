import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

//import 'printer/protocols/mxw01.dart';
import 'app_settings.dart';
import 'printer/printer_protocol.dart';
import 'printer/protocol_registry.dart';

import 'app_defaults.dart';

class PrinterManager extends ChangeNotifier {
  BluetoothDevice? _device;
  BluetoothCharacteristic? _char01;
  BluetoothCharacteristic? _char03;
  BluetoothAdapterState _btState = BluetoothAdapterState.unknown;
  int _batteryLevel = -1;
  bool _isConnected = false;
  bool _isScanning = false;
  List<ScanResult> _scanResults = [];
  Timer? _batteryTimer;

  double _printProgress = 0.0;
  double get printProgress => _printProgress;

  bool _isBusy = false;
  bool get isBusy => _isBusy;

  bool _isPrinterPrinting = false;
  bool _isTransmitting = false;
  bool get isTransmitting => _isTransmitting;

  /// Whether this advertised name belongs to the active protocol's printer.
  bool isSupportedPrinter(String name) => _protocol.matchesDeviceName(name);
  
  // Геттеры...
  BluetoothAdapterState get btState => _btState;
  int get batteryLevel => _batteryLevel;
  bool get isConnected => _isConnected;
  bool get isScanning => _isScanning;
  List<ScanResult> get scanResults => _scanResults;
  String get deviceName => _device?.advName ?? _device?.remoteId.str ?? "Неизвестно";
  bool get isPrinterPrinting => _isPrinterPrinting;

  bool _isAutoConnecting = false;
  bool get isAutoConnecting => _isAutoConnecting;
  bool _isConnecting = false;
  bool _autoConnectCancelled = false;
  Future<bool>? _autoConnectTask;
  bool _autoConnectEnabled = true;
  bool get autoConnectEnabled => _autoConnectEnabled;

  StreamSubscription<BluetoothAdapterState>? _adapterSub;
  StreamSubscription<List<ScanResult>>? _scanSub;
  StreamSubscription<BluetoothConnectionState>? _connSub;
  StreamSubscription<List<int>>? _notifySub;

  final AppSettings _settings;
  late final PrinterProtocol _protocol;

  PrinterManager(this._settings) {
    _protocol = resolveProtocol(_settings.printerProtocolId);
    _initBluetooth();
  }

  Future<void> _initBluetooth() async {
    final prefs = await SharedPreferences.getInstance();
    _autoConnectEnabled = prefs.getBool('auto_connect_enabled') ?? true;
    _adapterSub = FlutterBluePlus.adapterState.listen(_applyAdapterState);
  }

  /// Single entry point for adapter changes: stream events and the Windows probe
  /// both go through here, so the UI can never disagree with the manager.
  void _applyAdapterState(BluetoothAdapterState state) {
    _btState = state;
    if (state != BluetoothAdapterState.on) {
      _isConnected = false;
      _batteryLevel = -1;
      _char01 = null;
      _char03 = null;
      _device = null;
      _scanResults = []; // stale devices are unreachable now
      _batteryTimer?.cancel();
      _batteryTimer = null;
    }
    notifyListeners();
    if (state == BluetoothAdapterState.on) {
      _autoConnectCancelled = false;
      _autoConnectTask = _tryAutoConnect();
      //_tryAutoConnect();
    }
  }

  // API для будущего окна настроек
  Future<void> setAutoConnectEnabled(bool value) async {
    _autoConnectEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('auto_connect_enabled', value);
    notifyListeners();
    if (value) _tryAutoConnect();
  }

  Future<void> startScan() async {
    if (_btState != BluetoothAdapterState.on) return;
    if (_isConnecting) return;
    // Manual scan preempts background auto-connect instead of being blocked by it.
    if (_isAutoConnecting) {
      _autoConnectCancelled = true;
      await FlutterBluePlus.stopScan();
      try { await _autoConnectTask; } catch (_) {}
    }
    await _scanSub?.cancel();
    //_scanResults = [];
    _isScanning = true;
    notifyListeners();
    _scanSub = FlutterBluePlus.onScanResults.listen((results) {
      if (results.isNotEmpty) {
        //_scanResults = results;
        _mergeScanResults(results);
        notifyListeners();
      }
    });
    try {
      await FlutterBluePlus.startScan(timeout: const Duration(seconds: BleDefaults.scanTimeoutSeconds));
    } catch (e) {
      debugPrint('Ошибка сканирования: $e');
    } finally {
      await _scanSub?.cancel();
      _scanSub = null;
      _isScanning = false;
      notifyListeners();
    }
  }

  void _mergeScanResults(List<ScanResult> fresh) {
    final merged = <String, ScanResult>{
      for (final r in _scanResults) r.device.remoteId.str: r,
    };
    for (final r in fresh) {
      merged[r.device.remoteId.str] = r; // свежий результат перезаписывает старый
    }
    _scanResults = merged.values.toList()
      ..sort((a, b) => b.rssi.compareTo(a.rssi)); // сильный сигнал сверху
  }

  Future<bool> connect(BluetoothDevice device) async {
    if (_isConnecting) {
      debugPrint('connect: уже идёт подключение — вызов проигнорирован.');
      return false;
    }
    _isConnecting = true;

    final sw = Stopwatch()..start();
    
    try {
      await FlutterBluePlus.stopScan();
      await device.connect(license: License.nonprofit, timeout: const Duration(seconds: BleDefaults.connectTimeoutSeconds));
      await Future.delayed(const Duration(milliseconds: BleDefaults.connectSettleMs));

      var services = await device.discoverServices();
      BluetoothCharacteristic? char02;
      for (var s in services) {
        if (s.uuid.toString().toLowerCase().contains('ae30')) {
          for (var c in s.characteristics) {
            final u = c.uuid.toString().toLowerCase();
            if (u.contains(_protocol.controlCharUuidPart)) _char01 = c;
            if (u.contains(_protocol.notifyCharUuidPart)) char02 = c;
            if (u.contains(_protocol.dataCharUuidPart)) _char03 = c;
          }
        }
      }

      if (_char01 == null || _char03 == null) throw Exception('Сервисы не найдены');

      if (char02 != null) {
        await char02.setNotifyValue(true);
        //char02.onValueReceived.listen(_parsePrinterResponse);
        await _notifySub?.cancel();
        _notifySub = char02.onValueReceived.listen(_parsePrinterResponse);
      }

      // Инициализация MXW01      
      await _char01!.write(_protocol.versionRequest(), withoutResponse: true); // версия
      await Future.delayed(const Duration(milliseconds: 20));
      await _char01!.write(_protocol.intensityCommand(_settings.heatIntensity), withoutResponse: true); // интенсивность 93
      await Future.delayed(const Duration(milliseconds: 20));
      await _char01!.write(_protocol.statusRequest(), withoutResponse: true); // статус

      _device = device;
      _isConnected = true;

      // Слушаем состояние подключения
      await _connSub?.cancel();
      _connSub = device.connectionState.listen((BluetoothConnectionState state) {
      //device.connectionState.listen((BluetoothConnectionState state) {
        if (state == BluetoothConnectionState.disconnected) {
          debugPrint('Принтер отключен.');
          _isConnected = false;
          _batteryLevel = -1;
          _device = null;
          _batteryTimer?.cancel();
          notifyListeners();
        }
      });

      _batteryTimer?.cancel();
      _batteryTimer = Timer.periodic(const Duration(seconds: BleDefaults.batteryPollSeconds), (_) {
        if (_isConnected && _char01 != null) {
          _char01!.write(_protocol.statusRequest(), withoutResponse: true);
        }
      });

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_printer_id', device.remoteId.str);
      await prefs.setString('last_printer_name', device.advName);

      notifyListeners();
      debugPrint('Подключено: ${device.remoteId.str} за ${sw.elapsedMilliseconds} мс');
      return true;
    } catch (e) {
      debugPrint('Ошибка подключения (${sw.elapsedMilliseconds} мс): $e');
      try { await device.disconnect(); } catch (_) {}
      _isConnected = false;
      _char01 = null;
      _char03 = null;
      _device = null;
      notifyListeners();
      return false;
    } finally {
      _isConnecting = false;
    }
  }

Future<bool> _tryAutoConnect({bool manual = false}) async {
  if (!manual && !_autoConnectEnabled) return false;
  if (_isConnected) return false;
  if (_isAutoConnecting || _isScanning) {
    debugPrint('Подключение/скан уже идёт — повторный вызов проигнорирован.');
    return false;
  }
  if (_btState != BluetoothAdapterState.on) return false;

  // Claim the slot BEFORE any await: otherwise a second caller slips in
  // during the prefs read and starts a concurrent scan.
  _isAutoConnecting = true;
  notifyListeners();

  final attempts = manual
        ? BleDefaults.reconnectAttempts
        : BleDefaults.autoConnectAttempts;
  final windowSeconds = manual
        ? BleDefaults.reconnectWindowSeconds
        : BleDefaults.autoConnectWindowSeconds;

  try {
    final prefs = await SharedPreferences.getInstance();
    final lastId = prefs.getString('last_printer_id');
    if (lastId == null) return false;

    for (int i = 1; i <= attempts; i++) {
      if (_autoConnectCancelled) {
        debugPrint('Автоподключение прервано ручным сканом.');
        return false;
      }
      debugPrint('Поиск принтера $lastId: попытка $i/$attempts (${windowSeconds}с)...');
      final target = await _scanForPrinter(lastId, windowSeconds);
      if (target != null) {
        debugPrint('Принтер найден, подключаемся...');
        if (await connect(target)) return true;
        debugPrint('Подключение не удалось, пробуем снова.');
      }
      if (i < attempts) {
        await Future.delayed(const Duration(seconds: BleDefaults.retryPauseSeconds));
      }
    }
    debugPrint('Принтер $lastId не найден после $attempts попыток.');
    return false;
  } finally {
    _isAutoConnecting = false;
    _isScanning = false;
    await _scanSub?.cancel();
    _scanSub = null;
    notifyListeners();
  }
}

  Future<BluetoothDevice?> _scanForPrinter(String lastId, int windowSeconds) async {
    _isScanning = true;
    notifyListeners();
    BluetoothDevice? target;
    await _scanSub?.cancel();
    _scanSub = FlutterBluePlus.onScanResults.listen((results) {
      if (target != null) return;
      for (final r in results) {
        if (r.device.remoteId.str == lastId) {
          target = r.device;
          FlutterBluePlus.stopScan();
          break;
        }
      }
    });
    try {
      await FlutterBluePlus.startScan(timeout: Duration(seconds: windowSeconds));
    } catch (e) {
      debugPrint('Ошибка сканирования: $e');
    }
    await _scanSub?.cancel();
    _scanSub = null;
    _isScanning = false;
    notifyListeners();
    return target;
  }

  //Future<bool> reconnect() => _tryAutoConnect(manual: true);

  Future<bool> reconnect() {
    _autoConnectCancelled = false;
    _autoConnectTask = _tryAutoConnect(manual: true);
    return _autoConnectTask!;
  }

  void _parsePrinterResponse(List<int> data) {
    final status = _protocol.parseNotification(data);
    if (status == null) return;
    if (status.batteryLevel != null) _batteryLevel = status.batteryLevel!;
    if (status.isPrinting == true && !_isPrinterPrinting && _isBusy) {
      _isPrinterPrinting = true;
      debugPrint('Printer started printing.');
    } else if (status.isPrinting == false && _isPrinterPrinting) {
      _isPrinterPrinting = false;
      debugPrint('Printer finished printing.');
    }
    if (status.printCompleted) {
      debugPrint('Printer reported print completion (0xAA).');
      _isPrinterPrinting = false;
      _printProgress = 0.0;
    }
    notifyListeners();
  }

  bool _isCancelled = false;
  void cancelPrint() {
    _isCancelled = true;
    debugPrint('Запрошена отмена печати!');
  }

  Future<void> printImageData(List<int> data) async {
    if (!_isConnected || _char01 == null || _char03 == null) {
      debugPrint('Печать отменена: принтер не подключен');
      return;
    }

    // Сбрасываем флаг отмены перед новой печатью
    _isCancelled = false;
    _isBusy = true;
    _isTransmitting = true;
    _isPrinterPrinting = false;
    _printProgress = 0.0;
    notifyListeners();

    try {
      // Инициализация (версия, интенсивность, статус)
      debugPrint('Инициализация...');
      await _char01!.write(_protocol.versionRequest(), withoutResponse: true);
      await Future.delayed(const Duration(milliseconds: 20));
      await _char01!.write(_protocol.intensityCommand(_settings.heatIntensity), withoutResponse: true);
      await Future.delayed(const Duration(milliseconds: 20));
      await _char01!.write(_protocol.statusRequest(), withoutResponse: true);
      await Future.delayed(const Duration(milliseconds: 100));

      // Запрос на печать (Print Request, 0xA9)
      // Передаем высоту (в строках) и ширину (в байтах)
      final int totalRows = data.length ~/ _protocol.widthBytes;
      debugPrint('Отправка Print Request (0xA9) для $totalRows строк...');
      await _char01!.write(
        _protocol.printRequest(totalRows, _protocol.widthBytes),
        withoutResponse: true,
      );

      // Ждем подтверждения от принтера (опционально, но повышает стабильность)
      await Future.delayed(const Duration(milliseconds: 100));

      // Отправка данных растра чанками по 480 байт (10 строк)
      debugPrint('Отправка данных изображения (${data.length} байт)...');
      for (int i = 0; i < data.length; i += _protocol.chunkSize) {
        if (_isCancelled) { // <-- ПРОВЕРКА ОТМЕНЫ
          debugPrint('Печать прервана!');
          break; 
        }

        int end = (i + _protocol.chunkSize < data.length) ? i + _protocol.chunkSize : data.length;
        await _char03!.write(data.sublist(i, end), withoutResponse: true);

        // ОБНОВЛЯЕМ ПРОГРЕСС
        _printProgress = end / data.length;
        notifyListeners(); 

        await Future.delayed(_protocol.interChunkDelay);
      }
      debugPrint('Данные отправлены. Ожидание завершения печати...');
      
      // Если пользователь отменил печать во время ОТПРАВКИ
      if (_isCancelled) {
        debugPrint('Отправка отменена пользователем.');
        _isBusy = false;
        _isTransmitting = false;
        _printProgress = 0.0;
        notifyListeners();
        return; // Выходим, не отправляя команду Flush (0xAD)
      }

      //  Отправляем команду завершения приёма данных (Начало физической печати)
      debugPrint('Завершение приёма данны (0xAD)...');
      await _char01!.write(_protocol.flushCommand(), withoutResponse: true);
      //await _char01!.write(_makeCommandSimple(0xAD, [0x00]), withoutResponse: true);
      
      _isTransmitting = false;
      _isPrinterPrinting = true;
      _printProgress = 0.0; // Сбрасываем полоску, теперь мы ждем печати
      debugPrint('Данные отправлены. Принтер печатает...');
      notifyListeners();

      // Симуляция времени печати (примерно 100 строк в секунду)
      // Если строк много, добавляем время.
      
      // Physical printing. The estimate only drives the bar fill rate; the
      // phase ends on 0xAA / status 0x00, never on the estimate running out.
      // Exiting by estimate was the cause of the stuck "ПЕЧАТЬ: 0%".
      final int estimatedSeconds = _protocol.estimatePrintSeconds(totalRows);
      final int safetySeconds = (estimatedSeconds * 3).clamp(30, 180).toInt();
      final sw = Stopwatch()..start();
      // Grace period: right after 0xAD the printer may briefly still report
      // "standby"; that must not end the phase immediately.
      while (sw.elapsedMilliseconds < safetySeconds * 1000 &&
          (_isPrinterPrinting || sw.elapsedMilliseconds < 2000)) {
        await Future.delayed(const Duration(milliseconds: 250));
        final t = sw.elapsedMilliseconds / 1000.0 / estimatedSeconds;
        _printProgress = t.clamp(0.0, 0.99).toDouble();
        notifyListeners();
      }
      if (_isPrinterPrinting) {
        debugPrint('Print completion not confirmed within ${safetySeconds}s.');
      }

      /*
      int estimatedSeconds = (totalRows / 100).round();
      if (estimatedSeconds < 2) estimatedSeconds = 2; // Минимум 2 секунды
      
      int elapsed = 0;      
      while (_isPrinterPrinting && elapsed < estimatedSeconds) {
        await Future.delayed(const Duration(seconds: 1));
        elapsed++;
        // Плавно заполняем прогресс до 99%
        _printProgress = elapsed / estimatedSeconds;
        if (_printProgress > 0.99) _printProgress = 0.99; 
        notifyListeners();

        // Если принтер прислал 0xAA раньше, цикл прервется
      }
      */
    
    } catch (e) {
      debugPrint('Ошибка во время печати: $e');
    } finally {
      debugPrint('Печать завершена.');
      _isBusy = false;
      _isPrinterPrinting = false;
      _isTransmitting = false;
      _printProgress = 0.0;
      notifyListeners();
    }
  }

  // Прокрутка бумаги
  Future<void> feedPaper(int lines) async {
    if (!_isConnected || _char01 == null || _char03 == null) return;
    try {
      // Инициализация (как перед обычной печатью)
      await _char01!.write(_protocol.versionRequest(), withoutResponse: true);
      await Future.delayed(const Duration(milliseconds: 20));
      await _char01!.write(_protocol.intensityCommand(_settings.heatIntensity), withoutResponse: true);
      await Future.delayed(const Duration(milliseconds: 50));
      // Запрос на печать нужного кол-ва строк
      await _char01!.write(
        _protocol.printRequest(lines, _protocol.widthBytes),
        withoutResponse: true,
      );
      await Future.delayed(const Duration(milliseconds: 100));

      // Отправляем пустые данные (0x00 = белый цвет)
      List<int> blankData = List.filled(lines * _protocol.widthBytes, 0x00);
      for (int i = 0; i < blankData.length; i += _protocol.chunkSize) {
        int end = (i + _protocol.chunkSize < blankData.length) ? i + _protocol.chunkSize : blankData.length;
        await _char03!.write(blankData.sublist(i, end), withoutResponse: true);
        await Future.delayed(_protocol.interChunkDelay);
      }

      await _char01!.write(_protocol.flushCommand(), withoutResponse: true);
      //await _char01!.write(_makeCommandSimple(0xAD, [0x00]), withoutResponse: true);
    } catch (e) {
      debugPrint('Ошибка прокрутки: $e');
    }
  }

  Future<void> disconnect() async {
    _batteryTimer?.cancel();
    _batteryTimer = null;
    try {
      await _device?.disconnect();
    } catch (_) {}
    _isConnected = false;
    _device = null;
    _char01 = null;
    _char03 = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _batteryTimer?.cancel();
    _adapterSub?.cancel();
    _scanSub?.cancel();
    _connSub?.cancel();
    _notifySub?.cancel();
    super.dispose();
  }
}