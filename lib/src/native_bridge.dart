import 'dart:convert';

import 'package:flutter/services.dart';

import 'models.dart';

/// Result of restoring a backup file.
enum ImportResult { restored, cancelled, failed }

/// Thin wrapper over the platform channel. Rules and settings live in native
/// SharedPreferences because the call screening service, the broadcast
/// receiver and the quick settings tile all run when the Dart engine is dead.
class NativeBridge {
  static const _channel = MethodChannel('com.example.silent_caller/native');

  static Future<NativeStatus> status() async {
    final map = await _channel.invokeMethod<Map<dynamic, dynamic>>('getStatus');
    return map == null ? NativeStatus.unknown : NativeStatus.fromMap(map);
  }

  /// Wallpaper-derived accent on Android 12+, null on anything older.
  static Future<Color?> systemAccent() async {
    final value = await _channel.invokeMethod<int>('getSystemAccent');
    return value == null ? null : Color(value);
  }

  // ---- rules ---------------------------------------------------------

  static Future<List<SilentRule>> rules() async {
    final json = await _channel.invokeMethod<String>('getRules') ?? '[]';
    final decoded = jsonDecode(json) as List<dynamic>;
    return decoded
        .map((e) => SilentRule.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static Future<void> saveRules(List<SilentRule> rules) => _channel.invokeMethod(
    'saveRules',
    jsonEncode(rules.map((r) => r.toJson()).toList()),
  );

  // ---- settings ------------------------------------------------------

  static Future<AppSettings> settings() async {
    final json = await _channel.invokeMethod<String>('getSettings') ?? '{}';
    return AppSettings.fromJson(jsonDecode(json) as Map<String, dynamic>);
  }

  static Future<void> saveSettings(AppSettings settings) =>
      _channel.invokeMethod('saveSettings', jsonEncode(settings.toJson()));

  // ---- history -------------------------------------------------------

  static Future<List<SilenceEvent>> log() async {
    final json = await _channel.invokeMethod<String>('getLog') ?? '[]';
    final decoded = jsonDecode(json) as List<dynamic>;
    return decoded
        .map((e) => SilenceEvent.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static Future<void> clearLog() => _channel.invokeMethod('clearLog');

  // ---- roles and permissions -----------------------------------------

  /// Shows the system dialog asking to become the call screening app.
  static Future<bool> requestScreeningRole() async =>
      await _channel.invokeMethod<bool>('requestScreeningRole') ?? false;

  static Future<bool> requestPhonePermissions() async =>
      await _channel.invokeMethod<bool>('requestPhonePermissions') ?? false;

  static Future<bool> requestNotificationPermission() async =>
      await _channel.invokeMethod<bool>('requestNotificationPermission') ?? false;

  static Future<bool> requestSmsPermission() async =>
      await _channel.invokeMethod<bool>('requestSmsPermission') ?? false;

  static Future<void> openDndSettings() =>
      _channel.invokeMethod('openDndSettings');

  static Future<void> openAppSettings() =>
      _channel.invokeMethod('openAppSettings');

  // ---- backup --------------------------------------------------------

  /// Opens the system "save file" picker. True if a file was written.
  static Future<bool> exportBackup() async =>
      await _channel.invokeMethod<bool>('exportBackup') ?? false;

  /// Opens the system file picker. Returns how it went and how many rules
  /// were restored.
  static Future<(ImportResult, int)> importBackup() async {
    final count = await _channel.invokeMethod<int>('importBackup') ?? -1;
    return switch (count) {
      -2 => (ImportResult.cancelled, 0),
      < 0 => (ImportResult.failed, 0),
      _ => (ImportResult.restored, count),
    };
  }
}
