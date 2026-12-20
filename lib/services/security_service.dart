import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Gizlilik modu (tutarları gizleme), 4 haneli PIN kilidi ve maaş günü bütçe döngüsü yöneticisi
class SecurityManager extends ChangeNotifier {
  static final SecurityManager _instance = SecurityManager._internal();
  factory SecurityManager() => _instance;
  SecurityManager._internal();

  static const String _privacyKey = 'privacy_mode_enabled';
  static const String _pinHashKey = 'app_pin_hash';
  static const String _budgetStartDayKey = 'budget_start_day';

  Box? _settingsBox;
  bool _isPrivacyMode = false;
  String? _pinHash;
  int _budgetStartDay = 1;

  bool get isPrivacyMode => _isPrivacyMode;
  bool get isPinEnabled => _pinHash != null && _pinHash!.isNotEmpty;
  int get budgetStartDay => _budgetStartDay;

  Future<void> init() async {
    _settingsBox = Hive.box('settings');
    _isPrivacyMode =
        _settingsBox?.get(_privacyKey, defaultValue: false) as bool? ?? false;
    _pinHash = _settingsBox?.get(_pinHashKey) as String?;
    final rawDay = _settingsBox?.get(_budgetStartDayKey, defaultValue: 1) as int? ?? 1;
    _budgetStartDay = rawDay.clamp(1, 28);
    notifyListeners();
  }

  Future<void> togglePrivacyMode() async {
    _isPrivacyMode = !_isPrivacyMode;
    await _settingsBox?.put(_privacyKey, _isPrivacyMode);
    notifyListeners();
  }

  Future<void> setPrivacyMode(bool enabled) async {
    if (_isPrivacyMode == enabled) return;
    _isPrivacyMode = enabled;
    await _settingsBox?.put(_privacyKey, _isPrivacyMode);
    notifyListeners();
  }

  /// PIN'i tuzlanmış özetle saklar (düz metin saklamaz)
  static String _hashPin(String pin) {
    var hash = 0x811C9DC5;
    final salted = 'cuzdan_pin_v1_$pin';
    for (final unit in salted.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  Future<void> setPin(String fourDigitPin) async {
    final hash = _hashPin(fourDigitPin);
    _pinHash = hash;
    await _settingsBox?.put(_pinHashKey, hash);
    notifyListeners();
  }

  Future<void> disablePin() async {
    _pinHash = null;
    await _settingsBox?.delete(_pinHashKey);
    notifyListeners();
  }

  bool verifyPin(String input) {
    if (!isPinEnabled) return true;
    return _hashPin(input) == _pinHash;
  }

  Future<void> setBudgetStartDay(int day) async {
    final clamped = day.clamp(1, 28);
    if (_budgetStartDay == clamped) return;
    _budgetStartDay = clamped;
    await _settingsBox?.put(_budgetStartDayKey, clamped);
    notifyListeners();
  }

  @visibleForTesting
  void resetForTesting() {
    _isPrivacyMode = false;
    _pinHash = null;
    _budgetStartDay = 1;
  }
}
