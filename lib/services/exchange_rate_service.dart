import 'package:flutter/material.dart';

import 'currency_service.dart';

/// TCMB kurlarına göre TRY, USD, EUR arasında dönüşüm yapar.
/// Kurlar Settings'te TCMB kartı yüklendiğinde veya uygulama açılışında güncellenir.
class ExchangeRateService extends ChangeNotifier {
  static final ExchangeRateService _instance = ExchangeRateService._internal();
  factory ExchangeRateService() => _instance;
  ExchangeRateService._internal();

  /// 1 USD = [usdToTry] TRY (TCMB ForexSelling)
  double? _usdToTry;
  /// 1 EUR = [eurToTry] TRY (TCMB ForexSelling)
  double? _eurToTry;

  double? get usdToTry => _usdToTry;
  double? get eurToTry => _eurToTry;
  bool get hasRates => _usdToTry != null && _usdToTry! > 0 && _eurToTry != null && _eurToTry! > 0;

  void updateRates({double? usdForexSelling, double? eurForexSelling}) {
    if (usdForexSelling != null && usdForexSelling > 0) _usdToTry = usdForexSelling;
    if (eurForexSelling != null && eurForexSelling > 0) _eurToTry = eurForexSelling;
    notifyListeners();
  }

  /// [fromCode] ve [toCode]: 'TRY', 'USD', 'EUR'. Kur yoksa veya aynı birimse [amount] döner.
  double convert(double amount, String fromCode, String toCode) {
    if (fromCode == toCode) return amount;
    if (!hasRates) return amount; // Kur yüklenmemişse dönüşüm yapma

    final from = fromCode.toUpperCase();
    final to = toCode.toUpperCase();

    // Önce TRY'ye çevir
    double amountInTry = amount;
    if (from == 'USD') {
      amountInTry = amount * _usdToTry!;
    } else if (from == 'EUR') {
      amountInTry = amount * _eurToTry!;
    }
    // from == 'TRY' -> zaten amountInTry

    // TRY'den hedefe çevir
    if (to == 'TRY') return amountInTry;
    if (to == 'USD') return amountInTry / _usdToTry!;
    if (to == 'EUR') return amountInTry / _eurToTry!;

    return amount;
  }

  /// Sadece TRY, USD, EUR için dönüşüm destekleniyor. Diğer kodlar için false.
  static bool isConvertible(String code) {
    final c = code.toUpperCase();
    return c == 'TRY' || c == 'USD' || c == 'EUR';
  }

  /// Tutarı işlem para biriminden ekranda seçili para birimine çevirir.
  /// Seçili para birimi TRY/USD/EUR değilse TRY kabul edilir.
  double toDisplayCurrency(double amount, String fromCurrencyCode) {
    final displayCode = CurrencyManager().currencyCode.toUpperCase();
    final toCode = isConvertible(displayCode) ? displayCode : 'TRY';
    return convert(amount, fromCurrencyCode.toUpperCase(), toCode);
  }
}
