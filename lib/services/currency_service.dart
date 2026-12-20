import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';

import 'security_service.dart';

/// Desteklenen para birimi modeli
class CurrencyInfo {
  final String code;
  final String name;
  final String symbol;
  final String locale;

  const CurrencyInfo({
    required this.code,
    required this.name,
    required this.symbol,
    required this.locale,
  });
}

/// Para birimi yöneticisi - seçili para birimini saklar ve tutar formatlar
class CurrencyManager extends ChangeNotifier {
  static final CurrencyManager _instance = CurrencyManager._internal();
  factory CurrencyManager() => _instance;
  CurrencyManager._internal();

  static const String _settingsKey = 'selectedCurrencyCode';

  /// TCMB kurlarıyla dönüşümü desteklenen para birimleri
  static const List<CurrencyInfo> supportedCurrencies = [
    CurrencyInfo(code: 'TRY', name: 'Türk Lirası', symbol: '₺', locale: 'tr_TR'),
    CurrencyInfo(code: 'USD', name: 'US Dolar', symbol: '\$', locale: 'en_US'),
    CurrencyInfo(code: 'EUR', name: 'Euro', symbol: '€', locale: 'de_DE'),
  ];

  Box? _settingsBox;
  String _selectedCurrencyCode = 'TRY';

  CurrencyInfo get selectedCurrency => infoForCode(_selectedCurrencyCode);

  static CurrencyInfo infoForCode(String code) {
    final normalized = code.toUpperCase();
    return supportedCurrencies.firstWhere(
      (c) => c.code == normalized,
      orElse: () => supportedCurrencies.first,
    );
  }

  String get currencySymbol => selectedCurrency.symbol;
  String get currencyCode => selectedCurrency.code;
  String get symbol => selectedCurrency.symbol;

  Future<void> init() async {
    _settingsBox = Hive.box('settings');
    _selectedCurrencyCode =
        _settingsBox?.get(_settingsKey, defaultValue: 'TRY') as String? ?? 'TRY';
    if (!supportedCurrencies.any((c) => c.code == _selectedCurrencyCode)) {
      _selectedCurrencyCode = 'TRY';
      await _settingsBox?.put(_settingsKey, 'TRY');
    }
    notifyListeners();
  }

  Future<void> setCurrency(String code) async {
    final upper = code.toUpperCase();
    if (!supportedCurrencies.any((c) => c.code == upper)) return;
    _selectedCurrencyCode = upper;
    await _settingsBox?.put(_settingsKey, upper);
    notifyListeners();
  }

  /// Tutarı seçili para birimi sembolü ile formatlar (Gizlilik modunda maskeler)
  String format(double amount, {bool respectPrivacy = true}) =>
      formatWithCode(amount, _selectedCurrencyCode, respectPrivacy: respectPrivacy);

  /// Tutarı belirtilen para birimi sembolü ile formatlar
  String formatWithCode(
    double amount,
    String code, {
    bool respectPrivacy = true,
  }) {
    final info = infoForCode(code);
    if (respectPrivacy && SecurityManager().isPrivacyMode) {
      return '${info.symbol}••••';
    }
    final formatter = NumberFormat.currency(
      locale: info.locale,
      symbol: info.symbol,
      decimalDigits: 2,
    );
    return formatter.format(amount);
  }
}
