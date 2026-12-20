import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/models.dart';
import '../services/currency_service.dart';
import '../services/exchange_rate_service.dart';
import '../theme/app_theme.dart';

/// İşlem arama ve gelişmiş filtreleme ekranı (#etiket desteği dahil)
class TransactionSearchDelegate extends SearchDelegate<Islem?> {
  final List<Islem> islemler;
  final Map<String, String> accountNames;
  final void Function(Islem islem) onEdit;
  TransactionFilter _filter = TransactionFilter();

  TransactionSearchDelegate({
    required this.islemler,
    this.accountNames = const {},
    required this.onEdit,
  }) : super(searchFieldLabel: 'Kategori, #etiket, açıklama veya tutar...');

  @override
  List<Widget> buildActions(BuildContext context) {
    final activeCount = _filter.activeFilterCount;
    return [
      if (query.isNotEmpty)
        IconButton(
          icon: const Icon(Icons.clear),
          tooltip: 'Temizle',
          onPressed: () {
            query = '';
            showResults(context);
          },
        ),
      IconButton(
        tooltip: 'Filtrele',
        onPressed: () => _showFilterBottomSheet(context),
        icon: Badge(
          isLabelVisible: activeCount > 0,
          label: Text('$activeCount'),
          child: const Icon(Icons.tune_rounded),
        ),
      ),
    ];
  }

