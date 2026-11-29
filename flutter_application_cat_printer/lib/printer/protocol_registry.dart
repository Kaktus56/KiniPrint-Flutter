// Single source of truth for protocol ids. To add a printer: implement
// PrinterProtocol, then add one entry here.
import 'printer_protocol.dart';
import 'protocols/mxw01.dart';

const String kDefaultProtocolId = Mxw01Protocol.protocolId;

final Map<String, PrinterProtocol Function()> kPrinterProtocols = {
  Mxw01Protocol.protocolId: () => Mxw01Protocol(),
};

/// Falls back to the default if the stored id is unknown (e.g. after a downgrade).
PrinterProtocol resolveProtocol(String id) =>
    (kPrinterProtocols[id] ?? kPrinterProtocols[kDefaultProtocolId]!)();