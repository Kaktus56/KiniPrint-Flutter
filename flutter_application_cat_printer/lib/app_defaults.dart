class AppDefaults {
  // Настройки фильтров
  static const double brightness = 1.0;
  static const double contrast = 1.0;
  static const int threshold = 128;
  static const bool useDithering = false;
  static const bool isWhiteBackground = true;  // true = белый фон, false = черный
  static const double rotation = 0.0; // От -180 до 180
  static const double scale = 1.0; // От 0.1 до 3.0
  static const bool invert = false;
  static const double blur = 0.0;
  static const double sobel = 0.0;
  static const bool edgeEnhance = false; 

  // НОВЫЕ НАСТРОЙКИ (Кроп и Позиция)
  static const double offsetX = 0.0;
  static const double offsetY = 0.0;
  static const double cropLeft = 0.0;
  static const double cropRight = 0.0;
  static const double cropTop = 0.0;
  static const double cropBottom = 0.0;
  
  // Отражения (false = выключено)
  static const bool flipHorizontal = false;
  static const bool flipVertical = false;

  // Настройки паттерна (сетки)
  static const bool isPatternEnabled = false;
  static const int patternCols = 1;
  static const int patternRows = 1;
  static const double patternSpacing = 0.0;

  // Настройки текста
  static const double fontSize = 24.0;
}