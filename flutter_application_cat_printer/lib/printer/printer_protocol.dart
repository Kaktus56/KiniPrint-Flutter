// Byte-level knowledge lives here. Timing and flow stay in PrinterManager.
// No Flutter imports: this file is pure Dart.
/// Result of parsing one notify packet. Null field = not present in this packet.
class PrinterStatus {
  final int? batteryLevel;
  final bool? isPrinting;
  final int? temperature;
  final String? firmwareVersion;
  final bool printCompleted;

  const PrinterStatus({
    this.batteryLevel,
    this.isPrinting,
    this.temperature,
    this.firmwareVersion,
    this.printCompleted = false,
  });
}

abstract class PrinterProtocol {
  /// Registry key, later persisted in AppSettings.printerProtocolId.
  String get id;

  /// Label for the settings dropdown.
  String get displayName;

  /// Match against the advertised device name.
  bool matchesDeviceName(String name);

  /// Identify by advertised service, not by name: the same hardware ships
  /// under dozens of brand names.
  bool matchesAdvertisement(List<String> serviceUuids) =>
      serviceUuids.any((u) => u.toLowerCase().contains(serviceUuidPart));

  /// Whether the firmware honors the intensity command. MXW01 accepts A2 but
  /// ignores it — verified against the reference client at 0x28 and 0xFF.
  /// The settings UI hides the heat slider until a protocol reports true.
  bool get supportsHeatControl => false;

  /// Substrings matched against service / characteristic UUIDs.
  String get serviceUuidPart;
  String get controlCharUuidPart;
  String get notifyCharUuidPart;
  String get dataCharUuidPart;

  /// Bulk transfer tuning.
  int get chunkSize;
  Duration get interChunkDelay;

  /// Control frames. Delays between them belong to the caller.
  List<int> versionRequest();
  List<int> intensityCommand(int heat);
  List<int> statusRequest();

  /// Width of one raster row in bytes.
  int get widthBytes;

  /// Raster width in pixels. Always bytes × 8; defined once here.
  int get widthPx => widthBytes * 8;

  /// Initiate a print job of [totalRows] rows.
  List<int> printRequest(int totalRows, int widthBytes);

  /// Signal end of bulk data; the printer starts physical printing.
  List<int> flushCommand();

  /// Parse one notification; null if the packet is not recognised.
  PrinterStatus? parseNotification(List<int> data);

  /// Rough estimate of physical print duration, used only to drive the
  /// progress bar fill rate. Real completion comes from 0xAA.
  int estimatePrintSeconds(int totalRows);
}