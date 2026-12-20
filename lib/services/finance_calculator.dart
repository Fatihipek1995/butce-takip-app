import '../models/models.dart';
import 'currency_service.dart';
import 'exchange_rate_service.dart';

class MonthlyTrendPoint {
  final DateTime month;
  final double income;
  final double expense;

  const MonthlyTrendPoint({
    required this.month,
    required this.income,
    required this.expense,
  });
}

class MonthlyInsight {
  final String title;
  final String subtitle;
  final bool isPositive;

  const MonthlyInsight({
    required this.title,
    required this.subtitle,
    this.isPositive = true,
  });
}

/// Saf (test edilebilir) finansal hesaplama, bütçe döngüsü, taksit ve uyarı yardımcıları
class FinanceCalculator {
  /// Maaş gününe göre bütçe döngüsü başlangıç ve bitiş tarihlerini döndürür (dahil).
  /// [startDay] == 1 ise normal takvim ayıdır (örn. 1 Ara - 31 Ara).
  /// [startDay] == 15 ise (15 Ara - 14 Oca).
  static ({DateTime start, DateTime end}) budgetCycleRange(
    DateTime anchorMonth,
    int startDay,
  ) {
    final day = startDay.clamp(1, 28);
    if (day == 1) {
      final start = DateTime(anchorMonth.year, anchorMonth.month, 1);
      final end = DateTime(anchorMonth.year, anchorMonth.month + 1, 0, 23, 59, 59, 999);
      return (start: start, end: end);
    }
    final start = DateTime(anchorMonth.year, anchorMonth.month, day);
    final nextStart = DateTime(anchorMonth.year, anchorMonth.month + 1, day);
    final end = nextStart.subtract(const Duration(milliseconds: 1));
    return (start: start, end: end);
  }

  /// Verilen tarihin seçili bütçe döngüsüne düşüp düşmediğini kontrol eder
  static bool isInBudgetCycle(
    DateTime date,
    DateTime anchorMonth,
    int startDay,
  ) {
    final range = budgetCycleRange(anchorMonth, startDay);
    return !date.isBefore(range.start) && !date.isAfter(range.end);
  }

  /// Bugünün içinde bulunduğu bütçe döngüsünün ana ayını döndürür
  static DateTime currentCycleAnchor(int startDay, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final day = startDay.clamp(1, 28);
    if (day == 1 || current.day >= day) {
      return DateTime(current.year, current.month);
    }
    return DateTime(current.year, current.month - 1);
  }

  /// Taksitli harcamayı N aya böler (kuruş farkını ilk taksite ekler ki toplam tam tutsun)
  static List<Islem> buildInstallmentTransactions({
    required String kategori,
    required double totalAmount,
    required DateTime startDate,
    required int installments,
    required String accountId,
    required String currencyCode,
    required int iconCode,
    String? aciklama,
    String? imagePath,
    List<String> tags = const [],
  }) {
    if (installments <= 1) {
      return [
        Islem(
          id: 'tx_${DateTime.now().microsecondsSinceEpoch}',
          kategori: kategori,
          tutar: totalAmount,
          tip: 'gider',
          tarih: startDate,
          aciklama: aciklama,
          iconCode: iconCode,
          imagePath: imagePath,
          accountId: accountId,
          currencyCode: currencyCode,
          tags: tags,
        ),
      ];
    }

    final groupId = 'inst_${DateTime.now().microsecondsSinceEpoch}';
    final baseInstallment = ((totalAmount / installments) * 100).floor() / 100.0;
    final remainder = double.parse(
      (totalAmount - baseInstallment * installments).toStringAsFixed(2),
    );

    final List<Islem> result = [];
    for (var i = 0; i < installments; i++) {
      final targetMonth = DateTime(startDate.year, startDate.month + i, 1);
      final daysInTarget = DateTime(targetMonth.year, targetMonth.month + 1, 0).day;
      final safeDay = startDate.day.clamp(1, daysInTarget);
      final date = DateTime(
        targetMonth.year,
        targetMonth.month,
        safeDay,
        startDate.hour,
        startDate.minute,
      );
      final partAmount = i == 0
          ? double.parse((baseInstallment + remainder).toStringAsFixed(2))
          : baseInstallment;
      final suffix = '${i + 1}/$installments Taksit';
      final note = (aciklama != null && aciklama.trim().isNotEmpty)
          ? '${aciklama.trim()} ($suffix)'
          : suffix;

      result.add(
        Islem(
          id: '${groupId}_${i + 1}',
          kategori: kategori,
          tutar: partAmount,
          tip: 'gider',
          tarih: date,
          aciklama: note,
          iconCode: iconCode,
          imagePath: i == 0 ? imagePath : null,
          accountId: accountId,
          currencyCode: currencyCode,
          tags: tags,
          installmentGroupId: groupId,
          installmentIndex: i + 1,
          installmentTotal: installments,
        ),
      );
    }
    return result;
  }

