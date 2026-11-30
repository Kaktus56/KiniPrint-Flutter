// Visuals unchanged. Every mutation goes through AppState.markChanged*(),
// so the panel never relies on setState of a parent screen.
import 'package:flutter/material.dart';
import '../app_defaults.dart';
import '../app_scope.dart';
import '../app_state.dart';
import '../theme/app_tokens.dart';
import '../l10n/app_localizations.dart';
import 'common.dart';
import 'filters_top_bar.dart';

class FiltersPanel extends StatelessWidget {
  const FiltersPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FiltersTopBar(),
        if (state.currentMode == 1) _textCard(context, state),
        _transformSection(context, state),
        _cropSection(context, state),
        _patternSection(context, state),
        _filtersSection(context, state),
        _brushSection(context, state),
        _binarizeSection(context, state),
      ],
    );
  }

  Widget _slider(
    String label,
    double value,
    double min,
    double max,
    double defaultValue,
    ValueChanged<double> onChanged, {
    int decimals = 1,
  }) {
    return PreciseSlider(
      label: label,
      value: value,
      min: min,
      max: max,
      defaultValue: defaultValue,
      decimals: decimals,
      onChanged: onChanged,
    );
  }

  // ================= TEXT =================
  Widget _textCard(BuildContext context, AppState state) {
    final l = AppLocalizations.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Column(
          children: [
            TextField(
              controller: state.textController,
              maxLines: null,
              keyboardType: TextInputType.multiline,
              decoration: InputDecoration(
                border: OutlineInputBorder(),
                hintText: l.textHint,
                isDense: true,
              ),
              // The field renders its own text; only the preview needs a rebuild.
              onChanged: (_) => state.schedulePreviewUpdate(),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                SegmentedButton<TextAlign>(
                  segments: const [
                    ButtonSegment(value: TextAlign.left, icon: Icon(Icons.format_align_left)),
                    ButtonSegment(value: TextAlign.center, icon: Icon(Icons.format_align_center)),
                    ButtonSegment(value: TextAlign.right, icon: Icon(Icons.format_align_right)),
                  ],
                  selected: {state.textAlign},
                  onSelectionChanged: (sel) {
                    state.textAlign = sel.first;
                    state.markChangedNow();
                  },
                ),
              ],
            ),
            _slider(l.fontSize, state.fontSize, AppDefaults.fontSizeMin, AppDefaults.fontSizeMax, AppDefaults.fontSize,
                (v) { state.fontSize = v; state.markChanged(); }, decimals: 0),
          ],
        ),
      ),
    );
  }

  // ================= TRANSFORM =================
  Widget _transformSection(BuildContext context, AppState state) {
    final l = AppLocalizations.of(context);
    return ExpandableSection(
      title: l.sectionTransform,
      initiallyExpanded: state.expandedStates['transform'] ?? true,
      onExpandChanged: (v) {
        state.expandedStates['transform'] = v;
        state.saveSettingsDeferred();
      },
      isEnabled: state.isTransformEnabled,
      onToggle: (v) { state.isTransformEnabled = v; state.markChangedNow(); },
      onReset: state.resetTransform,
      children: [
        _slider(l.rotation, state.rotation, AppDefaults.rotationMin, AppDefaults.rotationMax, AppDefaults.rotation,
            (v) { state.rotation = v; state.markChanged(); }, decimals: 0),
        const Divider(),
        _slider(l.scale, state.scale, AppDefaults.scaleMin, AppDefaults.scaleMax, AppDefaults.scale,
            (v) { state.scale = v; state.markChanged(); }, decimals: 2),
        const Divider(),
        _slider(l.offsetX, state.offsetX, AppDefaults.offsetMin, AppDefaults.offsetMax, AppDefaults.offsetX,
            (v) { state.offsetX = v; state.markChanged(); }, decimals: 0),
        _slider(l.offsetY, state.offsetY, AppDefaults.offsetMin, AppDefaults.offsetMax, AppDefaults.offsetY,
            (v) { state.offsetY = v; state.markChanged(); }, decimals: 0),
        const Divider(),
        FlipControl(
          label: l.flipLabel,
          flipH: state.flipH,
          flipV: state.flipV,
          onFlipH: () { state.flipH = !state.flipH; state.markChangedNow(); },
          onFlipV: () { state.flipV = !state.flipV; state.markChangedNow(); },
        ),
        const Divider(),
      ],
    );
  }

  // ================= CROP =================
  Widget _cropSection(BuildContext context, AppState state) {
    final l = AppLocalizations.of(context);
    return ExpandableSection(
      title: l.sectionCrop,
      initiallyExpanded: state.expandedStates['crop'] ?? true,
      onExpandChanged: (v) {
        state.expandedStates['crop'] = v;
        state.saveSettingsDeferred();
      },
      isEnabled: state.isCropEnabled,
      onToggle: (v) { state.isCropEnabled = v; state.markChangedNow(); },
      onReset: state.resetCrop,
      children: [
        _slider(l.cropLeft, state.cropLeft, AppDefaults.cropMin, AppDefaults.cropMax, AppDefaults.cropLeft,
            (v) { state.cropLeft = v; state.markChanged(); }, decimals: 2),
        _slider(l.cropRight, state.cropRight, AppDefaults.cropMin, AppDefaults.cropMax, AppDefaults.cropRight,
            (v) { state.cropRight = v; state.markChanged(); }, decimals: 2),
        _slider(l.cropTop, state.cropTop, AppDefaults.cropMin, AppDefaults.cropMax, AppDefaults.cropTop,
            (v) { state.cropTop = v; state.markChanged(); }, decimals: 2),
        _slider(l.cropBottom, state.cropBottom, AppDefaults.cropMin, AppDefaults.cropMax, AppDefaults.cropBottom,
            (v) { state.cropBottom = v; state.markChanged(); }, decimals: 2),
      ],
    );
  }

  // ================= PATTERN =================
  Widget _patternSection(BuildContext context, AppState state) {
    final l = AppLocalizations.of(context);
    return ExpandableSection(
      title: l.sectionPattern,
      initiallyExpanded: state.expandedStates['pattern'] ?? true,
      onExpandChanged: (v) {
        state.expandedStates['pattern'] = v;
        state.saveSettingsDeferred();
      },
      isEnabled: state.isPatternEnabled,
      onToggle: (v) { state.isPatternEnabled = v; state.markChangedNow(); },
      onReset: state.resetPattern,
      children: [
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 45,
              height: 35,
              child: TextFormField(
                // Key forces the field to refresh when the value is reset.
                key: ValueKey('cols_${state.patternCols}'),
                initialValue: state.patternCols.toString(),
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                decoration: const InputDecoration(
                  contentPadding: EdgeInsets.zero,
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onFieldSubmitted: (val) {
                  final newVal = int.tryParse(val);
                  if (newVal != null && newVal >= AppDefaults.patternCountMin && newVal <= AppDefaults.patternCountMax) {
                    state.patternCols = newVal;
                    state.markChanged();
                  }
                },
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8.0),
              child: Text('x', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            SizedBox(
              width: 45,
              height: 35,
              child: TextFormField(
                key: ValueKey('rows_${state.patternRows}'),
                initialValue: state.patternRows.toString(),
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                decoration: const InputDecoration(
                  contentPadding: EdgeInsets.zero,
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onFieldSubmitted: (val) {
                  final newVal = int.tryParse(val);
                  if (newVal != null && newVal >= 1 && newVal <= 10) {
                    state.patternRows = newVal;
                    state.markChanged();
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _slider(l.patternSpacing, state.patternSpacing, AppDefaults.spacingMin, AppDefaults.spacingMax, AppDefaults.patternSpacing,
            (v) { state.patternSpacing = v; state.markChanged(); }, decimals: 0),
      ],
    );
  }

  // ================= COLOR / FILTERS =================
  Widget _filtersSection(BuildContext context, AppState state) {
    final l = AppLocalizations.of(context);
    return ExpandableSection(
      title: l.sectionFilters,
      initiallyExpanded: state.expandedStates['filters'] ?? true,
      onExpandChanged: (v) {
        state.expandedStates['filters'] = v;
        state.saveSettingsDeferred();
      },
      isEnabled: state.isFiltersEnabled,
      onToggle: (v) { state.isFiltersEnabled = v; state.markChangedNow(); },
      onReset: state.resetFilters,
      children: [
        _slider(l.brightness, state.brightness, AppDefaults.brightnessMin, AppDefaults.brightnessMax, AppDefaults.brightness,
            (v) { state.brightness = v; state.markChanged(); }, decimals: 2),
        _slider(l.contrast, state.contrast, AppDefaults.contrastMin, AppDefaults.contrastMax, AppDefaults.contrast,
            (v) { state.contrast = v; state.markChanged(); }, decimals: 2),
        _slider(l.blur, state.blur, AppDefaults.blurMin, AppDefaults.blurMax, AppDefaults.blur,
            (v) { state.blur = v; state.markChanged(); }, decimals: 1),
        _slider(l.sobel, state.sobel, AppDefaults.sobelMin, AppDefaults.sobelMax, AppDefaults.sobel,
            (v) { state.sobel = v; state.markChanged(); }, decimals: 2),
        SwitchListTile(
          title: Text(l.edgeEnhance),
          value: state.edgeEnhance,
          onChanged: (v) { state.edgeEnhance = v; state.markChangedNow(); },
        ),
        SwitchListTile(
          title: Text(l.invertColors),
          value: state.invert,
          onChanged: (v) { state.invert = v; state.markChangedNow(); },
        ),
        SwitchListTile(
          title: Text(l.whiteBackground),
          value: state.isWhiteBackground,
          onChanged: (v) { state.isWhiteBackground = v; state.markChangedNow(); },
        ),
      ],
    );
  }

  // ================= BRUSH =================
  Widget _brushSection(BuildContext context, AppState state) {
    final l = AppLocalizations.of(context);
    final brush = state.brush;
    return ExpandableSection(
      title: l.sectionBrush,
      initiallyExpanded: state.expandedStates['brush'] ?? true,
      onExpandChanged: (v) {
        state.expandedStates['brush'] = v;
        state.saveSettingsDeferred();
      },
      isEnabled: brush.isEnabled,
      onToggle: (v) {
        brush.isEnabled = v;
        if (!v) brush.currentStroke.clear();
        state.markChangedNow();
      },
      onReset: state.resetBrush,
      children: [
        LockControl(
          label: l.brushLock,
          isLocked: brush.isLocked,
          onToggle: (v) { brush.isLocked = v; state.notifyChanged(); },
        ),
        // Size/color/eraser affect only the overlay cursor, not the mask:
        // no preview recomputation here, exactly as before.
        _slider(l.brushSize, brush.size, AppDefaults.brushMinSize,
            AppDefaults.brushMaxSize, AppDefaults.brushSize,
            (v) { brush.size = v; state.notifyChanged(); }, decimals: 0),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: true, label: Text(l.colorBlack)),
                ButtonSegment(value: false, label: Text(l.colorWhite)),
              ],
              selected: {brush.colorIsBlack},
              onSelectionChanged: (sel) {
                brush.colorIsBlack = sel.first;
                state.notifyChanged();
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            ElevatedButton.icon(
              onPressed: () {
                brush.isEraser = !brush.isEraser;
                state.notifyChanged();
              },
              icon: const Icon(Icons.cleaning_services, size: 16),
              label: Text(l.eraser),
              style: ElevatedButton.styleFrom(
                backgroundColor: brush.isEraser ? context.tokens.warnContainer : null,
              ),
            ),
            ElevatedButton.icon(
              onPressed: () {
                brush.clear();
                state.markChangedNow();
              },
              icon: const Icon(Icons.delete_sweep, size: 16),
              label: Text(l.clear),
            ),
          ],
        ),
        if (brush.isEnabled)
          Padding(
            padding: EdgeInsets.only(top: 8.0),
            child: Text(
              l.brushHint,
              style: TextStyle(fontSize: 11, color: context.tokens.hint),
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }

  // ================= BINARIZE =================
  Widget _binarizeSection(BuildContext context, AppState state) {
    final l = AppLocalizations.of(context);
    return ExpandableSection(
      title: l.sectionBinarize,
      initiallyExpanded: state.expandedStates['binarize'] ?? true,
      onExpandChanged: (v) {
        state.expandedStates['binarize'] = v;
        state.saveSettingsDeferred();
      },
      isEnabled: state.isBinarizeEnabled,
      onToggle: (v) { state.isBinarizeEnabled = v; state.markChangedNow(); },
      onReset: state.resetBinarize,
      children: [
        _slider(l.threshold, state.threshold.toDouble(), AppDefaults.thresholdMin, AppDefaults.thresholdMax,
            AppDefaults.threshold.toDouble(),
            (v) { state.threshold = v.toInt(); state.markChanged(); }, decimals: 0),
        SwitchListTile(
          title: Text(l.dithering),
          value: state.useDithering,
          onChanged: (v) { state.useDithering = v; state.markChangedNow(); },
        ),
      ],
    );
  }
}