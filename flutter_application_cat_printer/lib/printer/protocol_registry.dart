// Add a new printer here; nothing else in the app needs to change.
import 'printer_protocol.dart';
import 'protocols/mxw01.dart';

final Map<String, PrinterProtocol Function()> kPrinterProtocols = {
  'mxw01': () => Mxw01Protocol(),
};

/// Falls back to MXW01 if the stored id is unknown (e.g. after a downgrade).
PrinterProtocol resolveProtocol(String id) =>
    (kPrinterProtocols[id] ?? kPrinterProtocols['mxw01']!)();