  /// Mevcut ay ve atlanan geçmiş aylar için eksik tekrarlayan işlemleri üretir.
  static List<Islem> generateMissingRecurringTransactions(
    List<Islem> existing, {
    DateTime? now,
  }) {
    if (existing.isEmpty) return const [];
    final current = now ?? DateTime.now();
    final currentMonth = DateTime(current.year, current.month);
    final earliestAllowed = DateTime(current.year, current.month - 12);

    final recurringTemplates = existing.where((i) => i.isRecurring).toList();
    final List<Islem> generated = [];

    for (final template in recurringTemplates) {
      var cursor = DateTime(template.tarih.year, template.tarih.month + 1);
      if (cursor.isBefore(earliestAllowed)) {
        cursor = earliestAllowed;
      }

      while (!cursor.isAfter(currentMonth)) {
        final monthYear = cursor.year;
        final monthNum = cursor.month;

        final alreadyExists = existing.any((item) =>
                !item.isRecurring &&
                item.tarih.year == monthYear &&
                item.tarih.month == monthNum &&
                _matchesTemplate(item, template)) ||
            generated.any((item) =>
                item.tarih.year == monthYear &&
                item.tarih.month == monthNum &&
                _matchesTemplate(item, template));

        if (!alreadyExists) {
          final daysInMonth = DateTime(monthYear, monthNum + 1, 0).day;
          final day = template.tarih.day.clamp(1, daysInMonth);
          generated.add(
            Islem(
              id: 'rec_${template.id}_${monthYear}_$monthNum',
              kategori: template.kategori,
              tutar: template.tutar,
              tip: template.tip,
              tarih: DateTime(
                monthYear,
                monthNum,
                day,
                template.tarih.hour,
                template.tarih.minute,
              ),
              aciklama: template.aciklama,
              iconCode: template.iconCode,
              isRecurring: false,
              accountId: template.accountId,
              currencyCode: template.currencyCode,
              recurringSourceId: template.id,
              tags: template.tags,
            ),
          );
        }

        cursor = DateTime(monthYear, monthNum + 1);
      }
    }

    return generated;
  }

  static bool _matchesTemplate(Islem candidate, Islem template) {
    if (candidate.recurringSourceId != null &&
        candidate.recurringSourceId == template.id) {
      return true;
    }
    return candidate.kategori == template.kategori &&
        candidate.tutar == template.tutar &&
        candidate.tip == template.tip &&
        candidate.accountId == template.accountId &&
        candidate.currencyCode == template.currencyCode;
  }

