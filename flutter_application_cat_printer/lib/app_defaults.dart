import 'dart:ui';
class AppDefaults {
  static const String appName = 'KiniPrint';
    static const String repoUrl =
      'https://github.com/Kaktus56/Cat-Printer-MXW01-Flutter-app';

  static const int seedColorValue = 0xFF009688; //0xFF2196F3; // Colors.blue
  static const int surfaceSeedValue = 0xFF009688; // surfaces tint, independent of accent

  /*
  static const List<int> accentPresets = [
    0xFF2196F3, 0xFF3F51B5, 0xFF673AB7, 0xFF9C27B0,
    0xFFE91E63, 0xFFF44336, 0xFFFF5722, 0xFFFF9800,
    0xFFFFC107, 0xFF8BC34A, 0xFF4CAF50, 0xFF009688,
    0xFF00BCD4, 0xFF607D8B,
  ];*/

  // Filter defaults
  static const bool isFiltersEnabled = true;
  static const double brightness = 1.0;
    static const double brightnessMin = 0.0, brightnessMax = 2.0;
  static const double contrast = 1.0;
    static const double contrastMin = 0.0, contrastMax = 2.0;
  static const bool isWhiteBackground = true;  // true = white background, false = black
  static const bool invert = false;
  static const double blur = 0.0;
    static const double blurMin = 0.0, blurMax = 5.0;
  static const double sobel = 0.0;
    static const double sobelMin = 0.0, sobelMax = 1.0;
  static const bool edgeEnhance = false; 

  // Transform
  static const bool isTransformEnabled = true;
  static const double rotation = 0.0;
    static const double rotationMin = -180.0, rotationMax = 180.0;
  static const double scale = 1.0;
    static const double scaleMin = 0.1, scaleMax = 3.0;
  // Position
  static const double offsetX = 0.0;
  static const double offsetY = 0.0;
    static const double offsetMin = -200.0, offsetMax = 200.0;
  // Mirroring (false = off)
  static const bool flipHorizontal = false;
  static const bool flipVertical = false;

  // Crop
  static const bool isCropEnabled = false;
  static const double cropLeft = 0.0;
  static const double cropRight = 0.0;
  static const double cropTop = 0.0;
  static const double cropBottom = 0.0;
    static const double cropMin = 0.0, cropMax = 0.8;

  // Pattern (grid)
  static const bool isPatternEnabled = false;
  static const int patternCols = 1;
  static const int patternRows = 1;
    static const int patternCountMin = 1, patternCountMax = 10;
  static const double patternSpacing = 0.0;
    static const double spacingMin = 0.0, spacingMax = 100.0;

  // Brush
  static const bool isBrushEnabled = false;
  static const bool brushIsLocked = false;
  static const bool brushIsEraser = false;
  static const bool brushColorIsBlack = true;
  static const double brushSize = 5.0; 
  static const double brushMinSize = 1.0;
  static const double brushMaxSize = 30.0;

  // Binarization
  static const bool isBinarizeEnabled = true;
  static const int threshold = 128;
    static const double thresholdMin = 0.0, thresholdMax = 255.0;
  static const bool useDithering = false;

  // Text
  static const double fontSize = 24.0;
    static const double fontSizeMin = 10.0, fontSizeMax = 80.0;
  static const TextAlign textAlign = TextAlign.left;

  static const int heatIntensity = 93;
}

// BLE behavior tuning. Protocol bytes belong to the protocol layer, not here.
// Total reconnect budget = attempts * window + (attempts - 1) * pause.
class BleDefaults {
  /// Hex dump of every control frame and notification. For protocol work only.
  static const bool protocolTrace = false;
  
  // Auto-connect at startup / when adapter turns on (runs in background)
  static const int autoConnectAttempts = 5;
  static const int autoConnectWindowSeconds = 6;

  // Manual reconnect (refresh button in the status bar)
  static const int reconnectAttempts = 2; // 4;
  static const int reconnectWindowSeconds = 15; // 6;

  // Pause between scan windows
  static const int retryPauseSeconds = 1;

  // Manual scan in the device list dialog
  static const int scanTimeoutSeconds = 10;

  // Connection
  static const int connectTimeoutSeconds = 10;
  static const int connectSettleMs = 500;

  // Battery polling while connected
  static const int batteryPollSeconds = 30;
}