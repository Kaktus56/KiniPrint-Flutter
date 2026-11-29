// shared "About" dialog, used by settings and the overflow menu.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:package_info_plus/package_info_plus.dart';

Future<void> showAppAboutDialog(BuildContext context) async {
  String version = '—';
  String description = '';
  try {
    final info = await PackageInfo.fromPlatform();
    version = '${info.version}+${info.buildNumber}';
  } catch (_) {
    // Version is unavailable on some platforms; not fatal.
  }
  try {
    description = await rootBundle.loadString('assets/about.md');
  } catch (_) {
    description = 'Описание недоступно.';
  }
  if (!context.mounted) return;

  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('О программе'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('CatPrinter',
                  style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text('Версия $version',
                  style: Theme.of(ctx).textTheme.bodySmall),
              const SizedBox(height: 12),
              Text(description),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Закрыть'),
        ),
      ],
    ),
  );
}