// Visuals unchanged. Fix: the feed button now reacts to connect/disconnect.
import 'package:flutter/material.dart';
import '../app_scope.dart';
import '../printer/printer_manager.dart';
import '../theme/app_tokens.dart';
import '../screens/settings_screen.dart';
import 'about_dialog.dart';

class FiltersTopBar extends StatelessWidget {
  const FiltersTopBar({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    // Non-subscribing: only the feed button below listens to the printer,
    // so print progress ticks do not rebuild the whole row.
    final printer = PrinterScope.read(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Expanded(
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Фото'), icon: Icon(Icons.image)),
                ButtonSegment(value: 1, label: Text('Текст'), icon: Icon(Icons.text_fields)),
              ],
              selected: {state.currentMode},
              onSelectionChanged: (Set<int> selection) {
                state.currentMode = selection.first;
                state.updatePreview();
              },
            ),
          ),
          const SizedBox(width: 8),
          ListenableBuilder(
            listenable: printer,
            builder: (context, _) => IconButton.filledTonal(
              onPressed: printer.isConnected
                  ? () => _showFeedDialog(context, printer)
                  : null,
              icon: const Icon(Icons.south),
              tooltip: 'Выдвинуть бумагу',
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            tooltip: 'Меню',
            onSelected: (value) {
              if (value == 'reset_all') {
                state.resetAll();
              } else if (value == 'settings') {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                );
              } else if (value == 'about') {
                showAppAboutDialog(context);
                /*
                showAboutDialog(
                  context: context,
                  applicationName: 'Cat Printer',
                  applicationVersion: 'v1.0.0',
                  applicationLegalese: 'Сделано с любовью для чековых принтеров.',
                );*/
              }
            },
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'reset_all',
                child: ListTile(
                  leading: Icon(Icons.restart_alt, color: context.tokens.iconDestructive),
                  title: Text('Сбросить всё'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: 'settings',
                child: ListTile(
                  leading: Icon(Icons.settings),
                  title: Text('Настройки'),
                ),
              ),
              const PopupMenuItem<String>(
                value: 'about',
                child: ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text('О программе'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

void _showFeedDialog(BuildContext context, PrinterManager printer) {
  final feedController = TextEditingController(text: '20');
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Прокрутить бумагу'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Введите высоту прокрутки в миллиметрах (10 - 50 мм).'),
          const SizedBox(height: 16),
          TextField(
            controller: feedController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Длина (мм)',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: () {
            final mm = int.tryParse(feedController.text) ?? 20;
            // 1 mm is about 8 rows (pixels) on a thermal printer.
            final lines = (mm * 8).clamp(10, 400);
            printer.feedPaper(lines);
            Navigator.pop(ctx);
          },
          child: const Text('Выдвинуть'),
        ),
      ],
    ),
  ).then((_) => feedController.dispose());
}