  @override
  Widget buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      onPressed: () => close(context, null),
    );
  }

  @override
  Widget buildResults(BuildContext context) {
    _filter.searchQuery = query;
    return _buildResultsList(context, _applyFilters());
  }

  @override
  Widget buildSuggestions(BuildContext context) {
    if (query.isEmpty && _filter.activeFilterCount == 0) {
      return _buildInitialHint(context);
    }
    _filter.searchQuery = query;
    return _buildResultsList(context, _applyFilters());
  }

  List<Islem> _applyFilters() {
    List<Islem> filtered = List.from(islemler);
    final rateService = ExchangeRateService();

    if (_filter.searchQuery != null && _filter.searchQuery!.trim().isNotEmpty) {
      final rawQ = _filter.searchQuery!.trim().toLowerCase();
      final qNoHash = rawQ.startsWith('#') ? rawQ.substring(1) : rawQ;
      filtered = filtered.where((islem) {
        final matchesNote = islem.aciklama?.toLowerCase().contains(rawQ) ?? false;
        final matchesCategory = islem.kategori.toLowerCase().contains(rawQ);
        final matchesAmount = islem.tutar.toStringAsFixed(2).contains(rawQ) ||
            islem.tutar.toString().contains(rawQ);
        final accName = (accountNames[islem.accountId] ?? '').toLowerCase();
        final matchesAccount = accName.contains(rawQ);
        final matchesTag = islem.tags.any((t) => t.toLowerCase().contains(qNoHash));
        return matchesNote || matchesCategory || matchesAmount || matchesAccount || matchesTag;
      }).toList();
    }

    if (_filter.startDate != null) {
      final start = DateTime(
        _filter.startDate!.year,
        _filter.startDate!.month,
        _filter.startDate!.day,
      );
      filtered = filtered.where((islem) {
        final day = DateTime(islem.tarih.year, islem.tarih.month, islem.tarih.day);
        return !day.isBefore(start);
      }).toList();
    }
    if (_filter.endDate != null) {
      final end = DateTime(
        _filter.endDate!.year,
        _filter.endDate!.month,
        _filter.endDate!.day,
      );
      filtered = filtered.where((islem) {
        final day = DateTime(islem.tarih.year, islem.tarih.month, islem.tarih.day);
        return !day.isAfter(end);
      }).toList();
    }

    if (_filter.selectedCategory != null && _filter.selectedCategory!.isNotEmpty) {
      filtered = filtered
          .where((islem) => islem.kategori == _filter.selectedCategory)
          .toList();
    }

    if (_filter.selectedTag != null && _filter.selectedTag!.isNotEmpty) {
      filtered = filtered
          .where((islem) => islem.tags.contains(_filter.selectedTag))
          .toList();
    }

    if (_filter.transactionType != null && _filter.transactionType != 'all') {
      filtered = filtered
          .where((islem) => islem.tip == _filter.transactionType)
          .toList();
    }

    switch (_filter.sortBy) {
      case 'date_oldest':
        filtered.sort((a, b) => a.tarih.compareTo(b.tarih));
        break;
      case 'amount_highest':
        filtered.sort((a, b) => rateService
            .toDisplayCurrency(b.tutar, b.currencyCode)
            .compareTo(rateService.toDisplayCurrency(a.tutar, a.currencyCode)));
        break;
      case 'amount_lowest':
        filtered.sort((a, b) => rateService
            .toDisplayCurrency(a.tutar, a.currencyCode)
            .compareTo(rateService.toDisplayCurrency(b.tutar, b.currencyCode)));
        break;
      case 'date_newest':
      default:
        filtered.sort((a, b) => b.tarih.compareTo(a.tarih));
        break;
    }

    return filtered;
  }

  Widget _buildResultsList(BuildContext context, List<Islem> filtered) {
    final theme = Theme.of(context);
    final rateService = ExchangeRateService();
    final currency = CurrencyManager();

    final nonTransfers = filtered.where((i) => !i.isTransfer);
    final totalNet = nonTransfers.fold(0.0, (sum, islem) {
      final amount = rateService.toDisplayCurrency(islem.tutar, islem.currencyCode);
      return sum + (islem.tip == 'gelir' ? amount : -amount);
    });

    if (filtered.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.search_off_rounded,
                  size: 38,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Sonuç bulunamadı',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Farklı arama terimleri veya filtreler deneyin',
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Net Toplam', style: theme.textTheme.bodySmall),
                  const SizedBox(height: 4),
                  Text(
                    currency.format(totalNet),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontFeatures: kTabularFigures,
                      color: totalNet >= 0
                          ? FinansAppColors.incomeGreen
                          : FinansAppColors.expenseRed,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${filtered.length} işlem',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            itemCount: filtered.length,
            itemBuilder: (context, index) {
              final islem = filtered[index];
              final isIncome = islem.tip == 'gelir';
              final displayAmount = rateService.toDisplayCurrency(
                islem.tutar,
                islem.currencyCode,
              );
              final accName = accountNames[islem.accountId];

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: theme.dividerColor),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: FinansAppColors.pastelForCategory(islem.kategori),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      islem.iconData,
                      color: FinansAppColors.foregroundForCategory(islem.kategori),
                      size: 22,
                    ),
                  ),
                  title: Text(
                    islem.kategori,
                    style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (islem.aciklama != null && islem.aciklama!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            islem.aciklama!,
                            style: theme.textTheme.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      if (islem.tags.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Wrap(
                            spacing: 4,
                            children: islem.tags
                                .map((t) => Text(
                                      '#$t',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: theme.colorScheme.primary,
                                      ),
                                    ))
                                .toList(),
                          ),
                        ),
                      const SizedBox(height: 2),
                      Text(
                        '${DateFormat('d MMM yyyy, HH:mm', 'tr_TR').format(islem.tarih)}'
                        '${accName != null ? ' · $accName' : ''}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${isIncome ? '+' : '-'}${currency.format(displayAmount)}',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontFeatures: kTabularFigures,
                          color: islem.isTransfer
                              ? theme.colorScheme.primary
                              : (isIncome
                                  ? FinansAppColors.incomeGreen
                                  : FinansAppColors.expenseRed),
                        ),
                      ),
                      if (islem.currencyCode != currency.currencyCode)
                        Text(
                          currency.formatWithCode(islem.tutar, islem.currencyCode),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                          ),
                        ),
                    ],
                  ),
                  onTap: () {
                    close(context, islem);
                    onEdit(islem);
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildInitialHint(BuildContext context) {
    final theme = Theme.of(context);
    final recentCategories = islemler.map((e) => e.kategori).toSet().take(6).toList();
    final allTags = islemler.expand((e) => e.tags).toSet().take(8).toList();

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.search_rounded,
                size: 38,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'İşlem Ara',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Kategori, #etiket, açıklama, hesap veya tutar ile arayın',
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            if (recentCategories.isNotEmpty || allTags.isNotEmpty) ...[
              const SizedBox(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  ...allTags.map((tag) => ActionChip(
                        label: Text('#$tag'),
                        onPressed: () {
                          query = '#$tag';
                          showResults(context);
                        },
                      )),
                  ...recentCategories.map((cat) => ActionChip(
                        label: Text(cat),
                        onPressed: () {
                          query = cat;
                          showResults(context);
                        },
                      )),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showFilterBottomSheet(BuildContext context) {
    final theme = Theme.of(context);
    final allTags = islemler.expand((e) => e.tags).toSet().toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Container(
          height: MediaQuery.of(sheetContext).size.height * 0.84,
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Filtrele & Sırala',
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    TextButton(
                      onPressed: () {
                        setSheetState(() {
                          _filter = TransactionFilter(searchQuery: query);
                        });
                        showResults(context);
                        Navigator.pop(sheetCtx);
                      },
                      child: const Text('Sıfırla'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Tarih Aralığı', style: theme.textTheme.titleSmall),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final date = await showDatePicker(
                                  context: sheetContext,
                                  initialDate: _filter.startDate ?? DateTime.now(),
                                  firstDate: DateTime(2000),
                                  lastDate: DateTime.now().add(const Duration(days: 365)),
                                  locale: const Locale('tr', 'TR'),
                                );
                                if (date != null) {
                                  setSheetState(() => _filter.startDate = date);
                                }
                              },
                              icon: const Icon(Icons.calendar_today, size: 16),
                              label: Text(
                                _filter.startDate != null
                                    ? DateFormat('d MMM yyyy', 'tr_TR').format(_filter.startDate!)
                                    : 'Başlangıç',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final date = await showDatePicker(
                                  context: sheetContext,
                                  initialDate: _filter.endDate ?? DateTime.now(),
                                  firstDate: _filter.startDate ?? DateTime(2000),
                                  lastDate: DateTime.now().add(const Duration(days: 365)),
                                  locale: const Locale('tr', 'TR'),
                                );
                                if (date != null) {
                                  setSheetState(() => _filter.endDate = date);
                                }
                              },
                              icon: const Icon(Icons.calendar_today, size: 16),
                              label: Text(
                                _filter.endDate != null
                                    ? DateFormat('d MMM yyyy', 'tr_TR').format(_filter.endDate!)
                                    : 'Bitiş',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Text('Kategori', style: theme.textTheme.titleSmall),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildCategoryChip(sheetContext, null, 'Tümü', setSheetState),
                          ...islemler.map((i) => i.kategori).toSet().map(
                                (cat) => _buildCategoryChip(sheetContext, cat, cat, setSheetState),
                              ),
                        ],
                      ),
                      if (allTags.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Text('Etiket (#)', style: theme.textTheme.titleSmall),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilterChip(
                              label: const Text('Tümü'),
                              selected: _filter.selectedTag == null,
                              onSelected: (_) => setSheetState(() => _filter.selectedTag = null),
                            ),
                            ...allTags.map((tag) {
                              final selected = _filter.selectedTag == tag;
                              return FilterChip(
                                label: Text('#$tag'),
                                selected: selected,
                                onSelected: (v) => setSheetState(
                                  () => _filter.selectedTag = v ? tag : null,
                                ),
                              );
                            }),
                          ],
                        ),
                      ],
                      const SizedBox(height: 20),
                      Text('İşlem Tipi', style: theme.textTheme.titleSmall),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: _buildTypeChip(sheetContext, 'all', 'Tümü', setSheetState)),
                          const SizedBox(width: 8),
                          Expanded(child: _buildTypeChip(sheetContext, 'gelir', 'Gelir', setSheetState)),
                          const SizedBox(width: 8),
                          Expanded(child: _buildTypeChip(sheetContext, 'gider', 'Gider', setSheetState)),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Text('Sıralama', style: theme.textTheme.titleSmall),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildSortChip(sheetContext, 'date_newest', 'Tarih (Yeni)', setSheetState),
                          _buildSortChip(sheetContext, 'date_oldest', 'Tarih (Eski)', setSheetState),
                          _buildSortChip(sheetContext, 'amount_highest', 'Tutar (Yüksek)', setSheetState),
                          _buildSortChip(sheetContext, 'amount_lowest', 'Tutar (Düşük)', setSheetState),
                        ],
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: () {
                        showResults(context);
                        Navigator.pop(sheetCtx);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.colorScheme.primary,
                        foregroundColor: theme.colorScheme.onPrimary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text(
                        'Filtreleri Uygula',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryChip(
    BuildContext context,
    String? category,
    String label,
    StateSetter setSheetState,
  ) {
    final theme = Theme.of(context);
    final isSelected = _filter.selectedCategory == category;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        setSheetState(() {
          _filter.selectedCategory = selected ? category : null;
        });
      },
      selectedColor: theme.colorScheme.primary.withValues(alpha: 0.18),
      checkmarkColor: theme.colorScheme.primary,
    );
  }

  Widget _buildTypeChip(
    BuildContext context,
    String type,
    String label,
    StateSetter setSheetState,
  ) {
    final theme = Theme.of(context);
    final isSelected = _filter.transactionType == type;
    return ChoiceChip(
      label: SizedBox(
        width: double.infinity,
        child: Text(label, textAlign: TextAlign.center),
      ),
      selected: isSelected,
      onSelected: (_) => setSheetState(() => _filter.transactionType = type),
      selectedColor: theme.colorScheme.primary.withValues(alpha: 0.18),
    );
  }

  Widget _buildSortChip(
    BuildContext context,
    String sortBy,
    String label,
    StateSetter setSheetState,
  ) {
    final theme = Theme.of(context);
    final isSelected = _filter.sortBy == sortBy;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => setSheetState(() => _filter.sortBy = sortBy),
      selectedColor: theme.colorScheme.primary.withValues(alpha: 0.18),
    );
  }
}
