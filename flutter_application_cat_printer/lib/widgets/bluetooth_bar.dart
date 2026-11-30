// Visuals and behavior are unchanged.
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../app_scope.dart';
import 'device_list_dialog.dart';
import '../theme/app_tokens.dart';
import '../l10n/app_localizations.dart';

class BluetoothBar extends StatelessWidget {
  const BluetoothBar({super.key});

  @override
  Widget build(BuildContext context) {
    // Subscribes only this bar: battery polls and connect events rebuild it alone.
    final printer = PrinterScope.of(context);
    final l = AppLocalizations.of(context);

    final t = context.tokens;

    Color bgColor = t.idleContainer;
    final Color textColor = t.onStatusContainer;

    IconData icon = Icons.bluetooth_disabled;
    String status = l.btOff;
    bool showBattery = false;

    if (printer.btState == BluetoothAdapterState.on) {
      if (printer.isConnected) {
        bgColor = printer.batteryLevel < 20 ? t.warnContainer : t.okContainer;
        icon = Icons.print;
        status = l.connectedTo(
          printer.deviceName.isEmpty ? l.unknownDevice : printer.deviceName,
        );
        showBattery = true;
      } else {
        bgColor = t.infoContainer;
        icon = Icons.bluetooth_searching;
        status = l.btOnPickPrinter;
      }
    }

    return InkWell(
      onTap: () => showDeviceListDialog(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        color: bgColor,
        child: Row(
          children: [
            Icon(icon,
                size: 20,
                color: printer.isConnected ? t.iconOk : t.iconMuted 
                ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                status,
                style: TextStyle(color: textColor, fontWeight: FontWeight.bold)
              ),
            ),
            if (showBattery)
              Row(
                children: [
                  Icon(Icons.battery_std, color: printer.batteryLevel < 20 ? t.iconError : t.iconOk),
                  Text('${printer.batteryLevel}%',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                ],
              )
            else if (printer.btState == BluetoothAdapterState.on)
              IconButton(
                icon: const Icon(Icons.refresh, size: 20),
                onPressed: () => printer.reconnect(),
                tooltip: l.reconnect,
              )
            else
              const Icon(Icons.arrow_forward_ios, size: 16),
          ],
        ),
      ),
    );
  }
}