// Frame layout and CRC verified against PROTOCOL.md (jeremy46231/MXW01-catprinter).
// A1 status indices follow OUR firmware observations (payload[0] = state,
// payload[3] = battery), which differ from that document. Do not "fix" them
// without hardware evidence.
import '../printer_protocol.dart';

class Mxw01Protocol implements PrinterProtocol {
  static const String protocolId = 'mxw01';

  @override
  String get id => protocolId;
  
  @override
  String get displayName => 'MXW01 (Cat Printer)';

  @override
  bool matchesDeviceName(String name) => name.toLowerCase().contains('mxw01');

  @override
  bool matchesAdvertisement(List<String> serviceUuids) =>
      serviceUuids.any((u) => u.toLowerCase().contains(serviceUuidPart));

  @override
  bool get supportsHeatControl => false;

  @override
  String get serviceUuidPart => 'ae30';
  @override
  String get controlCharUuidPart => 'ae01';
  @override
  String get notifyCharUuidPart => 'ae02';
  @override
  String get dataCharUuidPart => 'ae03';

  @override
  int get chunkSize => 480;

  @override
  Duration get interChunkDelay => const Duration(milliseconds: 15);

  @override
  int get widthBytes => 48;

  @override
  int get widthPx => 384;

  /// Frame variant used for A9 / AD: CRC and footer are sent as ZERO bytes,
  /// not as a real CRC8 + 0xFF. This is what the working implementation does
  /// and the printer accepts it. Do not substitute a real CRC without
  /// hardware evidence.
  List<int> _simpleFrame(int command, List<int> payload) {
    return <int>[
      0x22, 0x21, command, 0x00,
      payload.length & 0xFF, (payload.length >> 8) & 0xFF,
      ...payload,
      0x00, 0x00,
    ];
  }

  @override
  List<int> printRequest(int totalRows, int widthBytes) => _simpleFrame(0xA9, [
        totalRows & 0xFF, (totalRows >> 8) & 0xFF,
        widthBytes & 0xFF, (widthBytes >> 8) & 0xFF,
      ]);

  @override
  List<int> flushCommand() => _simpleFrame(0xAD, const [0x00]);

  /// 22 21 | cmd | 00 | lenLE(2) | payload | crc8 | FF
  List<int> _crcFrame(int command, List<int> payload) {
    return <int>[
      0x22, 0x21, command, 0x00,
      payload.length & 0xFF, (payload.length >> 8) & 0xFF,
      ...payload,
      _crc8(payload),
      0xFF,
    ];
  }

  /// CRC-8 / DALLAS-MAXIM: poly 0x07, init 0x00, no reflection, no xor-out.
  /// Verified byte-for-byte against the reference implementation's lookup table
  /// (cmds.py): payload [0x5D] -> 0x94, matching our TX 22 21 a2 00 01 00 5d 94 ff.
  int _crc8(List<int> data) {
    int crc = 0x00;
    for (final b in data) {
      crc ^= b;
      for (int i = 0; i < 8; i++) {
        crc = (crc & 0x80) != 0 ? ((crc << 1) ^ 0x07) & 0xFF : (crc << 1) & 0xFF;
      }
    }
    return crc;
  }

  @override
  List<int> versionRequest() => _crcFrame(0xB1, const [0x00]);

  @override
  List<int> intensityCommand(int heat) => _crcFrame(0xA2, [heat & 0xFF]);

  @override
  List<int> statusRequest() => _crcFrame(0xA1, const [0x00]);

  @override
  int estimatePrintSeconds(int totalRows) {
    // Observed throughput ~100 rows/s. Estimate only, never authoritative.
    final s = (totalRows / 100).round();
    return s < 2 ? 2 : s;
  }

  @override
  PrinterStatus? parseNotification(List<int> data) {
    if (data.length < 6) return null;
    if (data[0] != 0x22 || data[1] != 0x21) return null;
    final command = data[2];
    final payloadLength = data[4] | (data[5] << 8);
    if (data.length < 6 + payloadLength) return null;
    final payload = data.sublist(6, 6 + payloadLength);

    if (command == 0xAA) {
      return const PrinterStatus(printCompleted: true);
    }
    if (command == 0xA1 && payloadLength >= 4) {
      final battery = payload[3]; // payload[3];
      final state = payload[0]; // payload[0];
      // Observed on MXW01 firmware: 0x00 standby, 0x02 printing.
      // payload[4] is temperature in Celsius (rose 31 -> 39 during a job).
      return PrinterStatus(
        batteryLevel: battery <= 100 ? battery : null,
        isPrinting: state == 0x02 ? true : (state == 0x00 ? false : null),
        temperature: payloadLength >= 5 ? payload[4] : null,
      );
    }
    if (command == 0xB1 && payloadLength >= 1) {
      // Version string is ASCII; some firmwares NUL-terminate it.
      final end = payload.indexOf(0);
      final bytes = end < 0 ? payload : payload.sublist(0, end);
      if (bytes.isEmpty) return null;
      return PrinterStatus(firmwareVersion: String.fromCharCodes(bytes));
    }
    return null;
  }
}