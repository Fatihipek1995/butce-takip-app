import 'dart:io';
import 'package:csv/csv.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:intl/intl.dart';
import '../main.dart';

class ExportService {
  /// Export all transactions to CSV and share the file
  static Future<void> exportToCSV(List<Islem> transactions) async {
    try {
      // Create CSV data
      final List<List<dynamic>> csvData = [];
      
      // Add headers
      csvData.add(['Tarih', 'Başlık', 'Kategori', 'Tutar', 'Tip', 'Açıklama', 'Tekrarlayan']);
      
      // Add transaction rows
      for (var islem in transactions) {
        csvData.add([
          DateFormat('yyyy-MM-dd HH:mm').format(islem.tarih),
          islem.kategori, // Using category as title
          islem.kategori,
          islem.tutar.toStringAsFixed(2),
          islem.tip == 'gelir' ? 'Gelir' : 'Gider',
          islem.aciklama ?? '',
          islem.isRecurring ? 'Evet' : 'Hayır',
        ]);
      }
      
      // Convert to CSV string
      final csvString = const ListToCsvConverter().convert(csvData);
      
      // Get temporary directory
      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/cuzdan_verileri.csv');
      
      // Write CSV to file
      await file.writeAsString(csvString);
      
      // Share the file
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'Cüzdan Verileri',
        subject: 'Cüzdan İşlem Geçmişi',
      );
    } catch (e) {
      throw Exception('Veri dışa aktarma hatası: $e');
    }
  }
}
