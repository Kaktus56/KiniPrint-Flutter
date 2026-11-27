// Visuals and behavior are unchanged.
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../app_scope.dart';

/// Shows the printer picker. Warns and returns if Bluetooth is off.
Future<void> showDeviceListDialog(BuildContext context) async {
  final printer = PrinterScope.read(context);
  if (printer.btState != BluetoothAdapterState.on) {
    
    // TEMP probe: будит ли вызов платформы стрим адаптера на Windows?
    final supported = await FlutterBluePlus.isSupported;
    debugPrint('isSupported=$supported, btState=${printer.btState}');
    
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Включите Bluetooth!')),
    );
    return;
  }
  await showDialog<void>(
    context: context,
    builder: (_) => const DeviceListDialog(),
  );
}

class DeviceListDialog extends StatelessWidget {
  const DeviceListDialog({super.key});

  @override
  Widget build(BuildContext context) {
    // Subscribes only this dialog: scan results rebuild the list, not the screen.
    final printer = PrinterScope.of(context);

    return AlertDialog(
      title: const Text('Выбор принтера'),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: Column(
          children: [
            if (!printer.isConnected)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ElevatedButton.icon(
                  onPressed: printer.isScanning ? null : () => printer.startScan(),
                  icon: printer.isScanning
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.search),
                  label: Text(printer.isScanning ? 'Поиск...' : 'Сканировать'),
                ),
              ),
            Expanded(
              child: printer.scanResults.isEmpty
                  ? const Center(child: Text('Нет устройств. Нажмите Сканировать.'))
                  : ListView.builder(
                      itemCount: printer.scanResults.length,
                      itemBuilder: (c, i) {
                        final res = printer.scanResults[i];
                        final name = res.advertisementData.advName.isNotEmpty
                            ? res.advertisementData.advName
                            : 'Неизвестно';
                        // TODO(step 3): ask the protocol instead of hardcoding 'mxw01'.
                        final isPrinter = name.toLowerCase().contains('mxw01');
                        return Material(
                          color: Colors.transparent,
                          child: ListTile(
                            leading: Icon(
                              isPrinter ? Icons.print : Icons.devices,
                              color: isPrinter ? Colors.green : Colors.grey,
                            ),
                            title: Text(name),
                            subtitle: Text('RSSI: ${res.rssi} dBm'),
                            onTap: isPrinter
                                ? () async {
                                    // Capture before pop: the dialog context dies with the route.
                                    final messenger = ScaffoldMessenger.of(context);
                                    Navigator.pop(context);
                                    messenger.showSnackBar(
                                      const SnackBar(content: Text('Подключение...')),
                                    );
                                    await printer.connect(res.device);
                                  }
                                : null,
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Закрыть'),
        ),
      ],
    );
  }
}