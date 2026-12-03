// Moved verbatim from main.dart (_MainScreenState). UI concerns stay in widgets.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'app_defaults.dart';
import 'brush_processor.dart';
import 'image_processor.dart';
import 'settings_manager.dart';
import 'text_processor.dart';

class AppState extends ChangeNotifier {
  // --- Tools ---
  final BrushProcessor brush = BrushProcessor();
  final ImagePicker _picker = ImagePicker();
  final TextEditingController textController = TextEditingController();

  /// Raster width in pixels, supplied by the active printer protocol.
  final int printWidthPx;
  AppState({required this.printWidthPx});

  /// Seeded once by the UI, so this class needs no localization import.
  void seedSampleText(String text) {
    if (textController.text.isNotEmpty) return;
    textController.text = text;
    notifyChanged();
  }

  // --- Filter values. Plain fields: notification happens where setState used to
  // happen (pipeline, resets, load). For UI-only mutations call notifyChanged(). ---
  double brightness = AppDefaults.brightness;
  double contrast = AppDefaults.contrast;
  int threshold = AppDefaults.threshold;
  bool useDithering = AppDefaults.useDithering;
  bool isWhiteBackground = AppDefaults.isWhiteBackground;
  double rotation = AppDefaults.rotation;
  double scale = AppDefaults.scale;
  bool invert = AppDefaults.invert;
  double blur = AppDefaults.blur;
  double sobel = AppDefaults.sobel;
  bool edgeEnhance = AppDefaults.edgeEnhance;
  double offsetX = AppDefaults.offsetX;
  double offsetY = AppDefaults.offsetY;
  double cropLeft = AppDefaults.cropLeft;
  double cropRight = AppDefaults.cropRight;
  double cropTop = AppDefaults.cropTop;
  double cropBottom = AppDefaults.cropBottom;
  bool flipH = AppDefaults.flipHorizontal;
  bool flipV = AppDefaults.flipVertical;
  bool isPatternEnabled = AppDefaults.isPatternEnabled;
  int patternCols = AppDefaults.patternCols;
  int patternRows = AppDefaults.patternRows;
  double patternSpacing = AppDefaults.patternSpacing;
  double fontSize = AppDefaults.fontSize;
  bool isCropEnabled = AppDefaults.isCropEnabled;
  bool isTransformEnabled = AppDefaults.isTransformEnabled;
  bool isFiltersEnabled = AppDefaults.isFiltersEnabled;
  bool isBinarizeEnabled = AppDefaults.isBinarizeEnabled;
  TextAlign textAlign = AppDefaults.textAlign;
  Map<String, bool> expandedStates = {};
  int currentMode = 0;

  // --- Images / preview ---
  File? _originalFile;
  img.Image? _cachedOriginal;
  img.Image? _cachedTextImage;
  ui.Image? _previewImage;
  Uint8List? _packedData;
  bool _isProcessing = false;

  File? get originalFile => _originalFile;
  img.Image? get cachedOriginal => _cachedOriginal;
  ui.Image? get previewImage => _previewImage;
  Uint8List? get packedData => _packedData;
  bool get isProcessing => _isProcessing;
  img.Image? get activeSourceImage =>
      currentMode == 0 ? _cachedOriginal : _cachedTextImage;

  // --- Text render cache ---
  String _lastText = '';
  double _lastFontSize = 0.0;
  TextAlign _lastAlign = TextAlign.left;

  // --- Internals ---
  bool _disposed = false;
  bool _settingsLoaded = false;
  Timer? _saveDebounce;
  Timer? _previewDebounce;
  int _previewRequestId = 0;

  void notifyChanged() {
    if (!_disposed) notifyListeners();
  }

  /// After a UI mutation that only needs a debounced preview rebuild (slider drag).
  void markChanged() {
    notifyChanged();
    schedulePreviewUpdate();
  }

  /// After a UI mutation that must recompute the preview immediately (toggle, flip).
  void markChangedNow() {
    notifyChanged();
    updatePreview();
  }

  // ================= PERSISTENCE =================
  // Keys are identical to the previous main.dart implementation: no migration needed.
  Map<String, dynamic> toMap() => {
        'brightness': brightness,
        'contrast': contrast,
        'threshold': threshold,
        'useDithering': useDithering,
        'isWhiteBackground': isWhiteBackground,
        'rotation': rotation,
        'scale': scale,
        'invert': invert,
        'blur': blur,
        'sobel': sobel,
        'edgeEnhance': edgeEnhance,
        'offsetX': offsetX,
        'offsetY': offsetY,
        'cropLeft': cropLeft,
        'cropRight': cropRight,
        'cropTop': cropTop,
        'cropBottom': cropBottom,
        'flipH': flipH,
        'flipV': flipV,
        'isCropEnabled': isCropEnabled,
        'isPatternEnabled': isPatternEnabled,
        'patternCols': patternCols,
        'patternRows': patternRows,
        'patternSpacing': patternSpacing,
        'fontSize': fontSize,
        'isTransformEnabled': isTransformEnabled,
        'isFiltersEnabled': isFiltersEnabled,
        'isBinarizeEnabled': isBinarizeEnabled,
        'expandedStates': expandedStates,
        'brushSize': brush.size,
        'brushColorIsBlack': brush.colorIsBlack,
        'textAlign': textAlign.name,
      };

