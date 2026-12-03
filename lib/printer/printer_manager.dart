import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_settings.dart';
import '../app_defaults.dart';
import 'printer_protocol.dart';
import 'protocol_registry.dart';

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

  int _temperature = -1;
  int get temperature => _temperature;

  bool _isBusy = false;
  bool get isBusy => _isBusy;

  bool get supportsHeatControl => _protocol.supportsHeatControl;

  bool _isPrinterPrinting = false;
  bool _isTransmitting = false;
  bool get isTransmitting => _isTransmitting;

  /// Whether this advertised name belongs to the active protocol's printer.
  bool isSupportedPrinter(String name) => _protocol.matchesDeviceName(name);
  
  /// Service match first, name match as fallback for devices that do not
  /// advertise their services in the advertisement packet.
  bool isSupportedResult(ScanResult r) =>
      _protocol.matchesAdvertisement(
        r.advertisementData.serviceUuids.map((g) => g.toString()).toList(),
      ) || _protocol.matchesDeviceName(r.advertisementData.advName);

  String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');

  BluetoothAdapterState get btState => _btState;
  int get batteryLevel => _batteryLevel;
  bool get isConnected => _isConnected;
  bool get isScanning => _isScanning;
  List<ScanResult> get scanResults => _scanResults;
  String get deviceName => _device?.advName ?? _device?.remoteId.str ?? '';
  bool get isPrinterPrinting => _isPrinterPrinting;

  String? _firmwareVersion;
  String? get firmwareVersion => _firmwareVersion;

  bool _isAutoConnecting = false;
  bool get isAutoConnecting => _isAutoConnecting;
  bool _isConnecting = false;
  bool _autoConnectCancelled = false;
  Future<bool>? _autoConnectTask;
  bool _autoConnectEnabled = true;
  bool get autoConnectEnabled => _autoConnectEnabled;

  /// Bytes per raster row for the active protocol.
  int get widthBytes => _protocol.widthBytes;
  int get widthPx => _protocol.widthPx;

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

  /// Single place for control writes, so tracing lives in one spot.
  Future<void> _writeControl(List<int> bytes) async {
    if (BleDefaults.protocolTrace) debugPrint('TX ${_hex(bytes)}');
    await _char01!.write(bytes, withoutResponse: true);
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
      _temperature = -1;
      _firmwareVersion = null;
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
    }
  }

  // API for setings window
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
    _isScanning = true;
    notifyListeners();
    _scanSub = FlutterBluePlus.onScanResults.listen((results) {
      if (results.isNotEmpty) {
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
      merged[r.device.remoteId.str] = r;
    }
    _scanResults = merged.values.toList()
      ..sort((a, b) => b.rssi.compareTo(a.rssi));
  }

  Future<bool> connect(BluetoothDevice device) async {
    if (_isConnecting) {
      debugPrint('connect: already connecting, call ignored.');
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

      if (_char01 == null || _char03 == null) throw Exception('Required services not found');

      if (char02 != null) {
        await char02.setNotifyValue(true);
        await _notifySub?.cancel();
        _notifySub = char02.onValueReceived.listen(_parsePrinterResponse);
      }
      
      // initialization MXW01      
      await _writeControl(_protocol.versionRequest());//, withoutResponse: true); // version
      await Future.delayed(const Duration(milliseconds: 20));
      await _writeControl(_protocol.intensityCommand(_settings.heatIntensity));//, withoutResponse: true); // heat intensity 93
      await Future.delayed(const Duration(milliseconds: 20));
      await _writeControl(_protocol.statusRequest());//, withoutResponse: true); // status

      _device = device;
      _isConnected = true;

      // Watch connection state
      await _connSub?.cancel();
      _connSub = device.connectionState.listen((BluetoothConnectionState state) {
        if (state == BluetoothConnectionState.disconnected) {
          debugPrint('Printer disconnected.');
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
      debugPrint('Connected: ${device.remoteId.str} in ${sw.elapsedMilliseconds} ms');
      return true;
    } catch (e) {
      debugPrint('Connect error (${sw.elapsedMilliseconds} ms): $e');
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
    debugPrint('Connect/scan already running, call ignored.');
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
        debugPrint('Auto-connect preempted by manual scan.');
        return false;
      }
      debugPrint('Searching $lastId: attempt $i/$attempts (${windowSeconds}s)...');
      final target = await _scanForPrinter(lastId, windowSeconds);
      if (target != null) {
        debugPrint('Printer found, connecting...');
        if (await connect(target)) return true;
        debugPrint('Connect failed, retrying.');
      }
      if (i < attempts) {
        await Future.delayed(const Duration(seconds: BleDefaults.retryPauseSeconds));
      }
    }
    debugPrint('Printer $lastId not found after $attempts attempts.');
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
      debugPrint('Scan error: $e');
    }
    await _scanSub?.cancel();
    _scanSub = null;
    _isScanning = false;
    notifyListeners();
    return target;
  }

  Future<bool> reconnect() {
    _autoConnectCancelled = false;
    _autoConnectTask = _tryAutoConnect(manual: true);
    return _autoConnectTask!;
  }

  void _parsePrinterResponse(List<int> data) {
    if (BleDefaults.protocolTrace) debugPrint('RX ${_hex(data)}');

    final status = _protocol.parseNotification(data);
    if (status == null) return;
    if (status.batteryLevel != null) _batteryLevel = status.batteryLevel!;
    if (status.temperature != null) _temperature = status.temperature!;
        if (status.firmwareVersion != null) {
      _firmwareVersion = status.firmwareVersion;
      debugPrint('Printer firmware: $_firmwareVersion');
    }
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
    if (BleDefaults.protocolTrace) {
      debugPrint('Parsed: battery=$_batteryLevel% temp=$_temperature°C '
          'printing=${status.isPrinting} done=${status.printCompleted}');
    }
    notifyListeners();
  }

  bool _isCancelled = false;
  void cancelPrint() {
    _isCancelled = true;
    debugPrint('Print cancellation requested.');
  }

  Future<void> printImageData(List<int> data) async {
    if (!_isConnected || _char01 == null || _char03 == null) {
      debugPrint('Print aborted: printer not connected');
      return;
    }

    _isCancelled = false;
    _isBusy = true;
    _isTransmitting = true;
    _isPrinterPrinting = false;
    _printProgress = 0.0;
    notifyListeners();

    try {
      debugPrint('Initializing...');
      await _writeControl(_protocol.versionRequest());//, withoutResponse: true);
      await Future.delayed(const Duration(milliseconds: 20));
      await _writeControl(_protocol.intensityCommand(_settings.heatIntensity));//, withoutResponse: true);
      await Future.delayed(const Duration(milliseconds: 20));
      await _writeControl(_protocol.statusRequest());//, withoutResponse: true);
      await Future.delayed(const Duration(milliseconds: 100));

      // (Print Request, 0xA9)
      final int totalRows = data.length ~/ widthBytes;
      debugPrint('Sending print request (0xA9) for $totalRows rows...');
      await _writeControl(
        _protocol.printRequest(totalRows, widthBytes)
        //, withoutResponse: true,
      );

      // Waiting reply from printer
      await Future.delayed(const Duration(milliseconds: 100));

      // Send data chunks 480 bytes (10 lines)
      debugPrint('Sending raster (${data.length} bytes)...');
      for (int i = 0; i < data.length; i += _protocol.chunkSize) {
        if (_isCancelled) {
          debugPrint('Transfer aborted.');
          break; 
        }

        int end = (i + _protocol.chunkSize < data.length) ? i + _protocol.chunkSize : data.length;
        await _char03!.write(data.sublist(i, end), withoutResponse: true);

        _printProgress = end / data.length;
        notifyListeners(); 

        await Future.delayed(_protocol.interChunkDelay);
      }
      debugPrint('Raster sent. Waiting for completion...');
      
      if (_isCancelled) {
        debugPrint('Transfer cancelled by user.');
        _isBusy = false;
        _isTransmitting = false;
        _printProgress = 0.0;
        notifyListeners();
        return;
      }

      // Flush: tells the printer to start physical printing
      debugPrint('Flushing (0xAD)...');
      await _writeControl(_protocol.flushCommand());//, withoutResponse: true);
      
      _isTransmitting = false;
      _isPrinterPrinting = true;
      _printProgress = 0.0;
      debugPrint('Raster sent. Printer is printing...');
      notifyListeners();
      
      // Physical printing. The estimate only drives the bar fill rate; the
      // phase ends on 0xAA / status 0x00, never on the estimate running out.
      // Exiting by estimate was the cause of the stuck "PRINTING: 0%".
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
    
    } catch (e) {
      debugPrint('Print error: $e');
    } finally {
      debugPrint('Print job finished.');
      _isBusy = false;
      _isPrinterPrinting = false;
      _isTransmitting = false;
      _printProgress = 0.0;
      notifyListeners();
    }
  }

  // Feed Paper
  Future<void> feedPaper(int lines) async {
    if (!_isConnected || _char01 == null || _char03 == null) return;
    try {
      // initialization
      await _writeControl(_protocol.versionRequest());//, withoutResponse: true);
      await Future.delayed(const Duration(milliseconds: 20));
      await _writeControl(_protocol.intensityCommand(_settings.heatIntensity));//, withoutResponse: true);
      await Future.delayed(const Duration(milliseconds: 50));
      await _writeControl(
        _protocol.printRequest(lines, widthBytes)
        //, withoutResponse: true,
      );
      await Future.delayed(const Duration(milliseconds: 100));

      // Send empty data (0x00 = white color)
      List<int> blankData = List.filled(lines * widthBytes, 0x00);
      for (int i = 0; i < blankData.length; i += _protocol.chunkSize) {
        int end = (i + _protocol.chunkSize < blankData.length) ? i + _protocol.chunkSize : blankData.length;
        await _char03!.write(blankData.sublist(i, end), withoutResponse: true);
        await Future.delayed(_protocol.interChunkDelay);
      }

      await _writeControl(_protocol.flushCommand());//, withoutResponse: true);
    } catch (e) {
      debugPrint('Feed error: $e');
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