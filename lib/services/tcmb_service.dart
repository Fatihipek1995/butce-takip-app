import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

/// Result of fetching TCMB exchange rates.
class TCMBRatesResult {
  final double? usdForexSelling;
  final double? eurForexSelling;
  final String? dateText;
  final String? errorMessage;

  const TCMBRatesResult({
    this.usdForexSelling,
    this.eurForexSelling,
    this.dateText,
    this.errorMessage,
  });

  bool get isSuccess => errorMessage == null && (usdForexSelling != null || eurForexSelling != null);
}

/// Fetches official TCMB (Central Bank of Turkey) daily exchange rates from the public XML feed.
/// Endpoint: https://www.tcmb.gov.tr/kurlar/today.xml
Future<TCMBRatesResult> fetchTCMBRates() async {
  const url = 'https://www.tcmb.gov.tr/kurlar/today.xml';

  try {
    final response = await http
        .get(Uri.parse(url))
        .timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) {
      return TCMBRatesResult(
        errorMessage: 'Sunucu hatası (${response.statusCode})',
      );
    }

    // TCMB may return UTF-8 or ISO-8859-9. Try UTF-8 first, then fallback to Latin-9.
    String body;
    try {
      body = utf8.decode(response.bodyBytes);
    } catch (_) {
      body = String.fromCharCodes(
        response.bodyBytes.map((b) => b < 128 ? b : latin9ToUtf8(b)),
      );
    }
    return _parseTCMBXml(body);
  } on http.ClientException catch (_) {
    return const TCMBRatesResult(errorMessage: 'Bağlantı yok');
  } on Exception catch (e) {
    return TCMBRatesResult(
      errorMessage: e.toString().contains('SocketException') || e.toString().contains('Connection')
          ? 'Bağlantı yok'
          : 'Yüklenemedi',
    );
  }
}

int latin9ToUtf8(int code) {
  // Latin-9 (ISO-8859-15) to Unicode for common Turkish chars
  if (code >= 0 && code <= 0x7F) return code;
  const Map<int, int> latin9 = {
    0xA0: 0x00A0, 0xA4: 0x20AC, 0xA6: 0x0160, 0xA8: 0x0161,
    0xB4: 0x017D, 0xB8: 0x017E, 0xBC: 0x0152, 0xBD: 0x0153,
    0xBE: 0x0178, 0xC0: 0x00C0, 0xC1: 0x00C1, 0xC2: 0x00C2,
    0xC3: 0x00C3, 0xC4: 0x00C4, 0xC5: 0x00C5, 0xC6: 0x00C6,
    0xC7: 0x00C7, 0xC8: 0x00C8, 0xC9: 0x00C9, 0xCA: 0x00CA,
    0xCB: 0x00CB, 0xCC: 0x00CC, 0xCD: 0x00CD, 0xCE: 0x00CE,
    0xCF: 0x00CF, 0xD0: 0x011E, 0xD1: 0x00D1, 0xD2: 0x00D2,
    0xD3: 0x00D3, 0xD4: 0x00D4, 0xD5: 0x00D5, 0xD6: 0x00D6,
    0xD7: 0x00D7, 0xD8: 0x00D8, 0xD9: 0x00D9, 0xDA: 0x00DA,
    0xDB: 0x00DB, 0xDC: 0x00DC, 0xDD: 0x0130, 0xDE: 0x015E,
    0xDF: 0x00DF, 0xE0: 0x00E0, 0xE1: 0x00E1, 0xE2: 0x00E2,
    0xE3: 0x00E3, 0xE4: 0x00E4, 0xE5: 0x00E5, 0xE6: 0x00E6,
    0xE7: 0x00E7, 0xE8: 0x00E8, 0xE9: 0x00E9, 0xEA: 0x00EA,
    0xEB: 0x00EB, 0xEC: 0x00EC, 0xED: 0x00ED, 0xEE: 0x00EE,
    0xEF: 0x00EF, 0xF0: 0x011F, 0xF1: 0x00F1, 0xF2: 0x00F2,
    0xF3: 0x00F3, 0xF4: 0x00F4, 0xF5: 0x00F5, 0xF6: 0x00F6,
    0xF7: 0x00F7, 0xF8: 0x00F8, 0xF9: 0x00F9, 0xFA: 0x00FA,
    0xFB: 0x00FB, 0xFC: 0x00FC, 0xFD: 0x0131, 0xFE: 0x015F,
    0xFF: 0x00FF,
  };
  return latin9[code] ?? code;
}

/// Parses TCMB XML string. Expects root Tarih_Date and Currency elements with Kod="USD" / "EUR".
TCMBRatesResult _parseTCMBXml(String xmlString) {
  try {
    final document = XmlDocument.parse(xmlString);
    final root = document.rootElement;

    // Tarih_Date has Tarih="DD.MM.YYYY"
    String? dateText = root.getAttribute('Tarih');

    double? usd;
    double? eur;

    for (final element in root.findElements('Currency')) {
      // TCMB uses "Kod" (e.g. "USD", "EUR"); support "CurrencyCode" if present
      final code = element.getAttribute('Kod') ?? element.getAttribute('CurrencyCode');
      if (code == null) continue;

      if (code == 'USD') {
        usd = _parseForexSelling(element);
      } else if (code == 'EUR') {
        eur = _parseForexSelling(element);
      }
    }

    if (usd == null && eur == null) {
      return TCMBRatesResult(
        errorMessage: 'Kur bilgisi bulunamadı',
        dateText: dateText,
      );
    }

    return TCMBRatesResult(
      usdForexSelling: usd,
      eurForexSelling: eur,
      dateText: dateText,
    );
  } on XmlException catch (_) {
    return const TCMBRatesResult(errorMessage: 'Veri ayrıştırılamadı');
  } catch (_) {
    return const TCMBRatesResult(errorMessage: 'Beklenmeyen hata');
  }
}

double? _parseForexSelling(XmlElement currencyElement) {
  final forexSelling = currencyElement.findElements('ForexSelling').firstOrNull;
  if (forexSelling == null) return null;
  final text = forexSelling.innerText.trim().replaceAll(',', '.');
  return double.tryParse(text);
}

// Simple UTF-8 decoder fallback for Dart (avoid importing dart:convert if we want to keep minimal)
class Utf8Decoder {
  final String replacementCharacter;
  const Utf8Decoder({this.replacementCharacter = '?'});
  String convert(List<int> bytes) {
    return String.fromCharCodes(bytes);
  }
}