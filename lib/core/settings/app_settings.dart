import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSettings {
  AppSettings._();
  static final AppSettings instance = AppSettings._();

  final ValueNotifier<bool> notificationsEnabled = ValueNotifier(true);

  /// Whether SOS plays a loud siren (true) or stays completely silent
  /// (false) — silent mode matters when the person doesn't want whoever
  /// is nearby to know help was requested. Defaults to loud.
  final ValueNotifier<bool> sirenEnabled = ValueNotifier(true);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    notificationsEnabled.value = prefs.getBool('notifications_enabled') ?? true;
    sirenEnabled.value = prefs.getBool('sos_siren_enabled') ?? true;
  }

  Future<void> setNotifications(bool value) async {
    notificationsEnabled.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notifications_enabled', value);
  }

  Future<void> setSirenEnabled(bool value) async {
    sirenEnabled.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('sos_siren_enabled', value);
  }
}