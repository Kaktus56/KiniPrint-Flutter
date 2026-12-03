// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get settingsTitle => 'Settings';

  @override
  String get sectionPrinter => 'Printer';

  @override
  String get sectionAppearance => 'Appearance';

  @override
  String get sectionInfo => 'Information';

  @override
  String get languageTitle => 'Language';

  @override
  String get languageSystem => 'System';

  @override
  String get languageRussian => 'Русский';

  @override
  String get languageEnglish => 'English';

  @override
  String get textHint => 'Enter text...';

  @override
  String get fontSize => 'Font size';

  @override
  String get sectionTransform => 'Transform';

  @override
  String get rotation => 'Rotation';

  @override
  String get scale => 'Scale';

  @override
  String get offsetX => 'Offset X';

  @override
  String get offsetY => 'Offset Y';

  @override
  String get sectionCrop => 'Crop';

  @override
  String get cropLeft => 'Crop left';

  @override
  String get cropRight => 'Crop right';

  @override
  String get cropTop => 'Crop top';

  @override
  String get cropBottom => 'Crop bottom';

  @override
  String get sectionPattern => 'Pattern (grid)';

  @override
  String get patternSpacing => 'Spacing (px)';

  @override
  String get sectionFilters => 'Color & filters';

  @override
  String get brightness => 'Brightness';

  @override
  String get contrast => 'Contrast';

  @override
  String get blur => 'Blur';

  @override
  String get sobel => 'Edges (Sobel)';

  @override
  String get edgeEnhance => 'Sharpen edges';

  @override
  String get invertColors => 'Invert colors';

  @override
  String get whiteBackground => 'White background (for PNG)';

  @override
  String get sectionBrush => 'Brush (editor)';

  @override
  String get brushSize => 'Brush size';

  @override
  String get colorBlack => 'Black';

  @override
  String get colorWhite => 'White';

  @override
  String get eraser => 'Eraser';

  @override
  String get clear => 'Clear';

  @override
  String get brushHint => 'PC: LMB — white, RMB — black, \'E\' — eraser';

  @override
  String get sectionBinarize => 'Binarization (print)';

  @override
  String get threshold => 'Threshold';

  @override
  String get dithering => 'Dithering (Floyd–Steinberg)';

  @override
  String get modePhoto => 'Photo';

  @override
  String get modeText => 'Text';

  @override
  String get feedPaper => 'Feed paper';

  @override
  String get resetAll => 'Reset all';

  @override
  String get aboutTitle => 'About';

  @override
  String get btOff => 'Bluetooth is off';

  @override
  String get btOnPickPrinter => 'Bluetooth ON — pick a printer';

  @override
  String connectedTo(String name) {
    return 'Connected: $name';
  }

  @override
  String get reconnect => 'Reconnect';

  @override
  String get printAction => 'PRINT';

  @override
  String transferProgress(int percent) {
    return 'SENDING: $percent% (STOP)';
  }

  @override
  String printProgress(int percent) {
    return 'PRINTING: $percent% (WAIT...)';
  }

  @override
  String get enableBluetooth => 'Turn Bluetooth on!';

  @override
  String get pickPrinterTitle => 'Pick a printer';

  @override
  String get scan => 'Scan';

  @override
  String get searching => 'Searching...';

  @override
  String get noDevices => 'No devices. Tap «Scan».';

  @override
  String get unknownDevice => 'Unknown';

  @override
  String rssiValue(int rssi) {
    return 'RSSI: $rssi dBm';
  }

  @override
  String get connecting => 'Connecting...';

  @override
  String get close => 'Close';

  @override
  String get pickImage => 'Pick an image';

  @override
  String get imageLoadError => 'Failed to load. Try another photo.';

  @override
  String get flipLabel => 'Flip';

  @override
  String get brushLock => 'Lock';

  @override
  String get reset => 'Reset';

  @override
  String get autoConnect => 'Auto-connect';

  @override
  String get autoConnectHint => 'Look for the last printer on startup';

  @override
  String get protocol => 'Protocol';

  @override
  String get protocolSingleHint =>
      'Switching becomes available when more protocols are added';

  @override
  String heatIntensity(int value) {
    return 'Print heat: $value';
  }

  @override
  String heatResetTooltip(int value) {
    return 'Reset ($value)';
  }

  @override
  String get heatExperimental =>
      'Experimental: no visible effect on the tested firmware.';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeSystem => 'System';

  @override
  String get accentColor => 'Accent color';

  @override
  String get accentColorHint => 'Buttons, sliders, headings, brush cursor';

  @override
  String get exactAccent => 'Exact accent';

  @override
  String get exactAccentHint =>
      'Use the chosen hex as-is, without Material toning. May reduce contrast in dark theme.';

  @override
  String get surfaceTint => 'Background tint';

  @override
  String get surfaceTintHint =>
      'Surfaces and panels. Independent of the accent.';

  @override
  String get previewBackground => 'Preview background';

  @override
  String get previewBackgroundAuto => 'Follow theme';

  @override
  String get previewBackgroundCustom =>
      'Custom color (does not follow the theme)';

  @override
  String get previewBackgroundReset => 'Restore theme color';

  @override
  String appVersion(String version) {
    return 'Version $version';
  }

  @override
  String get aboutUnavailable => 'Description unavailable.';

  @override
  String get printConfirmTitle => 'Start printing?';

  @override
  String printConfirmRows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Will send $count rows.',
      one: 'Will send $count row.',
    );
    return '$_temp0';
  }

  @override
  String get printConfirmAction => 'Print';

  @override
  String get printDone => 'Printing finished!';

  @override
  String get cancel => 'Cancel';

  @override
  String get apply => 'Apply';

  @override
  String sampleText(String appName) {
    return 'Hello, $appName!\nThis is a test receipt.';
  }

  @override
  String get menu => 'Menu';

  @override
  String get feedPaperTitle => 'Feed paper';

  @override
  String get feedPaperHint => 'Enter feed length in millimetres (10 - 50 mm).';

  @override
  String get feedLengthLabel => 'Length (mm)';

  @override
  String get feedAction => 'Feed';

  @override
  String get viewOnGitHub => 'View on GitHub';

  @override
  String get linkError => 'Could not open the link.';

  @override
  String firmwareVersion(String version) {
    return 'Firmware $version';
  }
}
