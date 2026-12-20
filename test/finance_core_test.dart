import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/models/models.dart';
import 'package:flutter_application_1/services/currency_service.dart';
import 'package:flutter_application_1/services/exchange_rate_service.dart';
import 'package:flutter_application_1/services/export_service.dart';
import 'package:flutter_application_1/services/finance_calculator.dart';
import 'package:flutter_application_1/services/pdf_report_service.dart';
import 'package:flutter_application_1/services/security_service.dart';
import 'package:flutter_application_1/services/tcmb_service.dart';

void main() {
  setUp(() {
    SecurityManager().resetForTesting();
    ExchangeRateService().resetForTesting();
  });

  group('Play Store Geriye Uyumluluk (Legacy JSON)', () {
    test('Islem.fromJson eski sürüm verilerini hatasız okur', () {
      final legacyJson = {
        'kategori': 'Market',
        'tutar': 250,
        'tip': 'gider',
        'tarih': '2025-02-10T14:30:00.000',
        'aciklama': 'Haftalık alışveriş',
        'isRecurring': false,
      };

      final islem = Islem.fromJson(legacyJson);
      expect(islem.kategori, 'Market');
      expect(islem.tutar, 250.0);
      expect(islem.currencyCode, 'TRY');
      expect(islem.accountId, '');
      expect(islem.tags, isEmpty);
      expect(islem.isInstallment, false);
      expect(islem.id, isNotEmpty);
    });

    test('DebtItem.fromJson ve SavingsGoal.fromJson currencyCode olmadan TRY varsayar', () {
      final debt = DebtItem.fromJson({
        'id': 'd1',
        'personName': 'Ahmet',
        'amount': 500,
        'type': 'Lent',
        'dueDate': '2025-05-01T00:00:00.000',
      });
      expect(debt.currencyCode, 'TRY');
      expect(debt.isPaid, false);

      final goal = SavingsGoal.fromJson({
        'id': 'g1',
        'name': 'Tatil',
        'targetAmount': 10000,
        'currentAmount': 2500,
        'deadline': '2026-08-01T00:00:00.000',
      });
      expect(goal.currencyCode, 'TRY');
      expect(goal.isCompleted, false);
    });
  });

  group('Güvenlik, Gizlilik Modu ve PIN', () {
    test('PIN belirleme, doğrulama ve devre dışı bırakma', () async {
      final sec = SecurityManager();
      expect(sec.isPinEnabled, false);
      await sec.setPin('1234');
      expect(sec.isPinEnabled, true);
      expect(sec.verifyPin('1234'), true);
      expect(sec.verifyPin('9999'), false);
      await sec.disablePin();
      expect(sec.isPinEnabled, false);
    });

    test('Gizlilik modu aktifken tutarları maskeler', () async {
      await SecurityManager().setPrivacyMode(true);
      expect(CurrencyManager().format(1500), '₺••••');
      expect(CurrencyManager().format(1500, respectPrivacy: false), contains('1.500'));
    });
  });

  group('ExchangeRateService & TCMB XML', () {
    test('TRY, USD ve EUR arasında doğru dönüşüm yapar', () {
      final svc = ExchangeRateService();
      svc.updateRates(usdForexSelling: 40.0, eurForexSelling: 44.0, persist: false);

      expect(svc.hasRates, true);
      expect(svc.convert(10, 'USD', 'TRY'), closeTo(400.0, 0.001));
      expect(svc.convert(440, 'TRY', 'EUR'), closeTo(10.0, 0.001));
      expect(svc.convert(11, 'USD', 'EUR'), closeTo(10.0, 0.001));
    });

    test('Geçerli TCMB XML içeriğinden USD ve EUR satış kurlarını okur', () {
      const sampleXml = '''
<?xml version="1.0" encoding="UTF-8"?>
<Tarih_Date Tarih="19.12.2026">
  <Currency Kod="USD"><ForexSelling>38.5420</ForexSelling></Currency>
  <Currency Kod="EUR"><ForexSelling>41,2500</ForexSelling></Currency>
</Tarih_Date>
''';
      final result = parseTCMBXml(sampleXml);
      expect(result.isSuccess, true);
      expect(result.usdForexSelling, closeTo(38.542, 0.0001));
      expect(result.eurForexSelling, closeTo(41.25, 0.0001));
    });
  });

  group('Taksit, Maaş Günü Döngüsü, Trend ve Uyarılar', () {
    test('Taksitli harcamayı kuruş hassasiyetiyle böler', () {
      final list = FinanceCalculator.buildInstallmentTransactions(
        kategori: 'Elektronik',
        totalAmount: 1000.0,
        startDate: DateTime(2026, 1, 31),
        installments: 3,
        accountId: 'credit_1',
        currencyCode: 'TRY',
        iconCode: 0xe000,
        aciklama: 'Kulaklık',
        tags: ['teknoloji'],
      );

      expect(list.length, 3);
      final sum = list.fold(0.0, (s, e) => s + e.tutar);
      expect(sum, closeTo(1000.0, 0.001));
      expect(list[1].tarih.month, 2);
      expect(list[1].tarih.day, 28);
      expect(list.first.tags, contains('teknoloji'));
      expect(list.first.installmentIndex, 1);
      expect(list.last.installmentIndex, 3);
    });

    test('Maaş günü bütçe döngüsü (15. gün) doğru aralığı hesaplar', () {
      final range = FinanceCalculator.budgetCycleRange(DateTime(2026, 3), 15);
      expect(range.start, DateTime(2026, 3, 15));
      expect(range.end.year, 2026);
      expect(range.end.month, 4);
      expect(range.end.day, 14);

      expect(FinanceCalculator.isInBudgetCycle(DateTime(2026, 3, 14), DateTime(2026, 3), 15), false);
      expect(FinanceCalculator.isInBudgetCycle(DateTime(2026, 3, 15), DateTime(2026, 3), 15), true);
      expect(FinanceCalculator.isInBudgetCycle(DateTime(2026, 4, 14), DateTime(2026, 3), 15), true);
      expect(FinanceCalculator.currentCycleAnchor(15, now: DateTime(2026, 4, 10)), DateTime(2026, 3));
      expect(FinanceCalculator.currentCycleAnchor(15, now: DateTime(2026, 4, 16)), DateTime(2026, 4));
    });

    test('Atlanan aylardaki tekrarlayan işlemleri üretir ve mükerrer üretmez', () {
      final template = Islem(
        id: 'tpl_kira',
        kategori: 'Kira',
        tutar: 15000,
        tip: 'gider',
        tarih: DateTime(2026, 1, 31, 9, 0),
        isRecurring: true,
        accountId: 'bank_1',
      );

      final generated = FinanceCalculator.generateMissingRecurringTransactions(
        [template],
        now: DateTime(2026, 3, 15),
      );
      expect(generated.length, 2);
      expect(
        FinanceCalculator.generateMissingRecurringTransactions(
          [template, ...generated],
          now: DateTime(2026, 3, 15),
        ),
        isEmpty,
      );
    });

    test('6 aylık trend ve akıllı uyarıları üretir', () {
      final now = DateTime(2026, 6, 15);
      final txns = [
        Islem(
          kategori: 'Market',
          tutar: 950,
          tip: 'gider',
          tarih: DateTime(2026, 6, 10),
          accountId: 'bank_1',
        ),
      ];
      final trend = FinanceCalculator.computeMonthlyTrend(txns, DateTime(2026, 6), 1);
      expect(trend.length, 6);
      expect(trend.last.expense, 950);

      final alerts = FinanceCalculator.generateAlerts(
        transactions: txns,
        accounts: [Account(id: 'c1', name: 'Bonus', type: 'CreditCard', dueDay: 17)],
        debts: [
          DebtItem(
            id: 'd1',
            personName: 'Veli',
            amount: 300,
            type: 'Borrowed',
            dueDate: DateTime(2026, 6, 12),
          ),
        ],
        goals: const [],
        budgetLimitsTry: const {'Market': 1000},
        budgetStartDay: 1,
        now: now,
      );

      expect(alerts.any((a) => a.category == 'debt'), true);
      expect(alerts.any((a) => a.category == 'budget'), true);
      expect(alerts.any((a) => a.category == 'card'), true);
    });
  });

  group('Yatırım Portföyü, CSV ve PDF Raporu', () {
    test('InvestmentAsset canlı TCMB USD kurunu kullanır', () {
      final asset = InvestmentAsset(
        id: 'i1',
        name: 'Dolar',
        assetType: 'USD',
        quantity: 100,
        buyPriceTry: 35.0,
        currentPriceTry: 36.0,
      );
      expect(asset.valueTry(liveUsdTry: 40.0), 4000.0);
      expect(asset.costTry, 3500.0);
    });

    test('CSV ve PDF raporları hatasız üretilir', () async {
      final tx = [
        Islem(
          kategori: 'Market',
          tutar: 125.5,
          tip: 'gider',
          tarih: DateTime(2026, 3, 10, 12, 30),
          aciklama: 'Alisveris',
          accountId: 'bank_1',
          currencyCode: 'TRY',
        ),
      ];
      final csv = ExportService.buildCsvString(
        tx,
        accountNames: const {'bank_1': 'Banka'},
      );
      expect(csv, contains('Para Birimi'));
      expect(csv, contains('Banka'));

      final pdfBytes = await PdfReportService.buildMonthlyReportBytes(
        periodTitle: 'Mart 2026',
        transactions: tx,
        accountNames: const {'bank_1': 'Banka'},
      );
      expect(pdfBytes.length, greaterThan(500));
      expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');
    });
  });
}
