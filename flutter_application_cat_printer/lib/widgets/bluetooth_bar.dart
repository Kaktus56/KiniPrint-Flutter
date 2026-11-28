// Visuals and behavior are unchanged.
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../app_scope.dart';
import 'device_list_dialog.dart';
import '../theme/app_tokens.dart';

class BluetoothBar extends StatelessWidget {
  const BluetoothBar({super.key});

  @override
  Widget build(BuildContext context) {
    // Subscribes only this bar: battery polls and connect events rebuild it alone.
    final printer = PrinterScope.of(context);

    final t = context.tokens;

    Color bgColor = t.idleContainer;
    final Color textColor = t.onStatusContainer;

    //Color bgColor = Colors.grey[300]!;
    IconData icon = Icons.bluetooth_disabled;
    String status = 'Bluetooth выключен';
    bool showBattery = false;

    if (printer.btState == BluetoothAdapterState.on) {
      if (printer.isConnected) {
        //bgColor = printer.batteryLevel < 20 ? Colors.orange[100]! : Colors.green[100]!;
        bgColor = printer.batteryLevel < 20 ? t.warnContainer : t.okContainer;
        icon = Icons.print;
        status = 'Подключен: ${printer.deviceName}';
        showBattery = true;
      } else {
        //bgColor = Colors.blue[100]!;
        bgColor = t.infoContainer;
        icon = Icons.bluetooth_searching;
        status = 'Bluetooth ON - Выберите принтер';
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
                //color: printer.isConnected ? Colors.green[800] : Colors.grey[700]),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                status,
                style: TextStyle(color: textColor, fontWeight: FontWeight.bold)
              ),
              /*
              child: Text(
                status,
                style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
              ),
              */
            ),
            if (showBattery)
              Row(
                children: [
                  Icon(Icons.battery_std, color: printer.batteryLevel < 20 ? t.iconError : t.iconOk),
                  //Icon(Icons.battery_std, color: printer.batteryLevel < 20 ? Colors.red : Colors.green[800]),
                  Text('${printer.batteryLevel}%',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                ],
              )
            else if (printer.btState == BluetoothAdapterState.on)
              IconButton(
                icon: const Icon(Icons.refresh, size: 20),
                onPressed: () => printer.reconnect(),
                tooltip: 'Переподключиться',
              )
            else
              const Icon(Icons.arrow_forward_ios, size: 16),
          ],
        ),
      ),
    );
  }
}