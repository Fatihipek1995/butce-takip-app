import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Desteklenen para birimi modeli
class CurrencyInfo {
  final String code;
  final String name;
  final String symbol;

  const CurrencyInfo({
    required this.code,
    required this.name,
    required this.symbol,
  });
}

/// Para birimi yöneticisi - seçili para birimini saklar ve tutar formatlar
class CurrencyManager extends ChangeNotifier {
  static final CurrencyManager _instance = CurrencyManager._internal();
  factory CurrencyManager() => _instance;
  CurrencyManager._internal();

  static const String _settingsKey = 'selectedCurrencyCode';

  /// Desteklenen para birimleri listesi
  static const List<CurrencyInfo> supportedCurrencies = [
    CurrencyInfo(code: 'TRY', name: 'Türk Lirası', symbol: '₺'),
    CurrencyInfo(code: 'USD', name: 'US Dolar', symbol: '\$'),
    CurrencyInfo(code: 'EUR', name: 'Euro', symbol: '€'),
    CurrencyInfo(code: 'GBP', name: 'İngiliz Sterlini', symbol: '£'),
    CurrencyInfo(code: 'CHF', name: 'İsviçre Frangı', symbol: 'CHF'),
    CurrencyInfo(code: 'JPY', name: 'Japon Yeni', symbol: '¥'),
  ];

  late Box _settingsBox;
  String _selectedCurrencyCode = 'TRY';

  CurrencyInfo get selectedCurrency {
    return supportedCurrencies.firstWhere(
      (c) => c.code == _selectedCurrencyCode,
      orElse: () => supportedCurrencies.first,
    );
  }

  String get currencySymbol => selectedCurrency.symbol;
  String get currencyCode => selectedCurrency.code;

  /// Hive settings kutusu açıldıktan sonra çağrılmalı
  Future<void> init() async {
    _settingsBox = Hive.box('settings');
    _selectedCurrencyCode = _settingsBox.get(_settingsKey, defaultValue: 'TRY') as String;
    if (!supportedCurrencies.any((c) => c.code == _selectedCurrencyCode)) {
      _selectedCurrencyCode = 'TRY';
    }
    notifyListeners();
  }

  Future<void> setCurrency(String code) async {
    if (!supportedCurrencies.any((c) => c.code == code)) return;
    _selectedCurrencyCode = code;
    await _settingsBox.put(_settingsKey, code);
    notifyListeners();
  }

  /// Tutarı seçili para birimi sembolü ile formatlar (örn: "₺1.234,56" veya "$1,234.56")
  String format(double amount) {
    final sym = selectedCurrency.symbol;
    final formatted = amount.toStringAsFixed(2).replaceAll('.', ',');
    return '$sym$formatted';
  }

  /// Sadece sembol döndürür (label'lar için kullanılabilir)
  String get symbol => selectedCurrency.symbol;
}
