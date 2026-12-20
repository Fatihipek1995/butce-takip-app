import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'currency_service.dart';

/// TCMB kurlarına göre TRY, USD, EUR arasında dönüşüm yapar.
/// Son başarılı kurlar Hive 'settings' kutusunda önbelleğe alınır, böylece çevrimdışı
/// açılışta da tutarlı dönüşüm yapılabilir.
class ExchangeRateService extends ChangeNotifier {
  static final ExchangeRateService _instance = ExchangeRateService._internal();
  factory ExchangeRateService() => _instance;
  ExchangeRateService._internal();

  static const String _usdKey = 'cached_usd_to_try';
  static const String _eurKey = 'cached_eur_to_try';
  static const String _dateKey = 'cached_rates_date';

  double? _usdToTry;
  double? _eurToTry;
  String? _dateText;
  bool _isFromCache = false;

  double? get usdToTry => _usdToTry;
  double? get eurToTry => _eurToTry;
  String? get dateText => _dateText;
  bool get isFromCache => _isFromCache;

  bool get hasRates =>
      _usdToTry != null && _usdToTry! > 0 && _eurToTry != null && _eurToTry! > 0;

  /// Hive 'settings' kutusu açıldıktan sonra çağrılır
  void initFromCache() {
    if (!Hive.isBoxOpen('settings')) return;
    final box = Hive.box('settings');
    final usd = (box.get(_usdKey) as num?)?.toDouble();
    final eur = (box.get(_eurKey) as num?)?.toDouble();
    final date = box.get(_dateKey) as String?;

    if (usd != null && usd > 0 && eur != null && eur > 0) {
      _usdToTry = usd;
      _eurToTry = eur;
      _dateText = date;
      _isFromCache = true;
      notifyListeners();
    }
  }

  void updateRates({
    double? usdForexSelling,
    double? eurForexSelling,
    String? dateText,
    bool persist = true,
  }) {
    var changed = false;
    if (usdForexSelling != null && usdForexSelling > 0) {
      _usdToTry = usdForexSelling;
      changed = true;
    }
    if (eurForexSelling != null && eurForexSelling > 0) {
      _eurToTry = eurForexSelling;
      changed = true;
    }
    if (dateText != null && dateText.isNotEmpty) {
      _dateText = dateText;
    }
    if (changed) {
      _isFromCache = false;
      if (persist && Hive.isBoxOpen('settings')) {
        final box = Hive.box('settings');
        if (_usdToTry != null) box.put(_usdKey, _usdToTry);
        if (_eurToTry != null) box.put(_eurKey, _eurToTry);
        if (_dateText != null) box.put(_dateKey, _dateText);
      }
      notifyListeners();
    }
  }

  /// Testler için durumu sıfırlar
  @visibleForTesting
  void resetForTesting() {
    _usdToTry = null;
    _eurToTry = null;
    _dateText = null;
    _isFromCache = false;
  }

  /// [fromCode] ve [toCode]: 'TRY', 'USD', 'EUR'. Kur yoksa veya aynı birimse [amount] döner.
  double convert(double amount, String fromCode, String toCode) {
    final from = fromCode.toUpperCase();
    final to = toCode.toUpperCase();
    if (from == to) return amount;
    if (!hasRates) return amount;

    double amountInTry = amount;
    if (from == 'USD') {
      amountInTry = amount * _usdToTry!;
    } else if (from == 'EUR') {
      amountInTry = amount * _eurToTry!;
    }

    if (to == 'TRY') return amountInTry;
    if (to == 'USD') return amountInTry / _usdToTry!;
    if (to == 'EUR') return amountInTry / _eurToTry!;

    return amount;
  }

  static bool isConvertible(String code) {
    final c = code.toUpperCase();
    return c == 'TRY' || c == 'USD' || c == 'EUR';
  }

  /// Tutarı işlem para biriminden ekranda seçili para birimine çevirir.
  double toDisplayCurrency(double amount, String fromCurrencyCode) {
    final displayCode = CurrencyManager().currencyCode.toUpperCase();
    final toCode = isConvertible(displayCode) ? displayCode : 'TRY';
    return convert(amount, fromCurrencyCode.toUpperCase(), toCode);
  }
}
