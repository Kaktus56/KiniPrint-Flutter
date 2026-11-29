// Visuals and behavior are unchanged.
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../app_scope.dart';
import '../theme/app_tokens.dart';
import '../l10n/app_localizations.dart';

/// Shows the printer picker. Warns and returns if Bluetooth is off.
Future<void> showDeviceListDialog(BuildContext context) async {
  final printer = PrinterScope.read(context);
  final l = AppLocalizations.of(context);
  if (printer.btState != BluetoothAdapterState.on) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l.enableBluetooth)),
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
    final l = AppLocalizations.of(context);

    final cs = Theme.of(context).colorScheme;

    return AlertDialog(
      title: Text(l.pickPrinterTitle),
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
                  label: Text(printer.isScanning ? l.searching : l.scan),
                ),
              ),
            Expanded(
              child: printer.scanResults.isEmpty
                  ? Center(child: Text(l.noDevices))
                  : ListView.builder(
                      itemCount: printer.scanResults.length,
                      itemBuilder: (c, i) {
                        final res = printer.scanResults[i];
                        final name = res.advertisementData.advName.isNotEmpty
                            ? res.advertisementData.advName
                            : l.unknownDevice;
                        // TODO(step 3): ask the protocol instead of hardcoding 'mxw01'.
                        final isPrinter = printer.isSupportedPrinter(name);
                        return Material(
                          color: Colors.transparent,
                          child: ListTile(
                            leading: Icon(
                              isPrinter ? Icons.print : Icons.devices,
                              color: isPrinter ? context.tokens.iconOk : cs.onSurfaceVariant,
                            ),
                            title: Text(name),
                            subtitle: Text(l.rssiValue(res.rssi)),
                            onTap: isPrinter
                                ? () async {
                                    // Capture before pop: the dialog context dies with the route.
                                    final messenger = ScaffoldMessenger.of(context);
                                    Navigator.pop(context);
                                    messenger.showSnackBar(
                                      SnackBar(content: Text(l.connecting)),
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
          child: Text(l.close),
        ),
      ],
    );
  }
}