import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'package:flutter/foundation.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cat Printer Scanner',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const ScanScreen(),
    );
  }
}

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  List<ScanResult> _scanResults = [];
  bool _isScanning = false;
  StreamSubscription<List<ScanResult>>? _scanSubscription;
  StreamSubscription<BluetoothAdapterState>? _adapterStateSubscription;
  BluetoothAdapterState _adapterState = BluetoothAdapterState.unknown;

  @override
  void initState() {
    super.initState();
    // Слушаем состояние Bluetooth-адаптера
    _adapterStateSubscription = FlutterBluePlus.adapterState.listen((state) {
      setState(() {
        _adapterState = state;
      });
      if (state == BluetoothAdapterState.on && _isScanning == false && _scanResults.isEmpty) {
        // Можно автоматически запустить сканирование, если адаптер включен
        // startScan(); 
      }
    });
  }

  @override
  void dispose() {
    _scanSubscription?.cancel();
    _adapterStateSubscription?.cancel();
    FlutterBluePlus.stopScan();
    super.dispose();
  }

  Future<void> startScan() async {
    if (!(await FlutterBluePlus.isSupported)) {
      debugPrint("Bluetooth не поддерживается на этом устройстве.");
      return;
    }
    // Не запускаем сканирование, если Bluetooth выключен
    if (_adapterState != BluetoothAdapterState.on) {
      _showSnackBar('Пожалуйста, включите Bluetooth.');
      return;
    }

    setState(() {
      _scanResults = [];
      _isScanning = true;
    });

    // Слушаем результаты сканирования
    _scanSubscription = FlutterBluePlus.onScanResults.listen((results) {
      if (results.isNotEmpty) {
        setState(() {
          _scanResults = results;
        });
      }
    }, onError: (e) {
      _showSnackBar('Ошибка сканирования: $e');
    });

    // Запускаем сканирование с таймаутом
    try {
      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 15));
    } catch (e) {
      _showSnackBar('Не удалось начать сканирование: $e');
    } finally {
      // Когда сканирование завершится (по таймауту или вручную), обновим состояние
      setState(() {
        _isScanning = false;
      });
    }
  }

    // Вспомогательная функция для расчёта CRC-8 (Dallas/Maxim)
  int _calculateCrc8(List<int> data) {
    int crc = 0x00;
    for (int byte in data) {
      crc ^= byte;
      for (int i = 0; i < 8; i++) {
        if ((crc & 0x80) != 0) {
          crc = ((crc << 1) ^ 0x07) & 0xFF;
        } else {
          crc = (crc << 1) & 0xFF;
        }
      }
    }
    return crc;
  }

  // Собирает кадр с CRC и завершающим 0xFF
  List<int> _makeCommandWithCrc(int commandId, List<int> payload) {
    int crc = _calculateCrc8(payload);
    int len = payload.length;
    return [
      0x22, 0x21, commandId, 0x00,
      len & 0xFF, (len >> 8) & 0xFF,
      ...payload,
      crc, 0xFF,
    ];
  }

  // Собирает кадр без CRC (с нулями на месте контрольной суммы)
  List<int> _makeCommandSimple(int commandId, List<int> payload) {
    int len = payload.length;
    return [
      0x22, 0x21, commandId, 0x00,
      len & 0xFF, (len >> 8) & 0xFF,
      ...payload,
      0x00, 0x00,
    ];
  }

  Future<void> printTestPattern(BluetoothDevice device) async {
    await FlutterBluePlus.stopScan();
    debugPrint('Подключение к ${device.remoteId}...');

    try {
      await device.connect(
        license: License.nonprofit,
        timeout: const Duration(seconds: 10),
      );
      debugPrint('Подключено!');

      await Future.delayed(const Duration(milliseconds: 500));

      List<BluetoothService> services = await device.discoverServices();
      BluetoothService? printerService;
      for (var s in services) {
        if (s.uuid.toString().toLowerCase().contains('ae30')) {
          printerService = s;
          break;
        }
      }

      if (printerService == null) {
        debugPrint('Сервис ae30 не найден!');
        return;
      }

      BluetoothCharacteristic? char01;
      BluetoothCharacteristic? char02;
      BluetoothCharacteristic? char03;
      for (var c in printerService.characteristics) {
        if (c.uuid.toString().toLowerCase().contains('ae01')) char01 = c;
        if (c.uuid.toString().toLowerCase().contains('ae02')) char02 = c;
        if (c.uuid.toString().toLowerCase().contains('ae03')) char03 = c;
      }

      if (char01 == null || char03 == null) {
        debugPrint('Не найдены характеристики ae01 или ae03!');
        return;
      }

      // Включаем уведомления, чтобы видеть ответы принтера
      if (char02 != null) {
        await char02.setNotifyValue(true);
        char02.onValueReceived.listen((value) {
          debugPrint('Ответ от принтера: $value');
        });
      }

      // --- Последовательность инициализации ---
      debugPrint('Инициализация (B1, A2, A1)...');
      // B1: [0x00] (CRC = 0x00)
      await char01.write(_makeCommandWithCrc(0xB1, [0x00]), withoutResponse: true);
      await Future.delayed(const Duration(milliseconds: 20));

      // A2: [0x5D] (установка интенсивности, CRC вычисляется)
      await char01.write(_makeCommandWithCrc(0xA2, [0x5D]), withoutResponse: true);
      await Future.delayed(const Duration(milliseconds: 20));

      // A1: [0x00] (запрос статуса)
      await char01.write(_makeCommandWithCrc(0xA1, [0x00]), withoutResponse: true);
      await Future.delayed(const Duration(milliseconds: 100)); // Даём принтеру время ответить

      // --- Запрос на печать (A9) ---
      // Высота = 30 строк (0x1E), ширина = 48 байт (0x30)
      List<int> printRequestPayload = [0x1E, 0x00, 0x30, 0x00];
      List<int> cmdA9 = _makeCommandSimple(0xA9, printRequestPayload);
      debugPrint('Отправка A9 (Print Request): $cmdA9');
      await char01.write(cmdA9, withoutResponse: true);
      await Future.delayed(const Duration(milliseconds: 100));

      // --- Отправка данных растра (AE03) ---
      debugPrint('Отправка данных изображения...');
      List<int> testImageData = List.filled(48 * 30, 0xFF); // 30 строк чёрного

      // Отправляем кусками по 20 байт, как в рабочем Python-скрипте
      for (int i = 0; i < testImageData.length; i += 20) {
        int end = (i + 20 < testImageData.length) ? i + 20 : testImageData.length;
        List<int> chunk = testImageData.sublist(i, end);
        await char03.write(chunk, withoutResponse: true);
        await Future.delayed(const Duration(milliseconds: 10));
      }

      // --- Завершение печати (AD) ---
      List<int> cmdAD = _makeCommandSimple(0xAD, [0x00]);
      debugPrint('Отправка AD (Flush): $cmdAD');
      await char01.write(cmdAD, withoutResponse: true);

      debugPrint('Данные отправлены. Ждём печати...');
      await Future.delayed(const Duration(seconds: 5));

      await device.disconnect();
      debugPrint('Отключено.');

    } catch (e) {
      debugPrint('Ошибка: $e');
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Поиск принтера'),
      ),
      body: Column(
        children: [
          Expanded(
            child: _scanResults.isEmpty
                ? Center(
                    child: Text(_isScanning
                        ? 'Сканирование...'
                        : 'Нажмите "Сканировать", чтобы найти устройства'),
                  )
                : ListView.builder(
                    itemCount: _scanResults.length,
                    itemBuilder: (context, index) {
                      final result = _scanResults[index];
                      final device = result.device;
                      final name = result.advertisementData.advName.isNotEmpty
                          ? result.advertisementData.advName
                          : 'Неизвестное устройство';
                      final isPrinter = name.toLowerCase().contains('mxw01');

                      return ListTile(
                        leading: Icon(
                          isPrinter ? Icons.print : Icons.devices_other,
                          color: isPrinter ? Colors.green : Colors.grey,
                        ),
                        title: Text(name),
                        subtitle: Text('ID: ${device.remoteId.str}'),
                        trailing: isPrinter ? const Icon(Icons.chevron_right) : null,
                        // --- САМОЕ ВАЖНОЕ ИЗМЕНЕНИЕ: ДОБАВЛЯЕМ onTap ---
                        onTap: isPrinter ? () => printTestPattern(device) : null,
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isScanning ? null : startScan,
        icon: _isScanning
            ? const SizedBox(
                width: 20, height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.search),
        label: Text(_isScanning ? 'Поиск...' : 'Сканировать'),
      ),
    );
  }
}