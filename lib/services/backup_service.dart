import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'defaults_service.dart';

/// Tam JSON yedekleme ve geri yükleme servisi (ekstra izin gerektirmez)
class BackupService {
  static const int currentBackupVersion = 2;

  /// Tüm uygulama verilerini tek bir JSON string haline getirir
  static Future<String> buildBackupJson() async {
    final prefs = await SharedPreferences.getInstance();
    final rawTx = prefs.getString('islemler');
    final List<dynamic> transactions =
        (rawTx != null && rawTx.isNotEmpty) ? (json.decode(rawTx) as List<dynamic>) : [];

    final payload = <String, dynamic>{
      'app': 'cuzdan',
      'version': currentBackupVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'transactions': transactions,
      'accounts': _exportHiveBox('accounts'),
      'categories': _exportHiveBox('categories'),
      'debts': _exportHiveBox('debts'),
      'savings': _exportHiveBox('savings'),
      'investments': _exportHiveBox('investments'),
      'budgets': _exportHiveMap('budgets'),
      'settings': {
        'selectedCurrencyCode': Hive.box('settings').get('selectedCurrencyCode', defaultValue: 'TRY'),
        'budget_start_day': Hive.box('settings').get('budget_start_day', defaultValue: 1),
      },
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static List<dynamic> _exportHiveBox(String boxName) {
    if (!Hive.isBoxOpen(boxName)) return const [];
    return Hive.box(boxName).values.map(_normalizeValue).toList();
  }

  static Map<String, dynamic> _exportHiveMap(String boxName) {
    if (!Hive.isBoxOpen(boxName)) return const {};
    final box = Hive.box(boxName);
    final result = <String, dynamic>{};
    for (final key in box.keys) {
      result[key.toString()] = _normalizeValue(box.get(key));
    }
    return result;
  }

  static dynamic _normalizeValue(dynamic v) {
    if (v is Map) {
      return v.map((k, val) => MapEntry(k.toString(), _normalizeValue(val)));
    }
    if (v is List) {
      return v.map(_normalizeValue).toList();
    }
    return v;
  }

  /// JSON yedeğini dosya olarak oluşturup Android/iOS paylaşım menüsüyle paylaşır
  /// (Kullanıcı buradan tek tıkla Google Drive'a, Dosyalara veya e-postaya kaydedebilir)
  static Future<void> shareBackupFile() async {
    final jsonString = await buildBackupJson();
    final dir = await getTemporaryDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final file = File('${dir.path}/cuzdan_yedek_$stamp.json');
    await file.writeAsString(jsonString);

    await Share.shareXFiles(
      [XFile(file.path)],
      text: 'Cüzdan Tam Yedek ($stamp)',
      subject: 'Cüzdan Yedek Dosyası',
    );
  }

  /// JSON yedeğini panoya kopyalar
  static Future<void> copyBackupToClipboard() async {
    final jsonString = await buildBackupJson();
    await Clipboard.setData(ClipboardData(text: jsonString));
  }

  /// JSON yedeğini doğrular ve veritabanına güvenle geri yükler
  static Future<({int transactionCount, int accountCount})> restoreFromJsonString(
    String rawJson,
  ) async {
    final decoded = json.decode(rawJson.trim());
    if (decoded is! Map<String, dynamic> || decoded['app'] != 'cuzdan') {
      throw const FormatException('Geçerli bir Cüzdan yedek dosyası değil.');
    }

    final transactions = decoded['transactions'];
    if (transactions is! List) {
      throw const FormatException('Yedek dosyasında işlem verisi bulunamadı.');
    }

    // 1. İşlemler
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('islemler', json.encode(transactions));

    // 2. Hive kutuları
    await _restoreIdBox('accounts', decoded['accounts']);
    await _restoreIdBox('categories', decoded['categories']);
    await _restoreIdBox('debts', decoded['debts']);
    await _restoreIdBox('savings', decoded['savings']);
    await _restoreIdBox('investments', decoded['investments']);

    if (Hive.isBoxOpen('budgets')) {
      final budgetsBox = Hive.box('budgets');
      await budgetsBox.clear();
      final budgets = decoded['budgets'];
      if (budgets is Map) {
        for (final entry in budgets.entries) {
          if (entry.value is num) {
            await budgetsBox.put(entry.key.toString(), (entry.value as num).toDouble());
          }
        }
      }
    }

    final settings = decoded['settings'];
    if (settings is Map && Hive.isBoxOpen('settings')) {
      final settingsBox = Hive.box('settings');
      if (settings['selectedCurrencyCode'] is String) {
        await settingsBox.put('selectedCurrencyCode', settings['selectedCurrencyCode']);
      }
      if (settings['budget_start_day'] is int) {
        await settingsBox.put(
          'budget_start_day',
          (settings['budget_start_day'] as int).clamp(1, 28),
        );
      }
    }

    // Boş kalma ihtimaline karşı varsayılanları garanti altına al
    await DefaultsService.ensureDefaultAccounts(Hive.box('accounts'));
    await DefaultsService.ensureDefaultCategories(Hive.box('categories'));

    return (
      transactionCount: transactions.length,
      accountCount: Hive.box('accounts').length,
    );
  }

  static Future<void> _restoreIdBox(String boxName, dynamic listData) async {
    if (!Hive.isBoxOpen(boxName)) return;
    final box = Hive.box(boxName);
    await box.clear();
    if (listData is List) {
      for (var i = 0; i < listData.length; i++) {
        final item = listData[i];
        if (item is Map) {
          final map = Map<String, dynamic>.from(item);
          final key = (map['id'] as String?) ?? 'item_$i';
          await box.put(key, map);
        }
      }
    }
  }
}
