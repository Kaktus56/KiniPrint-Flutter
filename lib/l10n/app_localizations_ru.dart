// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get settingsTitle => 'Настройки';

  @override
  String get sectionPrinter => 'Принтер';

  @override
  String get sectionAppearance => 'Оформление';

  @override
  String get sectionInfo => 'Информация';

  @override
  String get languageTitle => 'Язык';

  @override
  String get languageSystem => 'Системный';

  @override
  String get languageRussian => 'Русский';

  @override
  String get languageEnglish => 'English';

  @override
  String get textHint => 'Введите текст...';

  @override
  String get fontSize => 'Размер шрифта';

  @override
  String get sectionTransform => 'Трансформация';

  @override
  String get rotation => 'Поворот';

  @override
  String get scale => 'Масштаб';

  @override
  String get offsetX => 'Сдвиг X';

  @override
  String get offsetY => 'Сдвиг Y';

  @override
  String get sectionCrop => 'Обрезать';

  @override
  String get cropLeft => 'Обрезка слева';

  @override
  String get cropRight => 'Обрезка справа';

  @override
  String get cropTop => 'Обрезка сверху';

  @override
  String get cropBottom => 'Обрезка снизу';

  @override
  String get sectionPattern => 'Паттерн (сетка)';

  @override
  String get patternSpacing => 'Отступ (px)';

  @override
  String get sectionFilters => 'Цвет и фильтры';

  @override
  String get brightness => 'Яркость';

  @override
  String get contrast => 'Контраст';

  @override
  String get blur => 'Размытие';

  @override
  String get sobel => 'Контуры (Sobel)';

  @override
  String get edgeEnhance => 'Усилить края (Sharpen)';

  @override
  String get invertColors => 'Инверсия цветов';

  @override
  String get whiteBackground => 'Белый фон (для PNG)';

  @override
  String get sectionBrush => 'Кисть (редактор)';

  @override
  String get brushSize => 'Размер кисти';

  @override
  String get colorBlack => 'Чёрный';

  @override
  String get colorWhite => 'Белый';

  @override
  String get eraser => 'Ластик';

  @override
  String get clear => 'Очистить';

  @override
  String get brushHint => 'ПК: ЛКМ — белый, ПКМ — чёрный, \'E\' — ластик';

  @override
  String get sectionBinarize => 'Бинаризация (печать)';

  @override
  String get threshold => 'Порог';

  @override
  String get dithering => 'Дизеринг (Floyd–Steinberg)';

  @override
  String get modePhoto => 'Фото';

  @override
  String get modeText => 'Текст';

  @override
  String get feedPaper => 'Выдвинуть бумагу';

  @override
  String get resetAll => 'Сбросить всё';

  @override
  String get aboutTitle => 'О программе';

  @override
  String get btOff => 'Bluetooth выключен';

  @override
  String get btOnPickPrinter => 'Bluetooth ON — выберите принтер';

  @override
  String connectedTo(String name) {
    return 'Подключен: $name';
  }

  @override
  String get reconnect => 'Переподключиться';

  @override
  String get printAction => 'РАСПЕЧАТАТЬ';

  @override
  String transferProgress(int percent) {
    return 'ОТПРАВКА: $percent% (СТОП)';
  }

  @override
  String printProgress(int percent) {
    return 'ПЕЧАТЬ: $percent% (ЖДИТЕ...)';
  }

  @override
  String get enableBluetooth => 'Включите Bluetooth!';

  @override
  String get pickPrinterTitle => 'Выбор принтера';

  @override
  String get scan => 'Сканировать';

  @override
  String get searching => 'Поиск...';

  @override
  String get noDevices => 'Нет устройств. Нажмите «Сканировать».';

  @override
  String get unknownDevice => 'Неизвестно';

  @override
  String rssiValue(int rssi) {
    return 'RSSI: $rssi dBm';
  }

  @override
  String get connecting => 'Подключение...';

  @override
  String get close => 'Закрыть';

  @override
  String get pickImage => 'Выбрать изображение';

  @override
  String get imageLoadError => 'Ошибка загрузки. Попробуйте другое фото.';

  @override
  String get flipLabel => 'Отразить';

  @override
  String get brushLock => 'Блокировка';

  @override
  String get reset => 'Сбросить';

  @override
  String get autoConnect => 'Автоподключение';

  @override
  String get autoConnectHint => 'Искать последний принтер при запуске';

  @override
  String get protocol => 'Протокол';

  @override
  String get protocolSingleHint =>
      'Переключение появится при добавлении протоколов';

  @override
  String heatIntensity(int value) {
    return 'Сила нагрева: $value';
  }

  @override
  String heatResetTooltip(int value) {
    return 'Сбросить ($value)';
  }

  @override
  String get heatExperimental =>
      'Экспериментально: на проверенной прошивке эффекта не видно.';

  @override
  String get themeLight => 'Светлая';

  @override
  String get themeDark => 'Тёмная';

  @override
  String get themeSystem => 'Система';

  @override
  String get accentColor => 'Акцентный цвет';

  @override
  String get accentColorHint => 'Кнопки, ползунки, заголовки, курсор кисти';

  @override
  String get exactAccent => 'Точный акцент';

  @override
  String get exactAccentHint =>
      'Использовать выбранный hex как есть, без оттенка Material. Может снизить контраст в тёмной теме.';

  @override
  String get surfaceTint => 'Оттенок фона';

  @override
  String get surfaceTintHint => 'Поверхности и панели. Не зависит от акцента.';

  @override
  String get previewBackground => 'Фон предпросмотра';

  @override
  String get previewBackgroundAuto => 'Как в теме';

  @override
  String get previewBackgroundCustom =>
      'Свой цвет (не меняется при смене темы)';

  @override
  String get previewBackgroundReset => 'Вернуть цвет темы';

  @override
  String appVersion(String version) {
    return 'Версия $version';
  }

  @override
  String get aboutUnavailable => 'Описание недоступно.';

  @override
  String get printConfirmTitle => 'Начать печать?';

  @override
  String printConfirmRows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Будет отправлено $count строки.',
      many: 'Будет отправлено $count строк.',
      few: 'Будет отправлено $count строки.',
      one: 'Будет отправлена $count строка.',
    );
    return '$_temp0';
  }

  @override
  String get printConfirmAction => 'Печать';

  @override
  String get printDone => 'Печать завершена!';

  @override
  String get cancel => 'Отмена';

  @override
  String get apply => 'Применить';

  @override
  String sampleText(String appName) {
    return 'Привет, $appName!\nЭто тестовый чек.';
  }

  @override
  String get menu => 'Меню';

  @override
  String get feedPaperTitle => 'Прокрутить бумагу';

  @override
  String get feedPaperHint =>
      'Введите высоту прокрутки в миллиметрах (10 - 50 мм).';

  @override
  String get feedLengthLabel => 'Длина (мм)';

  @override
  String get feedAction => 'Выдвинуть';

  @override
  String get viewOnGitHub => 'Открыть на GitHub';

  @override
  String get linkError => 'Не удалось открыть ссылку.';

  @override
  String firmwareVersion(String version) {
    return 'Прошивка $version';
  }
}
