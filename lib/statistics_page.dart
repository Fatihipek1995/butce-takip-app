import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';

import 'models/models.dart';
import 'services/currency_service.dart';
import 'services/exchange_rate_service.dart';
import 'services/finance_calculator.dart';
import 'services/pdf_report_service.dart';
import 'services/security_service.dart';
import 'theme/app_theme.dart';

class StatisticsPage extends StatefulWidget {
  final List<Islem> transactions;
  final List<Account> accounts;

  const StatisticsPage({
    super.key,
    required this.transactions,
    this.accounts = const [],
  });

  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage> {
  late Box _budgetsBox;
  late DateTime _selectedMonth;
  int _touchedIndex = -1;
  bool _exportingPdf = false;

  @override
  void initState() {
    super.initState();
    _budgetsBox = Hive.box('budgets');
    _selectedMonth = FinanceCalculator.currentCycleAnchor(
      SecurityManager().budgetStartDay,
    );
  }

  int get _budgetStartDay => SecurityManager().budgetStartDay;

  List<Islem> get _cycleTransactions => widget.transactions
      .where((i) => FinanceCalculator.isInBudgetCycle(
            i.tarih,
            _selectedMonth,
            _budgetStartDay,
          ))
      .toList();

  List<Islem> get _cycleNonTransfers =>
      _cycleTransactions.where((i) => !i.isTransfer).toList();

  double _monthlyIncome() {
    final rates = ExchangeRateService();
    return _cycleNonTransfers
        .where((i) => i.tip == 'gelir')
        .fold(0.0, (s, i) => s + rates.toDisplayCurrency(i.tutar, i.currencyCode));
  }

  Map<String, CategoryData> _groupMonthlyExpenses() {
    final Map<String, CategoryData> map = {};
    final rates = ExchangeRateService();
    for (final islem in _cycleNonTransfers.where((i) => i.tip == 'gider')) {
      final amount = rates.toDisplayCurrency(islem.tutar, islem.currencyCode);
      final existing = map[islem.kategori];
      if (existing != null) {
        existing.toplam += amount;
        existing.count += 1;
      } else {
        map[islem.kategori] = CategoryData(
          kategori: islem.kategori,
          toplam: amount,
          iconData: islem.iconData,
          count: 1,
        );
      }
    }
    return map;
  }

  double? _getBudgetLimitInDisplayCurrency(String kategori) {
    final raw = _budgetsBox.get(kategori);
    if (raw is! num || raw <= 0) return null;
    return ExchangeRateService().toDisplayCurrency(raw.toDouble(), 'TRY');
  }

  Future<void> _setBudgetLimitFromDisplayCurrency(
    String kategori,
    double? displayLimit,
  ) async {
    if (displayLimit == null || displayLimit <= 0) {
      await _budgetsBox.delete(kategori);
    } else {
      final displayCode = CurrencyManager().currencyCode;
      final limitTry = ExchangeRateService().convert(displayLimit, displayCode, 'TRY');
      await _budgetsBox.put(kategori, limitTry);
    }
    if (mounted) setState(() {});
  }

  Future<void> _showBudgetDialog(String kategori, double currentSpending) async {
    final existingLimit = _getBudgetLimitInDisplayCurrency(kategori);
    final result = await showDialog<_BudgetDialogResult>(
      context: context,
      builder: (_) => _BudgetLimitDialog(
        kategori: kategori,
        currentSpending: currentSpending,
        existingLimit: existingLimit,
      ),
    );
    if (result == null || !mounted) return;

    await _setBudgetLimitFromDisplayCurrency(kategori, result.limit);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.limit == null
              ? '$kategori bütçe limiti kaldırıldı'
              : '$kategori aylık limiti: ${CurrencyManager().format(result.limit!)}',
        ),
        backgroundColor: FinansAppColors.primary,
      ),
    );
  }

  Future<void> _exportPdf(String periodTitle) async {
    setState(() => _exportingPdf = true);
    try {
      final accNames = {for (final a in widget.accounts) a.id: a.name};
      await PdfReportService.exportMonthlyReport(
        periodTitle: periodTitle,
        transactions: _cycleTransactions,
        accountNames: accNames,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('PDF raporu oluşturuldu'),
            backgroundColor: FinansAppColors.incomeGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('PDF oluşturulamadı: $e'),
            backgroundColor: FinansAppColors.expenseRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exportingPdf = false);
    }
  }

  Color _getProgressColor(double ratio) {
    if (ratio < 0.65) return FinansAppColors.incomeGreen;
    if (ratio < 0.9) return FinansAppColors.warningAmber;
    return FinansAppColors.expenseRed;
  }

  bool get _isCurrentCycle {
    final current = FinanceCalculator.currentCycleAnchor(_budgetStartDay);
    return _selectedMonth.year == current.year && _selectedMonth.month == current.month;
  }

  String _periodTitle() {
    final raw = DateFormat('MMMM yyyy', 'tr_TR').format(_selectedMonth);
    final label = raw.isNotEmpty ? raw[0].toUpperCase() + raw.substring(1) : raw;
    if (_budgetStartDay == 1) return label;
    final range = FinanceCalculator.budgetCycleRange(_selectedMonth, _budgetStartDay);
    return '${DateFormat('d MMM', 'tr_TR').format(range.start)} – ${DateFormat('d MMM yyyy', 'tr_TR').format(range.end)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = CurrencyManager();
    final periodLabel = _periodTitle();

    final kategoriMap = _groupMonthlyExpenses();
    final sortedKategoriler = kategoriMap.values.toList()
      ..sort((a, b) => b.toplam.compareTo(a.toplam));
    final toplamGider = sortedKategoriler.fold(0.0, (s, c) => s + c.toplam);
    final toplamGelir = _monthlyIncome();
    final net = toplamGelir - toplamGider;
    final savingsRate =
        toplamGelir > 0 ? ((net / toplamGelir) * 100).clamp(-999.0, 100.0) : null;

    final trendPoints = FinanceCalculator.computeMonthlyTrend(
      widget.transactions,
      _selectedMonth,
      _budgetStartDay,
      months: 6,
    );
    final insights = FinanceCalculator.generateMonthlyInsights(
      transactions: widget.transactions,
      anchorMonth: _selectedMonth,
      budgetStartDay: _budgetStartDay,
    );

    if (_touchedIndex >= sortedKategoriler.length) {
      _touchedIndex = -1;
    }

    return Column(
      children: [
        _buildMonthSelector(theme, periodLabel),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
            children: [
              _buildSummaryCard(
                theme: theme,
                currency: currency,
                gelir: toplamGelir,
                gider: toplamGider,
                net: net,
                savingsRate: savingsRate,
              ),
              if (insights.isNotEmpty) ...[
                const SizedBox(height: 12),
                ...insights.map((ins) => _buildInsightBanner(theme, ins)),
              ],
              const SizedBox(height: 14),
              _buildSixMonthTrendCard(theme, trendPoints),
              const SizedBox(height: 14),
              if (sortedKategoriler.isEmpty)
                _buildEmptyState(theme)
              else ...[
                _buildChartCard(
                  theme: theme,
                  currency: currency,
                  sortedKategoriler: sortedKategoriler,
                  toplamGider: toplamGider,
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Kategori Dağılımı & Bütçe',
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'Hedef için ikona dokun',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                ...List.generate(sortedKategoriler.length, (index) {
                  return _buildCategoryTile(
                    theme: theme,
                    currency: currency,
                    data: sortedKategoriler[index],
                    index: index,
                    toplamGider: toplamGider,
                  );
                }),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMonthSelector(ThemeData theme, String periodLabel) {
    final current = FinanceCalculator.currentCycleAnchor(_budgetStartDay);

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 12, 4),
      child: Row(
        children: [
          IconButton(
            onPressed: () => setState(() {
              _touchedIndex = -1;
              _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1);
            }),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  periodLabel,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (!_isCurrentCycle)
                  GestureDetector(
                    onTap: () => setState(() {
                      _touchedIndex = -1;
                      _selectedMonth = current;
                    }),
                    child: Text(
                      'Güncel döneme dön',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => setState(() {
              _touchedIndex = -1;
              _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1);
            }),
            icon: const Icon(Icons.chevron_right_rounded),
            tooltip: 'Sonraki dönem',
          ),
          _exportingPdf
              ? const Padding(
                  padding: EdgeInsets.all(8),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : FilledButton.tonalIcon(
                  onPressed: () => _exportPdf(periodLabel),
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
                  label: const Text('PDF', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildInsightBanner(ThemeData theme, MonthlyInsight insight) {
    final color =
        insight.isPositive ? FinansAppColors.incomeGreen : FinansAppColors.warningAmber;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(
            insight.isPositive
                ? Icons.auto_awesome_rounded
                : Icons.trending_up_rounded,
            color: color,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  insight.title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                Text(insight.subtitle, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSixMonthTrendCard(
    ThemeData theme,
    List<MonthlyTrendPoint> points,
  ) {
    final maxVal = points.fold<double>(
      0.0,
      (m, p) => [m, p.income, p.expense].reduce((a, b) => a > b ? a : b),
    );
    final hasAny = maxVal > 0;
    final topY = hasAny ? maxVal * 1.2 : 100.0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Son 6 Ay Trendi',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              Row(
                children: [
                  _legendDot(FinansAppColors.incomeGreen, 'Gelir', theme),
                  const SizedBox(width: 10),
                  _legendDot(FinansAppColors.expenseRed, 'Gider', theme),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 165,
            child: BarChart(
              BarChartData(
                maxY: topY,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: topY / 3,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: theme.dividerColor,
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, _) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= points.length) return const SizedBox();
                        final label = DateFormat('MMM', 'tr_TR').format(points[idx].month);
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            label,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: idx == points.length - 1
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipItem: (group, _, rod, rodIdx) {
                      final type = rodIdx == 0 ? 'Gelir' : 'Gider';
                      return BarTooltipItem(
                        '$type\n${CurrencyManager().format(rod.toY)}',
                        const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      );
                    },
                  ),
                ),
                barGroups: List.generate(points.length, (i) {
                  final p = points[i];
                  return BarChartGroupData(
                    x: i,
                    barsSpace: 4,
                    barRods: [
                      BarChartRodData(
                        toY: p.income,
                        width: 10,
                        color: FinansAppColors.incomeGreen,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                      ),
                      BarChartRodData(
                        toY: p.expense,
                        width: 10,
                        color: FinansAppColors.expenseRed,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _legendDot(Color color, String text, ThemeData theme) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(text, style: theme.textTheme.labelSmall),
      ],
    );
  }

  Widget _buildSummaryCard({
    required ThemeData theme,
    required CurrencyManager currency,
    required double gelir,
    required double gider,
    required double net,
    required double? savingsRate,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _summaryColumn(
                  theme: theme,
                  label: 'Gelir',
                  value: currency.format(gelir),
                  color: FinansAppColors.incomeGreen,
                ),
              ),
              Container(width: 1, height: 36, color: theme.dividerColor),
              Expanded(
                child: _summaryColumn(
                  theme: theme,
                  label: 'Gider',
                  value: currency.format(gider),
                  color: FinansAppColors.expenseRed,
                ),
              ),
              Container(width: 1, height: 36, color: theme.dividerColor),
              Expanded(
                child: _summaryColumn(
                  theme: theme,
                  label: 'Net',
                  value: currency.format(net),
                  color: net >= 0 ? FinansAppColors.incomeGreen : FinansAppColors.expenseRed,
                ),
              ),
            ],
          ),
          if (savingsRate != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: (savingsRate >= 0
                        ? FinansAppColors.incomeGreen
                        : FinansAppColors.expenseRed)
                    .withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    savingsRate >= 0 ? 'Dönem Tasarruf Oranı' : 'Gelir Üzeri Harcama',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  Text(
                    '%${savingsRate.toStringAsFixed(1)}',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontFeatures: kTabularFigures,
                      color: savingsRate >= 0
                          ? FinansAppColors.incomeGreen
                          : FinansAppColors.expenseRed,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _summaryColumn({
    required ThemeData theme,
    required String label,
    required String value,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        children: [
          Text(label, style: theme.textTheme.bodySmall),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                fontFeatures: kTabularFigures,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.pie_chart_outline_rounded,
              size: 34,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Bu dönemde gider kaydı yok',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Gider eklediğinizde kategori dağılımı ve bütçe hedefleri burada görünecektir.',
            style: theme.textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildChartCard({
    required ThemeData theme,
    required CurrencyManager currency,
    required List<CategoryData> sortedKategoriler,
    required double toplamGider,
  }) {
    final highlighted =
        _touchedIndex >= 0 && _touchedIndex < sortedKategoriler.length
            ? sortedKategoriler[_touchedIndex]
            : null;
    final centerTitle = highlighted?.kategori ?? 'Toplam Gider';
    final centerAmount = highlighted?.toplam ?? toplamGider;
    final centerSubtitle = highlighted != null && toplamGider > 0
        ? '%${(highlighted.toplam / toplamGider * 100).toStringAsFixed(1)}'
        : '${sortedKategoriler.length} kategori';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.dividerColor),
      ),
      child: SizedBox(
        height: 220,
        child: Stack(
          alignment: Alignment.center,
          children: [
            PieChart(
              PieChartData(
                pieTouchData: PieTouchData(
                  touchCallback: (event, response) {
                    if (!event.isInterestedForInteractions ||
                        response == null ||
                        response.touchedSection == null) {
                      return;
                    }
                    final idx = response.touchedSection!.touchedSectionIndex;
                    if (idx != _touchedIndex) {
                      setState(() => _touchedIndex = idx);
                    }
                  },
                ),
                sections: List.generate(sortedKategoriler.length, (i) {
                  final entry = sortedKategoriler[i];
                  final pct = toplamGider > 0 ? (entry.toplam / toplamGider * 100) : 0.0;
                  final isTouched = i == _touchedIndex;
                  final color = FinansAppColors
                      .chartPalette[i % FinansAppColors.chartPalette.length];

                  return PieChartSectionData(
                    value: entry.toplam,
                    title: pct >= 9 ? '%${pct.toStringAsFixed(0)}' : '',
                    color: color,
                    radius: isTouched ? 58 : 48,
                    titleStyle: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  );
                }),
                centerSpaceRadius: 62,
                sectionsSpace: 2,
                startDegreeOffset: -90,
              ),
            ),
            SizedBox(
              width: 116,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    centerTitle,
                    style: theme.textTheme.labelSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      currency.format(centerAmount),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontFeatures: kTabularFigures,
                      ),
                    ),
                  ),
                  Text(
                    centerSubtitle,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryTile({
    required ThemeData theme,
    required CurrencyManager currency,
    required CategoryData data,
    required int index,
    required double toplamGider,
  }) {
    final pct = toplamGider > 0 ? (data.toplam / toplamGider * 100) : 0.0;
    final budgetLimit = _getBudgetLimitInDisplayCurrency(data.kategori);
    final rawRatio =
        (budgetLimit != null && budgetLimit > 0) ? (data.toplam / budgetLimit) : 0.0;
    final clampedProgress = rawRatio.clamp(0.0, 1.0);
    final isOverspent = budgetLimit != null && data.toplam > budgetLimit;
    final chartColor =
        FinansAppColors.chartPalette[index % FinansAppColors.chartPalette.length];
    final isHighlighted = _touchedIndex == index;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isHighlighted ? chartColor : theme.dividerColor,
          width: isHighlighted ? 1.8 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() => _touchedIndex = isHighlighted ? -1 : index),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: chartColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(data.iconData, color: chartColor, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                data.kategori,
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: chartColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '%${pct.toStringAsFixed(1)}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: chartColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${currency.format(data.toplam)} · ${data.count} işlem',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontFeatures: kTabularFigures,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      budgetLimit != null
                          ? Icons.track_changes_rounded
                          : Icons.add_chart_rounded,
                      color: theme.colorScheme.primary,
                      size: 22,
                    ),
                    onPressed: () => _showBudgetDialog(data.kategori, data.toplam),
                    tooltip: budgetLimit != null ? 'Bütçeyi Düzenle' : 'Bütçe Limiti Belirle',
                  ),
                ],
              ),
              if (budgetLimit != null && budgetLimit > 0) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: clampedProgress,
                    minHeight: 7,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation<Color>(_getProgressColor(rawRatio)),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${currency.format(data.toplam)} / ${currency.format(budgetLimit)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontFeatures: kTabularFigures,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      isOverspent
                          ? 'Limit aşıldı (+${currency.format(data.toplam - budgetLimit)})'
                          : 'Kalan: ${currency.format(budgetLimit - data.toplam)}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontFeatures: kTabularFigures,
                        fontWeight: FontWeight.w700,
                        color: isOverspent
                            ? FinansAppColors.expenseRed
                            : FinansAppColors.incomeGreen,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _BudgetDialogResult {
  final double? limit;
  const _BudgetDialogResult(this.limit);
}

class _BudgetLimitDialog extends StatefulWidget {
  final String kategori;
  final double currentSpending;
  final double? existingLimit;

  const _BudgetLimitDialog({
    required this.kategori,
    required this.currentSpending,
    this.existingLimit,
  });

  @override
  State<_BudgetLimitDialog> createState() => _BudgetLimitDialogState();
}

class _BudgetLimitDialogState extends State<_BudgetLimitDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.existingLimit?.toStringAsFixed(2) ?? '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = CurrencyManager();

    return AlertDialog(
      title: Text('${widget.kategori} Bütçesi'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Bu dönemki harcama: ${currency.format(widget.currentSpending)}',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.,]'))],
            decoration: InputDecoration(
              labelText: 'Aylık Limit (${currency.symbol})',
              prefixIcon: const Icon(Icons.savings_outlined),
            ),
          ),
        ],
      ),
      actions: [
        if (widget.existingLimit != null)
          TextButton(
            onPressed: () => Navigator.pop(context, const _BudgetDialogResult(null)),
            child: const Text(
              'Limiti Kaldır',
              style: TextStyle(color: FinansAppColors.expenseRed),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('İptal'),
        ),
        ElevatedButton(
          onPressed: () {
            final parsed = double.tryParse(
              _controller.text.replaceAll(',', '.').replaceAll(RegExp(r'\s'), ''),
            );
            if (parsed == null || parsed <= 0) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Lütfen geçerli bir tutar girin'),
                  backgroundColor: FinansAppColors.expenseRed,
                ),
              );
              return;
            }
            Navigator.pop(context, _BudgetDialogResult(parsed));
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: theme.colorScheme.primary,
            foregroundColor: theme.colorScheme.onPrimary,
          ),
          child: const Text('Kaydet'),
        ),
      ],
    );
  }
}

class CategoryData {
  final String kategori;
  double toplam;
  final IconData iconData;
  int count;

  CategoryData({
    required this.kategori,
    required this.toplam,
    required this.iconData,
    this.count = 1,
  });
}
