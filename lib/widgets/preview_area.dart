// Stateful: hover position and stroke-in-progress are local, so drawing a stroke
// no longer rebuilds the whole screen (filters panel included).
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app_scope.dart';
import '../app_state.dart';
import '../theme/app_tokens.dart';
import '../l10n/app_localizations.dart';
import 'common.dart';

class PreviewArea extends StatefulWidget {
  const PreviewArea({super.key});

  @override
  State<PreviewArea> createState() => _PreviewAreaState();
}

class _PreviewAreaState extends State<PreviewArea> {
  Offset? _hoverPos;
  bool _isDrawing = false;

  late final AppState _state;
  bool _stateBound = false;
  late final bool Function(KeyEvent) _eraserKeyHandler;

  @override
  void initState() {
    super.initState();
    _eraserKeyHandler = (event) {
      if (event is KeyDownEvent &&
          event.logicalKey == LogicalKeyboardKey.keyE &&
          _state.currentMode == 0 &&
          _state.brush.isEnabled) {
        _state.brush.isEraser = !_state.brush.isEraser;
        // notifyChanged, not setState: the eraser button lives in FiltersPanel.
        _state.notifyChanged();
        return true;
      }
      return false;
    };
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_stateBound) {
      _state = AppStateScope.of(context);
      _stateBound = true;
      HardwareKeyboard.instance.addHandler(_eraserKeyHandler);
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_eraserKeyHandler);
    super.dispose();
  }

  Future<void> _pickImage() async {
    final ok = await _state.pickImage();
    final l = AppLocalizations.of(context);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.imageLoadError)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    final l = AppLocalizations.of(context);
    final brush = state.brush;
    final previewImage = state.previewImage;

    if (state.currentMode == 0 && state.cachedOriginal == null) {
      return Center(
        child: ElevatedButton.icon(
          onPressed: _pickImage,
          icon: const Icon(Icons.add_photo_alternate),
          label: Text(l.pickImage),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final widgetSize = Size(constraints.maxWidth, constraints.maxHeight);
        return Stack(
          children: [
            Listener(
              onPointerDown: (e) {
                if (brush.isEnabled &&
                    !brush.isLocked &&
                    e.buttons == kPrimaryMouseButton) {
                  setState(() {
                    _isDrawing = true;
                    _hoverPos = e.localPosition;
                    brush.currentStroke.clear();
                    brush.currentStroke.add(e.localPosition);
                  });
                }
              },
              onPointerMove: (e) {
                if (!brush.isEnabled) return;
                setState(() {
                  // MouseRegion.onHover fires only for button-up moves
                  // (PointerHoverEvent). During a drag the cursor lives here.
                  _hoverPos = e.localPosition;
                  if (_isDrawing && !brush.isLocked) {
                    brush.currentStroke.add(e.localPosition);
                  }
                });
              },
              onPointerUp: (e) {
                if (_isDrawing) {
                  state.commitStroke(widgetSize);
                  setState(() => _isDrawing = false);
                }
              },
              onPointerCancel: (e) {
                if (_isDrawing) {
                  state.commitStroke(widgetSize);
                  setState(() => _isDrawing = false);
                }
              },
              child: GestureDetector(
                onSecondaryTapDown: (d) {
                  if (brush.isEnabled && !brush.isLocked) {
                    brush.currentStroke.clear();
                    brush.currentStroke.add(d.localPosition);
                  }
                },
                onSecondaryTapUp: (d) {
                  if (brush.isEnabled && !brush.isLocked) {
                    state.commitStroke(widgetSize);
                  }
                },
                child: MouseRegion(
                  onHover: (e) => setState(() => _hoverPos = e.localPosition),
                  onExit: (e) => setState(() => _hoverPos = null),
                  cursor: brush.isEnabled && !brush.isLocked
                      ? SystemMouseCursors.none
                      : SystemMouseCursors.basic,
                  child: Container(
                    color: context.tokens.previewBackground,
                    width: double.infinity,
                    height: double.infinity,
                    child: Stack(
                      children: [
                        // Cached layer: only the rendered preview and the spinner.
                        Positioned.fill(
                          child: RepaintBoundary(
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if (previewImage != null)
                                  PixelImageWidget(image: previewImage),
                                if (state.isProcessing)
                                  const ExcludeSemantics(
                                    child: Center(child: CircularProgressIndicator()),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        // Overlay stays outside the cached layer: it changes on
                        // every mouse move.
                        if (brush.isEnabled && previewImage != null)
                          if (brush.isEnabled)
                          Positioned.fill(
                            child: CustomPaint(
                              painter: BrushOverlayPainter(
                                stroke: brush.currentStroke,
                                previewSize: Size(
                                  previewImage.width.toDouble(),
                                  previewImage.height.toDouble()
                                  ),
                                brushSize: brush.size,
                                originalWidth: state.activeSourceImage != null
                                    ? state.activeSourceImage!.width.toDouble()
                                    : 1.0,
                                color: brush.colorIsBlack ? Colors.black : Colors.white,
                                isEraser: brush.isEraser,
                                cursorColor: AppSettingsScope.of(context).seedColor,
                                hoverPos: _hoverPos,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (state.currentMode == 0)
              Positioned(
                right: 8,
                top: 8,
                child: FloatingActionButton.small(
                  onPressed: _pickImage,
                  child: const Icon(Icons.edit),
                ),
              ),
          ],
        );
      },
    );
  }
}