  void applyMap(Map<String, dynamic> s) {
    brightness = s['brightness'];
    contrast = s['contrast'];
    threshold = s['threshold'];
    useDithering = s['useDithering'];
    isWhiteBackground = s['isWhiteBackground'];
    rotation = s['rotation'];
    scale = s['scale'];
    invert = s['invert'];
    blur = s['blur'];
    sobel = s['sobel'];
    edgeEnhance = s['edgeEnhance'];
    offsetX = s['offsetX'];
    offsetY = s['offsetY'];
    cropLeft = s['cropLeft'];
    cropRight = s['cropRight'];
    cropTop = s['cropTop'];
    cropBottom = s['cropBottom'];
    flipH = s['flipH'];
    flipV = s['flipV'];
    isCropEnabled = s['isCropEnabled'];
    isPatternEnabled = s['isPatternEnabled'];
    patternCols = s['patternCols'];
    patternRows = s['patternRows'];
    patternSpacing = s['patternSpacing'];
    fontSize = s['fontSize'];
    isTransformEnabled = s['isTransformEnabled'];
    isFiltersEnabled = s['isFiltersEnabled'];
    isBinarizeEnabled = s['isBinarizeEnabled'];
    expandedStates = Map<String, bool>.from(s['expandedStates'] ?? {});
    // Session-only brush flags (isEraser/isLocked/isEnabled) are deliberately
    // not restored: a persisted "enabled" would demand a persisted mask too.
    brush.size = s['brushSize'];
    brush.colorIsBlack = s['brushColorIsBlack'];
    textAlign = _alignFromName(s['textAlign']);
    notifyChanged();
  }

  static TextAlign _alignFromName(String name) => TextAlign.values.firstWhere(
        (a) => a.name == name,
        orElse: () => AppDefaults.textAlign,
      );

  Future<void> loadSettings() async {
    final s = await SettingsManager.load();
    if (_disposed) return;
    applyMap(s);
    _settingsLoaded = true;
  }

  void saveSettings() {
    if (!_settingsLoaded) return;
    SettingsManager.save(toMap()).catchError((e) {
      debugPrint('Failed to save settings: $e');
    });
  }

