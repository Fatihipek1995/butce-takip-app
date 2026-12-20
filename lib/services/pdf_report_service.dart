import 'dart:io';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models/models.dart';
import 'currency_service.dart';
import 'exchange_rate_service.dart';

/// Aylık Türkçe PDF bütçe raporu oluşturucu (tamamen saf Dart, sıfır ekstra izin)
class PdfReportService {
  static Future<void> exportMonthlyReport({
    required String periodTitle,
    required List<Islem> transactions,
    required Map<String, String> accountNames,
  }) async {
    final regularData = await rootBundle.load('assets/fonts/Roboto-Regular.ttf');
    final boldData = await rootBundle.load('assets/fonts/Roboto-Bold.ttf');
    final ttfRegular = pw.Font.ttf(regularData);
    final ttfBold = pw.Font.ttf(boldData);

    final bytes = await buildMonthlyReportBytes(
      periodTitle: periodTitle,
      transactions: transactions,
      accountNames: accountNames,
      regularFont: ttfRegular,
      boldFont: ttfBold,
    );

    final dir = await getTemporaryDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final file = File('${dir.path}/cuzdan_rapor_$stamp.pdf');
    await file.writeAsBytes(bytes);

    await Share.shareXFiles(
      [XFile(file.path)],
      text: 'Cüzdan Aylık Finansal Rapor ($periodTitle)',
      subject: 'Cüzdan Rapor - $periodTitle',
    );
  }

  static Future<Uint8List> buildMonthlyReportBytes({
    required String periodTitle,
    required List<Islem> transactions,
    required Map<String, String> accountNames,
    pw.Font? regularFont,
    pw.Font? boldFont,
  }) async {
    final rates = ExchangeRateService();
    final currency = CurrencyManager();

    final nonTransfers = transactions.where((t) => !t.isTransfer).toList();
    final totalIncome = nonTransfers
        .where((t) => t.tip == 'gelir')
        .fold(0.0, (s, t) => s + rates.toDisplayCurrency(t.tutar, t.currencyCode));
    final totalExpense = nonTransfers
        .where((t) => t.tip == 'gider')
        .fold(0.0, (s, t) => s + rates.toDisplayCurrency(t.tutar, t.currencyCode));
    final net = totalIncome - totalExpense;

    final Map<String, double> byCategory = {};
    for (final t in nonTransfers.where((t) => t.tip == 'gider')) {
      byCategory[t.kategori] =
          (byCategory[t.kategori] ?? 0.0) + rates.toDisplayCurrency(t.tutar, t.currencyCode);
    }
    final sortedCategories = byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final sortedTx = List<Islem>.from(transactions)
      ..sort((a, b) => b.tarih.compareTo(a.tarih));

    final doc = pw.Document(
      theme: (regularFont != null && boldFont != null)
          ? pw.ThemeData.withFont(base: regularFont, bold: boldFont)
          : null,
    );

    final primary = PdfColor.fromInt(0xFF1E88E5);
    final green = PdfColor.fromInt(0xFF10B981);
    final red = PdfColor.fromInt(0xFFEF4444);
    final lightBg = PdfColor.fromInt(0xFFF6F8FB);
    final border = PdfColor.fromInt(0xFFE2E8F0);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (ctx) => [
          pw.Container(
            padding: const pw.EdgeInsets.all(18),
            decoration: pw.BoxDecoration(
              color: primary,
              borderRadius: pw.BorderRadius.circular(12),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Cüzdan — Aylık Bütçe Raporu',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'Dönem: $periodTitle',
                      style: const pw.TextStyle(color: PdfColors.white, fontSize: 12),
                    ),
                  ],
                ),
                pw.Text(
                  DateFormat('dd.MM.yyyy').format(DateTime.now()),
                  style: const pw.TextStyle(color: PdfColors.white, fontSize: 11),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          pw.Row(
            children: [
              pw.Expanded(
                child: _pdfMetricBox(
                  'Toplam Gelir',
                  currency.format(totalIncome, respectPrivacy: false),
                  green,
                  lightBg,
                  border,
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: _pdfMetricBox(
                  'Toplam Gider',
                  currency.format(totalExpense, respectPrivacy: false),
                  red,
                  lightBg,
                  border,
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: _pdfMetricBox(
                  'Net Akış',
                  currency.format(net, respectPrivacy: false),
                  net >= 0 ? green : red,
                  lightBg,
                  border,
                ),
              ),
            ],
          ),
          if (sortedCategories.isNotEmpty) ...[
            pw.SizedBox(height: 20),
            pw.Text(
              'Kategori Bazlı Gider Dağılımı',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(color: border, width: 0.7),
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
              headerDecoration: pw.BoxDecoration(color: lightBg),
              cellStyle: const pw.TextStyle(fontSize: 10),
              headers: ['Kategori', 'Tutar', 'Pay (%)'],
              data: sortedCategories.map((e) {
                final pct = totalExpense > 0 ? (e.value / totalExpense * 100) : 0.0;
                return [
                  e.key,
                  currency.format(e.value, respectPrivacy: false),
                  '%${pct.toStringAsFixed(1)}',
                ];
              }).toList(),
            ),
          ],
          pw.SizedBox(height: 20),
          pw.Text(
            'İşlem Listesi (${sortedTx.length} kayıt)',
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          if (sortedTx.isEmpty)
            pw.Text('Bu dönemde kayıtlı işlem bulunmamaktadır.')
          else
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(color: border, width: 0.6),
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
              headerDecoration: pw.BoxDecoration(color: lightBg),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headers: ['Tarih', 'Tip', 'Kategori', 'Hesap', 'Açıklama', 'Tutar'],
              data: sortedTx.map((t) {
                final acc = accountNames[t.accountId] ?? 'Nakit';
                final tip = t.isTransfer
                    ? 'Transfer'
                    : (t.tip == 'gelir' ? 'Gelir' : 'Gider');
                final amt = currency.formatWithCode(
                  t.tutar,
                  t.currencyCode,
                  respectPrivacy: false,
                );
                return [
                  DateFormat('dd.MM.yy').format(t.tarih),
                  tip,
                  t.kategori,
                  acc,
                  t.aciklama ?? '',
                  '${t.tip == 'gelir' ? '+' : '-'}$amt',
                ];
              }).toList(),
            ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _pdfMetricBox(
    String label,
    String value,
    PdfColor color,
    PdfColor bg,
    PdfColor border,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: bg,
        borderRadius: pw.BorderRadius.circular(8),
        border: pw.Border.all(color: border),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(label, style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
          pw.SizedBox(height: 4),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
