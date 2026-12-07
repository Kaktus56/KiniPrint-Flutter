// shared "About" dialog, used by settings and the overflow menu.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../l10n/app_localizations.dart';
import '../app_defaults.dart';

Future<void> showAppAboutDialog(BuildContext context) async {
  final l = AppLocalizations.of(context);
  String version = '—';
  String description = '';

  final code = Localizations.localeOf(context).languageCode;
  final known = AppLocalizations.supportedLocales
      .any((loc) => loc.languageCode == code);
  final lang = known ? code : 'en';
  
  try {
    final info = await PackageInfo.fromPlatform();
    version = '${info.version}+${info.buildNumber}';
  } catch (_) {
    // Version is unavailable on some platforms; not fatal.
  }
  try {
    description = await rootBundle.loadString('assets/about_$lang.md');
  } catch (_) {
    description = l.aboutUnavailable;
  }

  if (!context.mounted) return;

  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l.aboutTitle),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppDefaults.appName,
                  style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(l.appVersion(version),
                  style: Theme.of(ctx).textTheme.bodySmall),
              const SizedBox(height: 12),
              Text(description),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: Text(l.viewOnGitHub),
                  onPressed: () async {
                    final ok = await launchUrl(
                      Uri.parse(AppDefaults.repoUrl),
                      mode: LaunchMode.externalApplication,
                    );
                    if (!ok && ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(content: Text(l.linkError)),
                      );
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(l.close),
        ),
      ],
    ),
  );
}