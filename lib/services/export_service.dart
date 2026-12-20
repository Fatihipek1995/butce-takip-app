import 'dart:io';
import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/models.dart';

class ExportService {
  /// Tüm işlemleri UTF-8 BOM'lu CSV olarak oluşturur (Excel Türkçe uyumlu) ve paylaşır
  static Future<void> exportToCSV(
    List<Islem> transactions, {
    Map<String, String> accountNames = const {},
  }) async {
    try {
      final csvString = buildCsvString(
        transactions,
        accountNames: accountNames,
      );

      final directory = await getTemporaryDirectory();
      final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      final file = File('${directory.path}/cuzdan_verileri_$stamp.csv');

      // Excel'de Türkçe karakterlerin düzgün açılması için UTF-8 BOM ekle
      await file.writeAsString('\uFEFF$csvString');

      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'Cüzdan İşlem Geçmişi',
        subject: 'Cüzdan Verileri ($stamp)',
      );
    } catch (e) {
      throw Exception('Veri dışa aktarma hatası: $e');
    }
  }

  /// Test edilebilir CSV oluşturucu
  static String buildCsvString(
    List<Islem> transactions, {
    Map<String, String> accountNames = const {},
  }) {
    final List<List<dynamic>> csvData = [
      [
        'Tarih',
        'Tip',
        'Kategori',
        'Hesap',
        'Tutar',
        'Para Birimi',
        'Açıklama',
        'Tekrarlayan',
      ],
    ];

    for (final islem in transactions) {
      final accountName = accountNames[islem.accountId] ??
          (islem.accountId.isEmpty ? 'Nakit' : islem.accountId);
      final tipLabel = islem.isTransfer
          ? 'Transfer'
          : (islem.tip == 'gelir' ? 'Gelir' : 'Gider');

      csvData.add([
        DateFormat('yyyy-MM-dd HH:mm').format(islem.tarih),
        tipLabel,
        islem.kategori,
        accountName,
        islem.tutar.toStringAsFixed(2),
        islem.currencyCode,
        islem.aciklama ?? '',
        islem.isRecurring ? 'Evet' : 'Hayır',
      ]);
    }

    return const ListToCsvConverter().convert(csvData);
  }
}
