// settings route. Kept out of main.dart on purpose.
import 'package:flutter/material.dart';
import '../app_scope.dart';
import '../printer/protocol_registry.dart';
import '../widgets/about_dialog.dart';
import '../app_defaults.dart';

import '../theme/app_tokens.dart';
import '../widgets/color_picker_dialog.dart';
import '../l10n/app_localizations.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // Draft value while dragging, so prefs are written only on release.
  double? _heatDraft;

  @override
  Widget build(BuildContext context) {
    final settings = AppSettingsScope.of(context);
    final printer = PrinterScope.of(context);
    final protocols = kPrinterProtocols.map((id, factory) => MapEntry(id, factory()));
    final heat = _heatDraft ?? settings.heatIntensity.toDouble();

    final l = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l.settingsTitle)),
      body: ListView(
        children: [
          _header(context, l.sectionPrinter),
          SwitchListTile(
            title: Text(l.autoConnect),
            subtitle: Text(l.autoConnectHint),
            value: printer.autoConnectEnabled,
            onChanged: (v) => printer.setAutoConnectEnabled(v),
          ),
          ListTile(
            title: Text(l.protocol),
            subtitle: printer.firmwareVersion != null
                ? Text(l.firmwareVersion(printer.firmwareVersion!))
                : (protocols.length < 2
                    ? Text(l.protocolSingleHint)
                    : null),
            trailing: DropdownButton<String>(
              value: settings.printerProtocolId,
              items: protocols.entries
                  .map((e) => DropdownMenuItem(
                        value: e.key,
                        child: Text(e.value.displayName),
                      ))
                  .toList(),
              // Live switching needs disconnect/reconnect; not testable with one entry.
              onChanged: protocols.length < 2
                  ? null
                  : (v) {
                      if (v != null) settings.setPrinterProtocol(v);
                    },
            ),
          ),
          if (printer.supportsHeatControl)
            ListTile(
              title: Row(
                children: [
                  Expanded(child: Text(l.heatIntensity(heat.round()))),
                  IconButton(
                    icon: const Icon(Icons.restart_alt, size: 18),
                    tooltip: l.heatResetTooltip(AppDefaults.heatIntensity),
                    onPressed: heat.round() == AppDefaults.heatIntensity
                        ? null
                        : () {
                            settings.setHeatIntensity(AppDefaults.heatIntensity);
                            setState(() => _heatDraft = null);
                          },
                  ),
                ],
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Slider(
                    value: heat,
                    min: 0,
                    max: 255,
                    divisions: 255,
                    label: heat.round().toString(),
                    onChanged: (v) => setState(() => _heatDraft = v),
                    onChangeEnd: (v) {
                      settings.setHeatIntensity(v.round());
                      setState(() => _heatDraft = null);
                    },
                  ),
                  Text(
                    l.heatExperimental,
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),

          _header(context, l.sectionAppearance),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SegmentedButton<ThemeMode>(
              segments: [
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode),
                  label: Text(l.themeLight),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode),
                  label: Text(l.themeDark),
                ),
                ButtonSegment(
                  value: ThemeMode.system,
                  icon: Icon(Icons.brightness_auto),
                  label: Text(l.themeSystem),
                ),
              ],
              selected: {settings.themeMode},
              onSelectionChanged: (s) => settings.setThemeMode(s.first),
            ),
          ),
          const Divider(height: 24, indent: 16, endIndent: 16),
          ListTile(
            title: Text(l.accentColor),
            subtitle: Text(l.accentColorHint),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ColorDot(color: settings.seedColor),
                IconButton(
                  icon: const Icon(Icons.restart_alt, size: 18),
                  tooltip: l.reset,
                  onPressed: settings.seedColorValue == AppDefaults.seedColorValue
                      ? null
                      : () => settings.setSeedColor(AppDefaults.seedColorValue),
                ),
              ],
            ),
            onTap: () async {
              final c = await showColorPickerDialog(
                context,
                initial: settings.seedColor,
                title: l.accentColor,
              );
              if (c != null) settings.setSeedColor(c.toARGB32());
            },
          ),
          SwitchListTile(
            title: Text(l.exactAccent),
            subtitle: Text(l.exactAccentHint),
            value: settings.exactAccent,
            onChanged: settings.setExactAccent,
          ),
          ListTile(
            title: Text(l.surfaceTint),
            subtitle: Text(l.surfaceTintHint),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ColorDot(color: settings.surfaceSeedColor),
                IconButton(
                  icon: const Icon(Icons.restart_alt, size: 18),
                  tooltip: l.reset,
                  onPressed:
                      settings.surfaceSeedValue == AppDefaults.surfaceSeedValue
                          ? null
                          : () => settings.setSurfaceSeed(
                              AppDefaults.surfaceSeedValue),
                ),
              ],
            ),
            onTap: () async {
              final c = await showColorPickerDialog(
                context,
                initial: settings.surfaceSeedColor,
                title: l.surfaceTint,
              );
              if (c != null) settings.setSurfaceSeed(c.toARGB32());
            },
          ),
          ListTile(
            title: Text(l.previewBackground),
            subtitle: Text(settings.previewBackground == null
                ? l.previewBackgroundAuto
                : l.previewBackgroundCustom),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ColorDot(
                  color: settings.previewBackground ??
                      context.tokens.previewBackground,
                ),
                IconButton(
                  icon: const Icon(Icons.restart_alt, size: 18),
                  tooltip: l.previewBackgroundReset,
                  onPressed: settings.previewBackground == null
                      ? null
                      : () => settings.setPreviewBackground(null),
                ),
              ],
            ),
            onTap: () async {
              final c = await showColorPickerDialog(
                context,
                initial: settings.previewBackground ??
                    context.tokens.previewBackground,
                title: l.previewBackground,
              );
              if (c != null) settings.setPreviewBackground(c.toARGB32());
            },
          ),
          const Divider(height: 24, indent: 16, endIndent: 16),

          _header(context, l.sectionInfo),
          ListTile(
            title: Text(l.languageTitle),
            trailing: DropdownButton<String>(
              value: settings.locale?.languageCode ?? 'system',
              items: [
                DropdownMenuItem(value: 'system', child: Text(l.languageSystem)),
                DropdownMenuItem(value: 'ru', child: Text(l.languageRussian)),
                DropdownMenuItem(value: 'en', child: Text(l.languageEnglish)),
              ],
              onChanged: (v) {
                if (v == null) return;
                settings.setLocale(v == 'system' ? null : Locale(v));
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(l.aboutTitle),
            onTap: () => showAppAboutDialog(context),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(
        text,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  final Color color;
  const _ColorDot({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
    );
  }
}