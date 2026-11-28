// Visuals unchanged. Every mutation goes through AppState.markChanged*(),
// so the panel never relies on setState of a parent screen.
import 'package:flutter/material.dart';
import '../app_defaults.dart';
import '../app_scope.dart';
import '../app_state.dart';
import '../theme/app_tokens.dart';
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
        if (state.currentMode == 1) _textCard(state),
        _transformSection(state),
        _cropSection(state),
        _patternSection(state),
        _filtersSection(state),
        _brushSection(context, state),
        _binarizeSection(state),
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
  Widget _textCard(AppState state) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Column(
          children: [
            TextField(
              controller: state.textController,
              maxLines: null,
              keyboardType: TextInputType.multiline,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Введите текст...',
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
            _slider('Размер шрифта', state.fontSize, 10.0, 80.0, AppDefaults.fontSize,
                (v) { state.fontSize = v; state.markChanged(); }, decimals: 0),
          ],
        ),
      ),
    );
  }

  // ================= TRANSFORM =================
  Widget _transformSection(AppState state) {
    return ExpandableSection(
      title: 'Трансформация',
      initiallyExpanded: state.expandedStates['Трансформация'] ?? true,
      onExpandChanged: (v) {
        state.expandedStates['Трансформация'] = v;
        state.saveSettingsDeferred();
      },
      isEnabled: state.isTransformEnabled,
      onToggle: (v) { state.isTransformEnabled = v; state.markChangedNow(); },
      onReset: state.resetTransform,
      children: [
        _slider('Поворот', state.rotation, -180, 180, AppDefaults.rotation,
            (v) { state.rotation = v; state.markChanged(); }, decimals: 0),
        const Divider(),
        _slider('Масштаб', state.scale, 0.1, 3.0, AppDefaults.scale,
            (v) { state.scale = v; state.markChanged(); }, decimals: 2),
        const Divider(),
        _slider('Сдвиг X', state.offsetX, -200, 200, AppDefaults.offsetX,
            (v) { state.offsetX = v; state.markChanged(); }, decimals: 0),
        _slider('Сдвиг Y', state.offsetY, -200, 200, AppDefaults.offsetY,
            (v) { state.offsetY = v; state.markChanged(); }, decimals: 0),
        const Divider(),
        FlipControl(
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
  Widget _cropSection(AppState state) {
    return ExpandableSection(
      title: 'Обрезать',
      initiallyExpanded: state.expandedStates['Обрезать'] ?? true,
      onExpandChanged: (v) {
        state.expandedStates['Обрезать'] = v;
        state.saveSettingsDeferred();
      },
      isEnabled: state.isCropEnabled,
      onToggle: (v) { state.isCropEnabled = v; state.markChangedNow(); },
      onReset: state.resetCrop,
      children: [
        _slider('Обрезка Слева', state.cropLeft, 0.0, 0.8, AppDefaults.cropLeft,
            (v) { state.cropLeft = v; state.markChanged(); }, decimals: 2),
        _slider('Обрезка Справа', state.cropRight, 0.0, 0.8, AppDefaults.cropRight,
            (v) { state.cropRight = v; state.markChanged(); }, decimals: 2),
        _slider('Обрезка Сверху', state.cropTop, 0.0, 0.8, AppDefaults.cropTop,
            (v) { state.cropTop = v; state.markChanged(); }, decimals: 2),
        _slider('Обрезка Снизу', state.cropBottom, 0.0, 0.8, AppDefaults.cropBottom,
            (v) { state.cropBottom = v; state.markChanged(); }, decimals: 2),
      ],
    );
  }

  // ================= PATTERN =================
  Widget _patternSection(AppState state) {
    return ExpandableSection(
      title: 'Паттерн (Сетка)',
      initiallyExpanded: state.expandedStates['Паттерн (Сетка)'] ?? true,
      onExpandChanged: (v) {
        state.expandedStates['Паттерн (Сетка)'] = v;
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
                  if (newVal != null && newVal >= 1 && newVal <= 10) {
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
        _slider('Отступ (px)', state.patternSpacing, 0.0, 100.0, AppDefaults.patternSpacing,
            (v) { state.patternSpacing = v; state.markChanged(); }, decimals: 0),
      ],
    );
  }

  // ================= COLOR / FILTERS =================
  Widget _filtersSection(AppState state) {
    return ExpandableSection(
      title: 'Цвет и Фильтры',
      initiallyExpanded: state.expandedStates['Цвет и Фильтры'] ?? true,
      onExpandChanged: (v) {
        state.expandedStates['Цвет и Фильтры'] = v;
        state.saveSettingsDeferred();
      },
      isEnabled: state.isFiltersEnabled,
      onToggle: (v) { state.isFiltersEnabled = v; state.markChangedNow(); },
      onReset: state.resetFilters,
      children: [
        _slider('Яркость', state.brightness, 0.0, 2.0, AppDefaults.brightness,
            (v) { state.brightness = v; state.markChanged(); }, decimals: 2),
        _slider('Контраст', state.contrast, 0.0, 2.0, AppDefaults.contrast,
            (v) { state.contrast = v; state.markChanged(); }, decimals: 2),
        _slider('Размытие', state.blur, 0.0, 5.0, AppDefaults.blur,
            (v) { state.blur = v; state.markChanged(); }, decimals: 1),
        _slider('Контуры (Sobel)', state.sobel, 0.0, 1.0, AppDefaults.sobel,
            (v) { state.sobel = v; state.markChanged(); }, decimals: 2),
        SwitchListTile(
          title: const Text('Усилить края (Sharpen)'),
          value: state.edgeEnhance,
          onChanged: (v) { state.edgeEnhance = v; state.markChangedNow(); },
        ),
        SwitchListTile(
          title: const Text('Инверсия цветов'),
          value: state.invert,
          onChanged: (v) { state.invert = v; state.markChangedNow(); },
        ),
        SwitchListTile(
          title: const Text('Белый фон (для PNG)'),
          value: state.isWhiteBackground,
          onChanged: (v) { state.isWhiteBackground = v; state.markChangedNow(); },
        ),
      ],
    );
  }

  // ================= BRUSH =================
  Widget _brushSection(BuildContext context, AppState state) {
    final brush = state.brush;
    return ExpandableSection(
      title: 'Кисть (Редактор)',
      initiallyExpanded: state.expandedStates['Кисть (Редактор)'] ?? true,
      onExpandChanged: (v) {
        state.expandedStates['Кисть (Редактор)'] = v;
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
          isLocked: brush.isLocked,
          onToggle: (v) { brush.isLocked = v; state.notifyChanged(); },
        ),
        // Size/color/eraser affect only the overlay cursor, not the mask:
        // no preview recomputation here, exactly as before.
        _slider('Размер кисти', brush.size, AppDefaults.brushMinSize,
            AppDefaults.brushMaxSize, AppDefaults.brushSize,
            (v) { brush.size = v; state.notifyChanged(); }, decimals: 0),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('Черный')),
                ButtonSegment(value: false, label: Text('Белый')),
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
              label: const Text('Ластик'),
              style: ElevatedButton.styleFrom(
                backgroundColor: brush.isEraser ? context.tokens.warnContainer : null,
                //backgroundColor: brush.isEraser ? Colors.orange[100] : null,
              ),
            ),
            ElevatedButton.icon(
              onPressed: () {
                brush.clear();
                state.markChangedNow();
              },
              icon: const Icon(Icons.delete_sweep, size: 16),
              label: const Text('Очистить'),
            ),
          ],
        ),
        if (brush.isEnabled)
          Padding(
            padding: EdgeInsets.only(top: 8.0),
            child: Text(
              "ПК: ЛКМ - Белый, ПКМ - Черный, 'E' - Ластик",
              style: TextStyle(fontSize: 11, color: context.tokens.hint),
              //style: TextStyle(fontSize: 11, color: Colors.grey),
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }

  // ================= BINARIZE =================
  Widget _binarizeSection(AppState state) {
    return ExpandableSection(
      title: 'Бинаризация (Печать)',
      initiallyExpanded: state.expandedStates['Бинаризация (Печать)'] ?? true,
      onExpandChanged: (v) {
        state.expandedStates['Бинаризация (Печать)'] = v;
        state.saveSettingsDeferred();
      },
      isEnabled: state.isBinarizeEnabled,
      onToggle: (v) { state.isBinarizeEnabled = v; state.markChangedNow(); },
      onReset: state.resetBinarize,
      children: [
        _slider('Порог', state.threshold.toDouble(), 0, 255,
            AppDefaults.threshold.toDouble(),
            (v) { state.threshold = v.toInt(); state.markChanged(); }, decimals: 0),
        SwitchListTile(
          title: const Text('Дизеринг (Floyd-Steinberg)'),
          value: state.useDithering,
          onChanged: (v) { state.useDithering = v; state.markChangedNow(); },
        ),
      ],
    );
  }
}