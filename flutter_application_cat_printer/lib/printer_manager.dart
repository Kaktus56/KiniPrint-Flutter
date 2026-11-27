import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  PrinterManager() { _initBluetooth(); }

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

  /* // OLD _initBluetooth
  Future<void> _initBluetooth() async {
    final prefs = await SharedPreferences.getInstance();
    _autoConnectEnabled = prefs.getBool('auto_connect_enabled') ?? true;
    _adapterSub = FlutterBluePlus.adapterState.listen((state) {
      _btState = state;
      if (state != BluetoothAdapterState.on) {
        _isConnected = false;
        _batteryLevel = -1;
        _char01 = null;
        _char03 = null;
        _device = null;
      } else {
        // Если Bluetooth включился, пробуем автоподключение
        _tryAutoConnect();
      }
      notifyListeners();
    });
  }
  */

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
            if (c.uuid.toString().toLowerCase().contains('ae01')) _char01 = c;
            if (c.uuid.toString().toLowerCase().contains('ae02')) char02 = c;
            if (c.uuid.toString().toLowerCase().contains('ae03')) _char03 = c;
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
      await _char01!.write(_makeCommandWithCrc(0xB1, [0x00]), withoutResponse: true); // версия
      await Future.delayed(const Duration(milliseconds: 20));
      await _char01!.write(_makeCommandWithCrc(0xA2, [0x5D]), withoutResponse: true); // интенсивность 93
      await Future.delayed(const Duration(milliseconds: 20));
      await _char01!.write(_makeCommandWithCrc(0xA1, [0x00]), withoutResponse: true); // статус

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
          _char01!.write(_makeCommandWithCrc(0xA1, [0x00]), withoutResponse: true);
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
    if (data.length < 6) return; // Слишком короткий пакет

    // Проверяем преамбулу (0x22, 0x21)
    if (data[0] != 0x22 || data[1] != 0x21) return;

    int command = data[2];
    int payloadLength = data[4] | (data[5] << 8);
    if (data.length < 6 + payloadLength) return; // Пакет обрезан

    List<int> payload = data.sublist(6, 6 + payloadLength);

    // Ответ на запрос статуса (0xA1)
    if (command == 0xA1) {
      if (payloadLength >= 4) {
        // Байт 9 (если считать с начала всего пакета) — это заряд батареи.
        // Но в payload это будет индекс 3 (6+3=9).
        int batteryLevel = payload[3];
        if (batteryLevel >= 0 && batteryLevel <= 100) {
          _batteryLevel = batteryLevel;
          notifyListeners();
        }

        // Байт 0 в payload (6-й в пакете) — это статус.
        // 0x00 — ожидание, 0x01 — печать, 0x02 — подача бумаги, и т.д.
        int status = payload[0];
        if (status == 0x01) {
          _isPrinterPrinting = true;
          debugPrint('Принтер начал печать...');
        } else if (status == 0x00 && _isPrinterPrinting) {
          _isPrinterPrinting = false;
          debugPrint('Принтер завершил печать.');
          notifyListeners();
        }
      }
    }

    // Уведомление о завершении печати (0xAA) — если принтер его шлёт
    if (command == 0xAA) {
      debugPrint('Принтер сообщил о завершении печати (0xAA).');
      _isPrinterPrinting = false;
      _printProgress = 0.0;
      notifyListeners();
    }
    
    if (data.length > 9 && data[2] == 0xA1) {
      int level = data[9];
      if (level >= 0 && level <= 100) {
        _batteryLevel = level;
        notifyListeners();
      }
    }
    
  }

  bool _isCancelled = false;
  void cancelPrint() {
    _isCancelled = true;
    debugPrint('Запрошена отмена печати!');
  }

  Future<void> printImageData(List<int> data, int widthBytes) async {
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
      await _char01!.write(_makeCommandWithCrc(0xB1, [0x00]), withoutResponse: true);
      await Future.delayed(const Duration(milliseconds: 20));
      await _char01!.write(_makeCommandWithCrc(0xA2, [0x5D]), withoutResponse: true);
      await Future.delayed(const Duration(milliseconds: 20));
      await _char01!.write(_makeCommandWithCrc(0xA1, [0x00]), withoutResponse: true);
      await Future.delayed(const Duration(milliseconds: 100));

      // Запрос на печать (Print Request, 0xA9)
      // Передаем высоту (в строках) и ширину (в байтах)
      int totalRows = data.length ~/ widthBytes;
      List<int> printRequestPayload = [
        totalRows & 0xFF, (totalRows >> 8) & 0xFF,
        widthBytes & 0xFF, (widthBytes >> 8) & 0xFF
      ];
      debugPrint('Отправка Print Request (0xA9) для $totalRows строк...');
      await _char01!.write(_makeCommandSimple(0xA9, printRequestPayload), withoutResponse: true);

      // Ждем подтверждения от принтера (опционально, но повышает стабильность)
      await Future.delayed(const Duration(milliseconds: 100));

      // Отправка данных растра чанками по 480 байт (10 строк)
      debugPrint('Отправка данных изображения (${data.length} байт)...');
      for (int i = 0; i < data.length; i += 480) {
        if (_isCancelled) { // <-- ПРОВЕРКА ОТМЕНЫ
          debugPrint('Печать прервана!');
          break; 
        }

        int end = (i + 480 < data.length) ? i + 480 : data.length;
        await _char03!.write(data.sublist(i, end), withoutResponse: true);

        // ОБНОВЛЯЕМ ПРОГРЕСС
        _printProgress = end / data.length;
        notifyListeners(); 

        await Future.delayed(const Duration(milliseconds: 15));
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
      await _char01!.write(_makeCommandSimple(0xAD, [0x00]), withoutResponse: true);
      
      _isTransmitting = false;
      _isPrinterPrinting = true;
      _printProgress = 0.0; // Сбрасываем полоску, теперь мы ждем печати
      debugPrint('Данные отправлены. Принтер печатает...');
      notifyListeners();

      // Симуляция времени печати (примерно 100 строк в секунду)
      // Если строк много, добавляем время.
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
      await _char01!.write(_makeCommandWithCrc(0xB1, [0x00]), withoutResponse: true);
      await Future.delayed(const Duration(milliseconds: 20));
      await _char01!.write(_makeCommandWithCrc(0xA2, [0x5D]), withoutResponse: true);
      await Future.delayed(const Duration(milliseconds: 50));

      // Запрос на печать нужного кол-ва строк
      List<int> printRequestPayload = [
        lines & 0xFF, (lines >> 8) & 0xFF,
        48 & 0xFF, 0x00 // Ширина 48 байт (384 пикселя)
      ];
      await _char01!.write(_makeCommandSimple(0xA9, printRequestPayload), withoutResponse: true);
      await Future.delayed(const Duration(milliseconds: 100));

      // Отправляем пустые данные (0x00 = белый цвет)
      List<int> blankData = List.filled(lines * 48, 0x00);
      for (int i = 0; i < blankData.length; i += 480) {
        int end = (i + 480 < blankData.length) ? i + 480 : blankData.length;
        await _char03!.write(blankData.sublist(i, end), withoutResponse: true);
        await Future.delayed(const Duration(milliseconds: 15));
      }

      await _char01!.write(_makeCommandSimple(0xAD, [0x00]), withoutResponse: true);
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

  // Утилиты CRC и сборки команд
  int _calculateCrc8(List<int> data) {
    int crc = 0x00;
    for (int byte in data) {
      crc ^= byte;
      for (int i = 0; i < 8; i++) {
        if ((crc & 0x80) != 0) crc = ((crc << 1) ^ 0x07) & 0xFF;
        else crc = (crc << 1) & 0xFF;
      }
    }
    return crc;
  }
  List<int> _makeCommandWithCrc(int cmd, List<int> payload) {
    int crc = _calculateCrc8(payload);
    return [0x22, 0x21, cmd, 0x00, payload.length & 0xFF, (payload.length >> 8) & 0xFF, ...payload, crc, 0xFF];
  }
  List<int> _makeCommandSimple(int cmd, List<int> payload) {
    return [0x22, 0x21, cmd, 0x00, payload.length & 0xFF, (payload.length >> 8) & 0xFF, ...payload, 0x00, 0x00];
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