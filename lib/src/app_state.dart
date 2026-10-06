import 'package:flutter/foundation.dart';

import 'models.dart';
import 'native_bridge.dart';

/// Single shared copy of what the native side is holding. Every screen listens
/// to this, so a change made in settings shows up on the home screen without
/// any plumbing between them.
class AppState extends ChangeNotifier {
  AppState._();

  static final AppState instance = AppState._();

  NativeStatus status = NativeStatus.unknown;
  AppSettings settings = const AppSettings();
  List<SilentRule> rules = const [];
  bool loading = true;

  ProtectionMode get mode => status.mode;

  /// Silencing is on *and* something is actually able to carry it out.
  bool get active => settings.enabled && mode != ProtectionMode.none;

  Future<void> refresh() async {
    final results = await Future.wait([
      NativeBridge.status(),
      NativeBridge.settings(),
      NativeBridge.rules(),
    ]);
    status = results[0] as NativeStatus;
    settings = results[1] as AppSettings;
    rules = results[2] as List<SilentRule>;
    loading = false;
    notifyListeners();
  }

  /// Re-reads only the permission state, after returning from a system screen.
  Future<void> refreshStatus() async {
    status = await NativeBridge.status();
    notifyListeners();
  }

  Future<void> updateSettings(AppSettings next) async {
    settings = next;
    notifyListeners();
    await NativeBridge.saveSettings(next);
  }

  Future<void> updateRules(List<SilentRule> next) async {
    rules = next;
    notifyListeners();
    await NativeBridge.saveRules(next);
  }

  Future<void> addRule(SilentRule rule) => updateRules([...rules, rule]);

  Future<void> removeRule(SilentRule rule) =>
      updateRules(rules.where((r) => r.digits != rule.digits).toList());

  Future<void> replaceRule(SilentRule rule) => updateRules([
    for (final r in rules) if (r.digits == rule.digits) rule else r,
  ]);
}
