import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ru.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ru'),
  ];

  /// No description provided for @settingsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Настройки'**
  String get settingsTitle;

  /// No description provided for @sectionPrinter.
  ///
  /// In ru, this message translates to:
  /// **'Принтер'**
  String get sectionPrinter;

  /// No description provided for @sectionAppearance.
  ///
  /// In ru, this message translates to:
  /// **'Оформление'**
  String get sectionAppearance;

  /// No description provided for @sectionInfo.
  ///
  /// In ru, this message translates to:
  /// **'Информация'**
  String get sectionInfo;

  /// No description provided for @languageTitle.
  ///
  /// In ru, this message translates to:
  /// **'Язык'**
  String get languageTitle;

  /// No description provided for @languageSystem.
  ///
  /// In ru, this message translates to:
  /// **'Системный'**
  String get languageSystem;

  /// No description provided for @languageRussian.
  ///
  /// In ru, this message translates to:
  /// **'Русский'**
  String get languageRussian;

  /// No description provided for @languageEnglish.
  ///
  /// In ru, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @textHint.
  ///
  /// In ru, this message translates to:
  /// **'Введите текст...'**
  String get textHint;

  /// No description provided for @fontSize.
  ///
  /// In ru, this message translates to:
  /// **'Размер шрифта'**
  String get fontSize;

  /// No description provided for @sectionTransform.
  ///
  /// In ru, this message translates to:
  /// **'Трансформация'**
  String get sectionTransform;

  /// No description provided for @rotation.
  ///
  /// In ru, this message translates to:
  /// **'Поворот'**
  String get rotation;

  /// No description provided for @scale.
  ///
  /// In ru, this message translates to:
  /// **'Масштаб'**
  String get scale;

  /// No description provided for @offsetX.
  ///
  /// In ru, this message translates to:
  /// **'Сдвиг X'**
  String get offsetX;

  /// No description provided for @offsetY.
  ///
  /// In ru, this message translates to:
  /// **'Сдвиг Y'**
  String get offsetY;

  /// No description provided for @sectionCrop.
  ///
  /// In ru, this message translates to:
  /// **'Обрезать'**
  String get sectionCrop;

  /// No description provided for @cropLeft.
  ///
  /// In ru, this message translates to:
  /// **'Обрезка слева'**
  String get cropLeft;

  /// No description provided for @cropRight.
  ///
  /// In ru, this message translates to:
  /// **'Обрезка справа'**
  String get cropRight;

  /// No description provided for @cropTop.
  ///
  /// In ru, this message translates to:
  /// **'Обрезка сверху'**
  String get cropTop;

  /// No description provided for @cropBottom.
  ///
  /// In ru, this message translates to:
  /// **'Обрезка снизу'**
  String get cropBottom;

  /// No description provided for @sectionPattern.
  ///
  /// In ru, this message translates to:
  /// **'Паттерн (сетка)'**
  String get sectionPattern;

  /// No description provided for @patternSpacing.
  ///
  /// In ru, this message translates to:
  /// **'Отступ (px)'**
  String get patternSpacing;

  /// No description provided for @sectionFilters.
  ///
  /// In ru, this message translates to:
  /// **'Цвет и фильтры'**
  String get sectionFilters;

  /// No description provided for @brightness.
  ///
  /// In ru, this message translates to:
  /// **'Яркость'**
  String get brightness;

  /// No description provided for @contrast.
  ///
  /// In ru, this message translates to:
  /// **'Контраст'**
  String get contrast;

  /// No description provided for @blur.
  ///
  /// In ru, this message translates to:
  /// **'Размытие'**
  String get blur;

  /// No description provided for @sobel.
  ///
  /// In ru, this message translates to:
  /// **'Контуры (Sobel)'**
  String get sobel;

  /// No description provided for @edgeEnhance.
  ///
  /// In ru, this message translates to:
  /// **'Усилить края (Sharpen)'**
  String get edgeEnhance;

  /// No description provided for @invertColors.
  ///
  /// In ru, this message translates to:
  /// **'Инверсия цветов'**
  String get invertColors;

  /// No description provided for @whiteBackground.
  ///
  /// In ru, this message translates to:
  /// **'Белый фон (для PNG)'**
  String get whiteBackground;

  /// No description provided for @sectionBrush.
  ///
  /// In ru, this message translates to:
  /// **'Кисть (редактор)'**
  String get sectionBrush;

  /// No description provided for @brushSize.
  ///
  /// In ru, this message translates to:
  /// **'Размер кисти'**
  String get brushSize;

  /// No description provided for @colorBlack.
  ///
  /// In ru, this message translates to:
  /// **'Чёрный'**
  String get colorBlack;

  /// No description provided for @colorWhite.
  ///
  /// In ru, this message translates to:
  /// **'Белый'**
  String get colorWhite;

  /// No description provided for @eraser.
  ///
  /// In ru, this message translates to:
  /// **'Ластик'**
  String get eraser;

  /// No description provided for @clear.
  ///
  /// In ru, this message translates to:
  /// **'Очистить'**
  String get clear;

  /// No description provided for @brushHint.
  ///
  /// In ru, this message translates to:
  /// **'ПК: ЛКМ — белый, ПКМ — чёрный, \'E\' — ластик'**
  String get brushHint;

  /// No description provided for @sectionBinarize.
  ///
  /// In ru, this message translates to:
  /// **'Бинаризация (печать)'**
  String get sectionBinarize;

  /// No description provided for @threshold.
  ///
  /// In ru, this message translates to:
  /// **'Порог'**
  String get threshold;

  /// No description provided for @dithering.
  ///
  /// In ru, this message translates to:
  /// **'Дизеринг (Floyd–Steinberg)'**
  String get dithering;

  /// No description provided for @modePhoto.
  ///
  /// In ru, this message translates to:
  /// **'Фото'**
  String get modePhoto;

  /// No description provided for @modeText.
  ///
  /// In ru, this message translates to:
  /// **'Текст'**
  String get modeText;

  /// No description provided for @feedPaper.
  ///
  /// In ru, this message translates to:
  /// **'Выдвинуть бумагу'**
  String get feedPaper;

  /// No description provided for @resetAll.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить всё'**
  String get resetAll;

  /// No description provided for @aboutTitle.
  ///
  /// In ru, this message translates to:
  /// **'О программе'**
  String get aboutTitle;

  /// No description provided for @btOff.
  ///
  /// In ru, this message translates to:
  /// **'Bluetooth выключен'**
  String get btOff;

  /// No description provided for @btOnPickPrinter.
  ///
  /// In ru, this message translates to:
  /// **'Bluetooth ON — выберите принтер'**
  String get btOnPickPrinter;

  /// No description provided for @connectedTo.
  ///
  /// In ru, this message translates to:
  /// **'Подключен: {name}'**
  String connectedTo(String name);

  /// No description provided for @reconnect.
  ///
  /// In ru, this message translates to:
  /// **'Переподключиться'**
  String get reconnect;

  /// No description provided for @printAction.
  ///
  /// In ru, this message translates to:
  /// **'РАСПЕЧАТАТЬ'**
  String get printAction;

  /// No description provided for @transferProgress.
  ///
  /// In ru, this message translates to:
  /// **'ОТПРАВКА: {percent}% (СТОП)'**
  String transferProgress(int percent);

  /// No description provided for @printProgress.
  ///
  /// In ru, this message translates to:
  /// **'ПЕЧАТЬ: {percent}% (ЖДИТЕ...)'**
  String printProgress(int percent);

  /// No description provided for @enableBluetooth.
  ///
  /// In ru, this message translates to:
  /// **'Включите Bluetooth!'**
  String get enableBluetooth;

  /// No description provided for @pickPrinterTitle.
  ///
  /// In ru, this message translates to:
  /// **'Выбор принтера'**
  String get pickPrinterTitle;

  /// No description provided for @scan.
  ///
  /// In ru, this message translates to:
  /// **'Сканировать'**
  String get scan;

  /// No description provided for @searching.
  ///
  /// In ru, this message translates to:
  /// **'Поиск...'**
  String get searching;

  /// No description provided for @noDevices.
  ///
  /// In ru, this message translates to:
  /// **'Нет устройств. Нажмите «Сканировать».'**
  String get noDevices;

  /// No description provided for @unknownDevice.
  ///
  /// In ru, this message translates to:
  /// **'Неизвестно'**
  String get unknownDevice;

  /// No description provided for @rssiValue.
  ///
  /// In ru, this message translates to:
  /// **'RSSI: {rssi} dBm'**
  String rssiValue(int rssi);

  /// No description provided for @connecting.
  ///
  /// In ru, this message translates to:
  /// **'Подключение...'**
  String get connecting;

  /// No description provided for @close.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть'**
  String get close;

  /// No description provided for @pickImage.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать изображение'**
  String get pickImage;

  /// No description provided for @imageLoadError.
  ///
  /// In ru, this message translates to:
  /// **'Ошибка загрузки. Попробуйте другое фото.'**
  String get imageLoadError;

  /// No description provided for @flipLabel.
  ///
  /// In ru, this message translates to:
  /// **'Отразить'**
  String get flipLabel;

  /// No description provided for @brushLock.
  ///
  /// In ru, this message translates to:
  /// **'Блокировка'**
  String get brushLock;

  /// No description provided for @reset.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить'**
  String get reset;

  /// No description provided for @autoConnect.
  ///
  /// In ru, this message translates to:
  /// **'Автоподключение'**
  String get autoConnect;

  /// No description provided for @autoConnectHint.
  ///
  /// In ru, this message translates to:
  /// **'Искать последний принтер при запуске'**
  String get autoConnectHint;

  /// No description provided for @protocol.
  ///
  /// In ru, this message translates to:
  /// **'Протокол'**
  String get protocol;

  /// No description provided for @protocolSingleHint.
  ///
  /// In ru, this message translates to:
  /// **'Переключение появится при добавлении протоколов'**
  String get protocolSingleHint;

  /// No description provided for @heatIntensity.
  ///
  /// In ru, this message translates to:
  /// **'Сила нагрева: {value}'**
  String heatIntensity(int value);

  /// No description provided for @heatResetTooltip.
  ///
  /// In ru, this message translates to:
  /// **'Сбросить ({value})'**
  String heatResetTooltip(int value);

  /// No description provided for @heatExperimental.
  ///
  /// In ru, this message translates to:
  /// **'Экспериментально: на проверенной прошивке эффекта не видно.'**
  String get heatExperimental;

  /// No description provided for @themeLight.
  ///
  /// In ru, this message translates to:
  /// **'Светлая'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In ru, this message translates to:
  /// **'Тёмная'**
  String get themeDark;

  /// No description provided for @themeSystem.
  ///
  /// In ru, this message translates to:
  /// **'Система'**
  String get themeSystem;

  /// No description provided for @accentColor.
  ///
  /// In ru, this message translates to:
  /// **'Акцентный цвет'**
  String get accentColor;

  /// No description provided for @accentColorHint.
  ///
  /// In ru, this message translates to:
  /// **'Кнопки, ползунки, заголовки, курсор кисти'**
  String get accentColorHint;

  /// No description provided for @exactAccent.
  ///
  /// In ru, this message translates to:
  /// **'Точный акцент'**
  String get exactAccent;

  /// No description provided for @exactAccentHint.
  ///
  /// In ru, this message translates to:
  /// **'Использовать выбранный hex как есть, без оттенка Material. Может снизить контраст в тёмной теме.'**
  String get exactAccentHint;

  /// No description provided for @surfaceTint.
  ///
  /// In ru, this message translates to:
  /// **'Оттенок фона'**
  String get surfaceTint;

  /// No description provided for @surfaceTintHint.
  ///
  /// In ru, this message translates to:
  /// **'Поверхности и панели. Не зависит от акцента.'**
  String get surfaceTintHint;

  /// No description provided for @previewBackground.
  ///
  /// In ru, this message translates to:
  /// **'Фон предпросмотра'**
  String get previewBackground;

  /// No description provided for @previewBackgroundAuto.
  ///
  /// In ru, this message translates to:
  /// **'Как в теме'**
  String get previewBackgroundAuto;

  /// No description provided for @previewBackgroundCustom.
  ///
  /// In ru, this message translates to:
  /// **'Свой цвет (не меняется при смене темы)'**
  String get previewBackgroundCustom;

  /// No description provided for @previewBackgroundReset.
  ///
  /// In ru, this message translates to:
  /// **'Вернуть цвет темы'**
  String get previewBackgroundReset;

  /// No description provided for @appVersion.
  ///
  /// In ru, this message translates to:
  /// **'Версия {version}'**
  String appVersion(String version);

  /// No description provided for @aboutUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Описание недоступно.'**
  String get aboutUnavailable;

  /// No description provided for @printConfirmTitle.
  ///
  /// In ru, this message translates to:
  /// **'Начать печать?'**
  String get printConfirmTitle;

  /// No description provided for @printConfirmRows.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{Будет отправлена {count} строка.} few{Будет отправлено {count} строки.} many{Будет отправлено {count} строк.} other{Будет отправлено {count} строки.}}'**
  String printConfirmRows(int count);

  /// No description provided for @printConfirmAction.
  ///
  /// In ru, this message translates to:
  /// **'Печать'**
  String get printConfirmAction;

  /// No description provided for @printDone.
  ///
  /// In ru, this message translates to:
  /// **'Печать завершена!'**
  String get printDone;

  /// No description provided for @cancel.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get cancel;

  /// No description provided for @apply.
  ///
  /// In ru, this message translates to:
  /// **'Применить'**
  String get apply;

  /// No description provided for @sampleText.
  ///
  /// In ru, this message translates to:
  /// **'Привет, {appName}!\nЭто тестовый чек.'**
  String sampleText(String appName);

  /// No description provided for @menu.
  ///
  /// In ru, this message translates to:
  /// **'Меню'**
  String get menu;

  /// No description provided for @feedPaperTitle.
  ///
  /// In ru, this message translates to:
  /// **'Прокрутить бумагу'**
  String get feedPaperTitle;

  /// No description provided for @feedPaperHint.
  ///
  /// In ru, this message translates to:
  /// **'Введите высоту прокрутки в миллиметрах (10 - 50 мм).'**
  String get feedPaperHint;

  /// No description provided for @feedLengthLabel.
  ///
  /// In ru, this message translates to:
  /// **'Длина (мм)'**
  String get feedLengthLabel;

  /// No description provided for @feedAction.
  ///
  /// In ru, this message translates to:
  /// **'Выдвинуть'**
  String get feedAction;

  /// No description provided for @viewOnGitHub.
  ///
  /// In ru, this message translates to:
  /// **'Открыть на GitHub'**
  String get viewOnGitHub;

  /// No description provided for @linkError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось открыть ссылку.'**
  String get linkError;

  /// No description provided for @firmwareVersion.
  ///
  /// In ru, this message translates to:
  /// **'Прошивка {version}'**
  String firmwareVersion(String version);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ru'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ru':
      return AppLocalizationsRu();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