  void saveSettingsDeferred() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 300), saveSettings);
  }

  // ================= IMAGE LOADING =================
  /// Returns false if picking/decoding failed, so the widget can show a message.
  Future<bool> pickImage() async {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    if (!_disposed) {
      _previewImage?.dispose();
      _previewImage = null;
      _packedData = null;
      _cachedOriginal = null;
      _cachedTextImage = null;
      _originalFile = null;
      brush.clear();
      notifyChanged();
    }
    // Give the OS time to release resources.
    await Future.delayed(const Duration(milliseconds: 300));
    try {
      final XFile? file = await _picker.pickImage(source: ImageSource.gallery);
      if (file != null) {
        final bytes = await file.readAsBytes();
        final decoded = await ImageProcessor.decodeAndResize(bytes);
        if (_disposed) return false;
        _cachedOriginal = decoded;
        _originalFile = File(file.path);
        currentMode = 0;
        if (_cachedOriginal != null) {
          brush.init(_cachedOriginal!.width, _cachedOriginal!.height);
        }
        notifyChanged();
        updatePreview();
      }
      return true;
    } catch (e) {
      debugPrint('Image pick failed: $e');
      return false;
    }
  }

  /// Android/MIUI: recover the photo if the OS killed the activity while the gallery was open.
  Future<void> retrieveLostData() async {
    final LostDataResponse response = await _picker.retrieveLostData();
    if (response.isEmpty) return;
    if (response.file != null) {
      debugPrint('Recovered lost image: ${response.file!.path}');
      final bytes = await response.file!.readAsBytes();
      final decoded = await ImageProcessor.decodeAndResize(bytes);
      if (_disposed) return;
      _cachedOriginal = decoded;
      _originalFile = File(response.file!.path);
      currentMode = 0;
      if (_cachedOriginal != null) {
        brush.init(_cachedOriginal!.width, _cachedOriginal!.height);
      }
      notifyChanged();
      updatePreview();
    }
  }

  // ================= PREVIEW PIPELINE =================
  void schedulePreviewUpdate() {
    _previewDebounce?.cancel();
    _previewDebounce = Timer(const Duration(milliseconds: 150), updatePreview);
  }

  Future<void> updatePreview() async {
    saveSettingsDeferred();
    // Notify unconditionally: callers may have changed state even when there is
    // nothing to render (no photo loaded). Otherwise reset/toggle would be inert.
    notifyChanged();
    // No photo loaded: clear the preview instead of returning silently.
    if (currentMode == 0 && _originalFile == null) {
      if (!_disposed && _previewImage != null) {
        _previewImage?.dispose();
        _previewImage = null;
        _packedData = null;
      }
      return;
    }
    if (_disposed) return;
    final requestId = ++_previewRequestId;
    _isProcessing = true;
    try {
      img.Image? sourceImage;
      if (currentMode == 0) {
        sourceImage = _cachedOriginal;
      } else {
        if (textController.text == _lastText &&
            fontSize == _lastFontSize &&
            textAlign == _lastAlign &&
            _cachedTextImage != null) {
          sourceImage = _cachedTextImage;
        } else {
          sourceImage = await TextProcessor.generateFromText(
              textController.text, fontSize, textAlign, widthPx: printWidthPx);
          _lastText = textController.text;
          _lastFontSize = fontSize;
          _lastAlign = textAlign;
          _cachedTextImage = sourceImage;
        }
      }
      if (sourceImage == null) {
        return;
      }
      // BrushProcessor recreates the mask if the size changed.
      brush.init(sourceImage.width, sourceImage.height);
      final ProcessedResult result = await ImageProcessor.processForPreviewIsolate(
        sourceImage,
        isFiltersEnabled ? brightness : 1.0,
        isFiltersEnabled ? contrast : 1.0,
        isBinarizeEnabled ? threshold : 128,
        isBinarizeEnabled ? useDithering : false,
        isWhiteBackground,
        isTransformEnabled ? rotation : 0.0,
        isTransformEnabled ? scale : 1.0,
        isFiltersEnabled ? invert : false,
        isFiltersEnabled ? blur : 0.0,
        isFiltersEnabled ? sobel : 0.0,
        isFiltersEnabled ? edgeEnhance : false,
        isTransformEnabled ? offsetX : 0.0,
        isTransformEnabled ? offsetY : 0.0,
        isCropEnabled ? cropLeft : 0.0,
        isCropEnabled ? cropRight : 0.0,
        isCropEnabled ? cropTop : 0.0,
        isCropEnabled ? cropBottom : 0.0,
        isTransformEnabled ? flipH : false,
        isTransformEnabled ? flipV : false,
        isPatternEnabled ? patternCols : 1,
        isPatternEnabled ? patternRows : 1,
        isPatternEnabled ? patternSpacing : 0.0,
        brush.isEnabled ? brush.getMaskBytes() : null,
        brush.isEnabled ? brush.mask?.width ?? 0 : 0,
        brush.isEnabled ? brush.mask?.height ?? 0 : 0,
        widthPx: printWidthPx,
      );
      // A newer request arrived: drop this result and free its image.
      if (requestId != _previewRequestId) {
        result.image?.dispose();
        return;
      }
      if (!_disposed) {
        _previewImage?.dispose();
        _previewImage = result.image;
        _packedData = result.packedData;
        //notifyChanged();
      }
    } finally {
      // Only the newest request may clear the flag and notify.
      if (!_disposed && requestId == _previewRequestId) {
        _isProcessing = false;
        notifyChanged();
      }
    }
  }

  // ================= BRUSH =================
  void commitStroke(Size widgetSize) {
    if (brush.currentStroke.length < 2) {
      brush.currentStroke.clear();
      notifyChanged();
      return;
    }
    final List<Offset?> imagePoints = brush.currentStroke
        .map((p) => brush.screenToImageCoords(
              p,
              widgetSize,
              _previewImage != null
                  ? Size(_previewImage!.width.toDouble(),
                      _previewImage!.height.toDouble())
                  : Size.zero,
              activeSourceImage?.width ?? 1,
              activeSourceImage?.height ?? 1,
              isTransformEnabled, rotation, scale, offsetX, offsetY,
              isCropEnabled, cropLeft, cropRight, cropTop, cropBottom,
              isPatternEnabled, patternCols, patternRows, patternSpacing,
              flipH, flipV,
              widthPx: printWidthPx,
            ))
        .toList();
    Offset? lastValidPoint;
    for (int i = 0; i < imagePoints.length; i++) {
      final Offset? currentPoint = imagePoints[i];
      if (currentPoint != null) {
        if (lastValidPoint != null) {
          brush.drawLine(lastValidPoint, currentPoint,
              forceColorIsBlack: brush.colorIsBlack);
        } else {
          brush.drawPoint(currentPoint.dx, currentPoint.dy,
              forceColorIsBlack: brush.colorIsBlack);
        }
        lastValidPoint = currentPoint;
      } else {
        lastValidPoint = null; // break the line when leaving the image
      }
    }
    brush.currentStroke.clear();
    notifyChanged();
    updatePreview();
  }

  // ================= RESETS =================
  void resetTransform() {
    rotation = AppDefaults.rotation;
    scale = AppDefaults.scale;
    offsetX = AppDefaults.offsetX;
    offsetY = AppDefaults.offsetY;
    flipH = AppDefaults.flipHorizontal;
    flipV = AppDefaults.flipVertical;
    updatePreview();
  }

  void resetCrop() {
    cropLeft = AppDefaults.cropLeft;
    cropRight = AppDefaults.cropRight;
    cropTop = AppDefaults.cropTop;
    cropBottom = AppDefaults.cropBottom;
    updatePreview();
  }

  void resetPattern() {
    patternCols = AppDefaults.patternCols;
    patternRows = AppDefaults.patternRows;
    patternSpacing = AppDefaults.patternSpacing;
    updatePreview();
  }

  // NOTE: matches the current UI — edgeEnhance and isWhiteBackground are not reset here.
  void resetFilters() {
    brightness = AppDefaults.brightness;
    contrast = AppDefaults.contrast;
    blur = AppDefaults.blur;
    sobel = AppDefaults.sobel;
    invert = AppDefaults.invert;
    edgeEnhance = AppDefaults.edgeEnhance;
    isWhiteBackground = AppDefaults.isWhiteBackground;
    updatePreview();
  }

  void resetBinarize() {
    threshold = AppDefaults.threshold;
    useDithering = AppDefaults.useDithering;
    updatePreview();
  }

  void resetBrush() {
    brush.size = AppDefaults.brushSize;
    brush.colorIsBlack = AppDefaults.brushColorIsBlack;
    brush.isEraser = AppDefaults.brushIsEraser;
    brush.isLocked = AppDefaults.brushIsLocked;
    brush.clear();
    updatePreview();
  }

  void resetText() {
    fontSize = AppDefaults.fontSize;
    textAlign = AppDefaults.textAlign;
    updatePreview();
  }

  void resetAll() {
    brightness = AppDefaults.brightness;
    contrast = AppDefaults.contrast;
    threshold = AppDefaults.threshold;
    useDithering = AppDefaults.useDithering;
    isWhiteBackground = AppDefaults.isWhiteBackground;
    rotation = AppDefaults.rotation;
    scale = AppDefaults.scale;
    invert = AppDefaults.invert;
    blur = AppDefaults.blur;
    sobel = AppDefaults.sobel;
    edgeEnhance = AppDefaults.edgeEnhance;
    offsetX = AppDefaults.offsetX;
    offsetY = AppDefaults.offsetY;
    cropLeft = AppDefaults.cropLeft;
    cropRight = AppDefaults.cropRight;
    cropTop = AppDefaults.cropTop;
    cropBottom = AppDefaults.cropBottom;
    flipH = AppDefaults.flipHorizontal;
    flipV = AppDefaults.flipVertical;
    patternCols = AppDefaults.patternCols;
    patternRows = AppDefaults.patternRows;
    patternSpacing = AppDefaults.patternSpacing;
    fontSize = AppDefaults.fontSize;
    brush.size = AppDefaults.brushSize;
    brush.colorIsBlack = AppDefaults.brushColorIsBlack;
    brush.isEraser = AppDefaults.brushIsEraser;
    brush.isLocked = AppDefaults.brushIsLocked;
    brush.clear();
    isTransformEnabled = AppDefaults.isTransformEnabled;
    isFiltersEnabled = AppDefaults.isFiltersEnabled;
    isBinarizeEnabled = AppDefaults.isBinarizeEnabled;
    isCropEnabled = AppDefaults.isCropEnabled;
    isPatternEnabled = AppDefaults.isPatternEnabled;
    brush.isEnabled = AppDefaults.isBrushEnabled;
    textAlign = AppDefaults.textAlign;
    expandedStates = {};
    notifyChanged();
    schedulePreviewUpdate();
    saveSettings();
  }

  @override
  void dispose() {
    _disposed = true;
    _saveDebounce?.cancel();
    _previewDebounce?.cancel();
    saveSettings(); // flush pending changes
    _previewImage?.dispose();
    textController.dispose();
    super.dispose();
  }
}