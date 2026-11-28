import 'package:flutter/material.dart';
import 'app_settings.dart';
import 'app_state.dart';
import 'printer/printer_manager.dart';

class AppSettingsScope extends InheritedNotifier<AppSettings> {
  const AppSettingsScope({
    super.key,
    required AppSettings settings,
    required super.child,
  }) : super(notifier: settings);

  static AppSettings of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppSettingsScope>();
    assert(scope != null, 'AppSettingsScope not found in the widget tree');
    return scope!.notifier!;
  }
}

class AppStateScope extends InheritedNotifier<AppState> {
  const AppStateScope({
    super.key,
    required AppState state,
    required super.child,
  }) : super(notifier: state);

  /// Subscribes the caller: every AppState.notifyChanged() rebuilds it.
  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppStateScope>();
    assert(scope != null, 'AppStateScope not found in the widget tree');
    return scope!.notifier!;
  }
}

class PrinterScope extends InheritedNotifier<PrinterManager> {
  const PrinterScope({
    super.key,
    required PrinterManager printer,
    required super.child,
  }) : super(notifier: printer);

  /// Subscribing lookup — use only in small widgets that show printer status.
  static PrinterManager of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<PrinterScope>();
    assert(scope != null, 'PrinterScope not found in the widget tree');
    return scope!.notifier!;
  }

  /// Non-subscribing lookup. Printer updates are handled by local
  /// ListenableBuilder widgets, so a whole screen must not rebuild on every
  /// progress tick (~66 notifications per second during transfer).
  static PrinterManager read(BuildContext context) {
    final element = context.getElementForInheritedWidgetOfExactType<PrinterScope>();
    assert(element != null, 'PrinterScope not found in the widget tree');
    return (element!.widget as PrinterScope).notifier!;
  }
}