  /// Hesapların güncel TRY bakiyelerini işlemlerden hesaplar (gelecek taksitleri
  /// bugünün mevcut bakiyesine şimdiden dahil etmez, vadesi gelenleri hesaplar).
  static List<Account> calculateAccountBalances(
    List<Account> accounts,
    List<Islem> transactions, {
    ExchangeRateService? rateService,
    DateTime? now,
  }) {
    final rates = rateService ?? ExchangeRateService();
    final cutoff = now ?? DateTime.now();
    final endOfToday = DateTime(cutoff.year, cutoff.month, cutoff.day, 23, 59, 59, 999);
    final fallbackAccountId = accounts.isNotEmpty ? accounts.first.id : 'default_cash';

    final Map<String, double> totals = {
      for (final a in accounts) a.id: 0.0,
    };

    for (final islem in transactions) {
      // Gelecek aylara planlanmış taksitleri şimdiki nakit bakiyeden düşme
      if (islem.isInstallment && islem.tarih.isAfter(endOfToday)) {
        continue;
      }

      final targetId = totals.containsKey(islem.accountId)
          ? islem.accountId
          : (islem.accountId.isEmpty ? fallbackAccountId : null);
      if (targetId == null) continue;

      final amountTry = rates.convert(islem.tutar, islem.currencyCode, 'TRY');
      if (islem.tip == 'gelir') {
        totals[targetId] = (totals[targetId] ?? 0.0) + amountTry;
      } else {
        totals[targetId] = (totals[targetId] ?? 0.0) - amountTry;
      }
    }

    return accounts
        .map((a) => a.copyWith(balance: totals[a.id] ?? 0.0))
        .toList();
  }

  /// Son N ayın (varsayılan 6) gelir ve gider trendini hesaplar
  static List<MonthlyTrendPoint> computeMonthlyTrend(
    List<Islem> transactions,
    DateTime anchorMonth,
    int budgetStartDay, {
    int months = 6,
    ExchangeRateService? rateService,
  }) {
    final rates = rateService ?? ExchangeRateService();
    final List<MonthlyTrendPoint> points = [];

    for (var offset = months - 1; offset >= 0; offset--) {
      final m = DateTime(anchorMonth.year, anchorMonth.month - offset);
      double income = 0;
      double expense = 0;

      for (final t in transactions) {
        if (t.isTransfer) continue;
        if (!isInBudgetCycle(t.tarih, m, budgetStartDay)) continue;
        final amt = rates.toDisplayCurrency(t.tutar, t.currencyCode);
        if (t.tip == 'gelir') {
          income += amt;
        } else {
          expense += amt;
        }
      }
      points.add(MonthlyTrendPoint(month: m, income: income, expense: expense));
    }

    return points;
  }

  /// Seçili dönem için akıllı öngörüler üretir
  static List<MonthlyInsight> generateMonthlyInsights({
    required List<Islem> transactions,
    required DateTime anchorMonth,
    required int budgetStartDay,
    ExchangeRateService? rateService,
  }) {
    final rates = rateService ?? ExchangeRateService();
    final currency = CurrencyManager();
    final prevMonth = DateTime(anchorMonth.year, anchorMonth.month - 1);

    final currExpenses = transactions.where(
      (t) => !t.isTransfer && t.tip == 'gider' && isInBudgetCycle(t.tarih, anchorMonth, budgetStartDay),
    );
    final prevExpenses = transactions.where(
      (t) => !t.isTransfer && t.tip == 'gider' && isInBudgetCycle(t.tarih, prevMonth, budgetStartDay),
    );

    final currTotal = currExpenses.fold(
      0.0,
      (s, t) => s + rates.toDisplayCurrency(t.tutar, t.currencyCode),
    );
    final prevTotal = prevExpenses.fold(
      0.0,
      (s, t) => s + rates.toDisplayCurrency(t.tutar, t.currencyCode),
    );

    final List<MonthlyInsight> insights = [];

    if (currTotal > 0 && prevTotal > 0) {
      final diffPct = ((currTotal - prevTotal) / prevTotal * 100);
      if (diffPct <= -5) {
        insights.add(
          MonthlyInsight(
            title: 'Harcamaların %${diffPct.abs().toStringAsFixed(0)} azaldı',
            subtitle: 'Önceki döneme göre ${currency.format(prevTotal - currTotal)} daha az harcadın.',
            isPositive: true,
          ),
        );
      } else if (diffPct >= 5) {
        insights.add(
          MonthlyInsight(
            title: 'Harcamaların %${diffPct.toStringAsFixed(0)} arttı',
            subtitle: 'Önceki döneme göre ${currency.format(currTotal - prevTotal)} daha fazla gider var.',
            isPositive: false,
          ),
        );
      }
    }

    if (currTotal > 0) {
      final Map<String, double> byCat = {};
      for (final t in currExpenses) {
        byCat[t.kategori] =
            (byCat[t.kategori] ?? 0) + rates.toDisplayCurrency(t.tutar, t.currencyCode);
      }
      if (byCat.isNotEmpty) {
        final top = byCat.entries.reduce((a, b) => a.value >= b.value ? a : b);
        final share = (top.value / currTotal * 100).toStringAsFixed(0);
        insights.add(
          MonthlyInsight(
            title: 'En büyük kalem: ${top.key} (%$share)',
            subtitle: 'Bu kategoride toplam ${currency.format(top.value)} harcama yapıldı.',
            isPositive: true,
          ),
        );
      }
    }

    return insights;
  }

