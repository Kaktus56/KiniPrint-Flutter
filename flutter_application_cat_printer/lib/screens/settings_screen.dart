// settings route. Kept out of main.dart on purpose.
import 'package:flutter/material.dart';
import '../app_scope.dart';
import '../printer/protocol_registry.dart';
import '../widgets/about_dialog.dart';
import '../app_defaults.dart';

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

    return Scaffold(
      appBar: AppBar(title: const Text('Настройки')),
      body: ListView(
        children: [
          _header(context, 'Принтер'),
          SwitchListTile(
            title: const Text('Автоподключение'),
            subtitle: const Text('Искать последний принтер при запуске'),
            value: printer.autoConnectEnabled,
            onChanged: (v) => printer.setAutoConnectEnabled(v),
          ),
          ListTile(
            title: const Text('Протокол'),
            subtitle: protocols.length < 2
                ? const Text('Переключение появится при добавлении протоколов')
                : null,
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
          ListTile(
            title: Row(
              children: [
                Expanded(child: Text('Сила нагрева: ${heat.round()}')),
                IconButton(
                  icon: const Icon(Icons.restart_alt, size: 18),
                  tooltip: 'Сбросить (${AppDefaults.heatIntensity})',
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
                const Text(
                  'Экспериментально: на проверенной прошивке эффекта не видно.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),

          _header(context, 'Оформление'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode),
                  label: Text('Светлая'),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode),
                  label: Text('Тёмная'),
                ),
                ButtonSegment(
                  value: ThemeMode.system,
                  icon: Icon(Icons.brightness_auto),
                  label: Text('Система'),
                ),
              ],
              selected: {settings.themeMode},
              onSelectionChanged: (s) => settings.setThemeMode(s.first),
            ),
          ),

          _header(context, 'Информация'),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('О программе'),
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