import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Fiş/fotoğraf dosyalarını geçici önbellekten uygulamanın kalıcı klasörüne taşır.
class ReceiptStorageService {
  static Future<String> persistReceiptImage(String sourcePath) async {
    try {
      final sourceFile = File(sourcePath);
      if (!await sourceFile.exists()) return sourcePath;

      final appDir = await getApplicationDocumentsDirectory();
      final receiptsDir = Directory('${appDir.path}${Platform.pathSeparator}receipts');
      if (!await receiptsDir.exists()) {
        await receiptsDir.create(recursive: true);
      }

      // Zaten kalıcı klasördeyse tekrar kopyalama
      if (sourcePath.startsWith(receiptsDir.path)) {
        return sourcePath;
      }

      final dotIndex = sourcePath.lastIndexOf('.');
      final ext = (dotIndex != -1 && sourcePath.length - dotIndex <= 6)
          ? sourcePath.substring(dotIndex)
          : '.jpg';
      final fileName = 'receipt_${DateTime.now().millisecondsSinceEpoch}$ext';
      final targetPath = '${receiptsDir.path}${Platform.pathSeparator}$fileName';

      final copied = await sourceFile.copy(targetPath);
      return copied.path;
    } catch (e) {
      debugPrint('Fiş kalıcı kaydetme hatası: $e');
      return sourcePath;
    }
  }
}