  /// Akıllı Bildirim Merkezi için canlı uyarıları üretir
  static List<AppAlert> generateAlerts({
    required List<Islem> transactions,
    required List<Account> accounts,
    required List<DebtItem> debts,
    required List<SavingsGoal> goals,
    required Map<String, double> budgetLimitsTry,
    required int budgetStartDay,
    DateTime? now,
    ExchangeRateService? rateService,
  }) {
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final rates = rateService ?? ExchangeRateService();
    final currency = CurrencyManager();
    final List<AppAlert> alerts = [];

    // 1. Vadesi geçmiş veya 3 gün içinde vadesi dolacak borç/alacaklar
    for (final debt in debts.where((d) => !d.isPaid)) {
      final due = DateTime(debt.dueDate.year, debt.dueDate.month, debt.dueDate.day);
      final diffDays = due.difference(today).inDays;
      final label = debt.type == 'Lent' ? 'Alacak' : 'Borç';
      final amtText = currency.formatWithCode(debt.amount, debt.currencyCode);

      if (diffDays < 0) {
        alerts.add(
          AppAlert(
            id: 'debt_over_${debt.id}',
            title: '$label vadesi geçti: ${debt.personName}',
            subtitle: '$amtText · ${diffDays.abs()} gün gecikti',
            severity: 'danger',
            category: 'debt',
          ),
        );
      } else if (diffDays <= 3) {
        alerts.add(
          AppAlert(
            id: 'debt_soon_${debt.id}',
            title: '$label vadesi yaklaşıyor: ${debt.personName}',
            subtitle: diffDays == 0 ? '$amtText · Bugün son gün' : '$amtText · $diffDays gün kaldı',
            severity: 'warning',
            category: 'debt',
          ),
        );
      }
    }

    // 2. Bütçe limiti >= %80 veya aşıldı
    final cycleAnchor = currentCycleAnchor(budgetStartDay, now: current);
    final Map<String, double> cycleSpendingTry = {};
    for (final t in transactions) {
      if (t.isTransfer || t.tip != 'gider') continue;
      if (!isInBudgetCycle(t.tarih, cycleAnchor, budgetStartDay)) continue;
      cycleSpendingTry[t.kategori] =
          (cycleSpendingTry[t.kategori] ?? 0) + rates.convert(t.tutar, t.currencyCode, 'TRY');
    }

    budgetLimitsTry.forEach((kategori, limitTry) {
      if (limitTry <= 0) return;
      final spentTry = cycleSpendingTry[kategori] ?? 0.0;
      final ratio = spentTry / limitTry;
      if (ratio >= 1.0) {
        alerts.add(
          AppAlert(
            id: 'budget_over_$kategori',
            title: '$kategori bütçe limiti aşıldı',
            subtitle: 'Limitin %${(ratio * 100).toStringAsFixed(0)} kadarı harcandı',
            severity: 'danger',
            category: 'budget',
          ),
        );
      } else if (ratio >= 0.8) {
        alerts.add(
          AppAlert(
            id: 'budget_warn_$kategori',
            title: '$kategori bütçe limitine yaklaşıldı',
            subtitle: 'Aylık limitin %${(ratio * 100).toStringAsFixed(0)} kadarı kullanıldı',
            severity: 'warning',
            category: 'budget',
          ),
        );
      }
    });

    // 3. Yaklaşan kredi kartı son ödeme günleri (3 gün içinde)
    for (final acc in accounts.where((a) => a.type == 'CreditCard' && a.dueDay != null)) {
      final daysUntil = _daysUntilDayOfMonth(acc.dueDay!, today);
      if (daysUntil <= 3) {
        alerts.add(
          AppAlert(
            id: 'card_due_${acc.id}',
            title: '${acc.name} son ödeme günü yaklaşıyor',
            subtitle: daysUntil == 0
                ? 'Bugün son ödeme günü (Ayın ${acc.dueDay}. günü)'
                : '$daysUntil gün kaldı (Ayın ${acc.dueDay}. günü)',
            severity: daysUntil == 0 ? 'danger' : 'warning',
            category: 'card',
          ),
        );
      }
    }

    // 4. Yaklaşan abonelik / tekrarlayan ödemeler (3 gün içinde)
    for (final sub in transactions.where((t) => t.isRecurring && t.tip == 'gider')) {
      final daysUntil = _daysUntilDayOfMonth(sub.tarih.day.clamp(1, 28), today);
      if (daysUntil <= 3) {
        alerts.add(
          AppAlert(
            id: 'sub_${sub.id}',
            title: 'Yaklaşan düzenli ödeme: ${sub.aciklama?.isNotEmpty == true ? sub.aciklama : sub.kategori}',
            subtitle:
                '${currency.formatWithCode(sub.tutar, sub.currencyCode)} · ${daysUntil == 0 ? 'Bugün' : '$daysUntil gün kaldı'}',
            severity: 'info',
            category: 'subscription',
          ),
        );
      }
    }

    // 5. Geciken birikim hedefleri
    for (final goal in goals) {
      if (isSavingsBehindSchedule(goal, now: current)) {
        alerts.add(
          AppAlert(
            id: 'goal_${goal.id}',
            title: 'Birikim hedef tarihi geçti: ${goal.name}',
            subtitle:
                'Kalan: ${currency.formatWithCode(goal.targetAmount - goal.currentAmount, goal.currencyCode)}',
            severity: 'warning',
            category: 'savings',
          ),
        );
      }
    }

    return alerts;
  }

