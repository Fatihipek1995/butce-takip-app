import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/models.dart';
import '../services/currency_service.dart';
import '../services/exchange_rate_service.dart';
import '../theme/app_theme.dart';

/// Abonelikler, Sabit Giderler ve Aktif Taksit Planları Merkezi
class SubscriptionsPage extends StatelessWidget {
  final List<Islem> transactions;
  final Map<String, String> accountNames;
  final Future<void> Function(Islem subscription) onStopRecurring;

  const SubscriptionsPage({
    super.key,
    required this.transactions,
    required this.accountNames,
    required this.onStopRecurring,
  });

  int _daysUntilNextOccurrence(int dayOfMonth) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final daysInThis = DateTime(now.year, now.month + 1, 0).day;
    var next = DateTime(now.year, now.month, dayOfMonth.clamp(1, daysInThis));
    if (next.isBefore(today)) {
      final daysInNext = DateTime(now.year, now.month + 2, 0).day;
      next = DateTime(now.year, now.month + 1, dayOfMonth.clamp(1, daysInNext));
    }
    return next.difference(today).inDays;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rates = ExchangeRateService();
    final currency = CurrencyManager();

    final subscriptions = transactions
        .where((t) => t.isRecurring && t.tip == 'gider')
        .toList()
      ..sort((a, b) =>
          _daysUntilNextOccurrence(a.tarih.day).compareTo(_daysUntilNextOccurrence(b.tarih.day)));

    final monthlyFixed = subscriptions.fold(
      0.0,
      (s, t) => s + rates.toDisplayCurrency(t.tutar, t.currencyCode),
    );
    final yearlyFixed = monthlyFixed * 12;

    // Gelecek taksit gruplarını topla
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final Map<String, List<Islem>> installmentGroups = {};
    for (final t in transactions) {
      if (t.installmentGroupId != null && !t.tarih.isBefore(startOfToday)) {
        installmentGroups.putIfAbsent(t.installmentGroupId!, () => []).add(t);
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Abonelik & Taksitler')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Aylık Sabit Gider', style: theme.textTheme.bodySmall),
                      const SizedBox(height: 4),
                      Text(
                        currency.format(monthlyFixed),
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontFeatures: kTabularFigures,
                          color: FinansAppColors.expenseRed,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(width: 1, height: 42, color: theme.dividerColor),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Yıllık Toplam', style: theme.textTheme.bodySmall),
                      const SizedBox(height: 4),
                      Text(
                        currency.format(yearlyFixed),
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontFeatures: kTabularFigures,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Düzenli Abonelikler (${subscriptions.length})',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          if (subscriptions.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: theme.dividerColor),
              ),
              child: Text(
                'Henüz düzenli abonelik yok. Yeni gider eklerken "Her ay tekrarla" seçeneğini açarak aboneliklerinizi buraya ekleyebilirsiniz.',
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            )
          else
            ...subscriptions.map((sub) {
              final daysLeft = _daysUntilNextOccurrence(sub.tarih.day);
              final title = (sub.aciklama != null && sub.aciklama!.isNotEmpty)
                  ? sub.aciklama!
                  : sub.kategori;
              final accName = accountNames[sub.accountId] ?? 'Nakit';

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: FinansAppColors.pastelForCategory(sub.kategori),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      sub.iconData,
                      color: FinansAppColors.foregroundForCategory(sub.kategori),
                    ),
                  ),
                  title: Text(
                    title,
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    'Her ayın ${sub.tarih.day}. günü · $accName · ${daysLeft == 0 ? 'Bugün' : '$daysLeft gün kaldı'}',
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        currency.formatWithCode(sub.tutar, sub.currencyCode),
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontFeatures: kTabularFigures,
                          color: FinansAppColors.expenseRed,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Tekrarı Durdur',
                        icon: const Icon(Icons.pause_circle_outline_rounded),
                        onPressed: () async {
                          await onStopRecurring(sub);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('$title tekrarı durduruldu')),
                            );
                            Navigator.pop(context);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              );
            }),
          if (installmentGroups.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(
              'Aktif Taksit Planları (${installmentGroups.length})',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            ...installmentGroups.entries.map((entry) {
              final list = entry.value..sort((a, b) => a.tarih.compareTo(b.tarih));
              final first = list.first;
              final remainingAmount = list.fold(
                0.0,
                (s, t) => s + rates.toDisplayCurrency(t.tutar, t.currencyCode),
              );
              final totalCount = first.installmentTotal ?? list.length;

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.credit_card_rounded, color: theme.colorScheme.primary),
                  ),
                  title: Text(
                    first.kategori,
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    'Kalan ${list.length}/$totalCount taksit · Son: ${DateFormat('MMM yyyy', 'tr_TR').format(list.last.tarih)}',
                    style: theme.textTheme.bodySmall,
                  ),
                  trailing: Text(
                    currency.format(remainingAmount),
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontFeatures: kTabularFigures,
                      color: FinansAppColors.expenseRed,
                    ),
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}