  static int _daysUntilDayOfMonth(int targetDay, DateTime today) {
    final daysInThisMonth = DateTime(today.year, today.month + 1, 0).day;
    final clampedThis = targetDay.clamp(1, daysInThisMonth);
    var next = DateTime(today.year, today.month, clampedThis);
    if (next.isBefore(today)) {
      final daysInNextMonth = DateTime(today.year, today.month + 2, 0).day;
      next = DateTime(today.year, today.month + 1, targetDay.clamp(1, daysInNextMonth));
    }
    return next.difference(today).inDays;
  }

  /// Birikim hedefi için aylık ayrılması gereken tutarı hesaplar.
  static double monthlySavingsNeeded(SavingsGoal goal, {DateTime? now}) {
    final remaining = goal.targetAmount - goal.currentAmount;
    if (remaining <= 0) return 0;
    final current = now ?? DateTime.now();
    final end = DateTime(goal.deadline.year, goal.deadline.month, goal.deadline.day);
    final start = DateTime(current.year, current.month, current.day);
    if (!end.isAfter(start)) return remaining;

    int months = (goal.deadline.year - current.year) * 12 +
        (goal.deadline.month - current.month);
    if (goal.deadline.day > current.day) months += 1;
    if (months < 1) return remaining;
    return remaining / months;
  }

  /// Hedef tarih geçmiş ve hedef henüz tamamlanmamış mı?
  static bool isSavingsBehindSchedule(SavingsGoal goal, {DateTime? now}) {
    if (goal.currentAmount >= goal.targetAmount) return false;
    final current = now ?? DateTime.now();
    final end = DateTime(goal.deadline.year, goal.deadline.month, goal.deadline.day);
    final today = DateTime(current.year, current.month, current.day);
    return end.isBefore(today);
  }
}
